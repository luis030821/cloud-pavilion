import 'dart:io' show File;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/util/DioUtil.dart';

/// 按存储策略上传分片（协议与官方 Web 端一致：Uploader/core/uploader/*.ts）
///
/// 本机存储与「中转」策略经 Cloudreve 服务器上传；其余策略由客户端直传到存储端，
/// 服务器会以 40006 拒绝中转。
class StorageUploader {
  /// 创建上传会话的响应。各分片 etag 与完成标记也写回其中，持久化后可续传
  final Map<String, dynamic> session;
  final int size;

  StorageUploader(this.session, this.size);

  /// 直传请求的标记：用于区分「存储端拒绝」与 Cloudreve 自身的错误
  static const extraKey = 'storage';

  /// 直传不能携带 Cloudreve 的认证头，故不使用 [DioUtil]
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    responseType: ResponseType.json,
    extra: {extraKey: true},
  ));

  String get _id => session['session_id'] as String;
  int get _chunkSize => (session['chunk_size'] as num?)?.toInt() ?? 0;
  List get _urls => session['upload_urls'] as List? ?? const [];
  String get _credential => session['credential']?.toString() ?? '';
  Map get _etags => session['etags'] ??= <String, dynamic>{};

  String get _type {
    final policy = session['storage_policy'];
    if (policy is! Map || policy['relay'] == true) return 'local';
    return policy['type']?.toString() ?? 'local';
  }

  bool get isDirect => _type != 'local';

  /// 上传第 [index] 个分片；[data] 为 [Uint8List]，或（不分片时）整个 [File]，
  /// 后者以流发送，不占用内存。
  ///
  /// 网络错误与 5xx 按指数退避重试（与官方 Web 端一致：最多 3 次）；会话过期 /
  /// 分片越界等业务错误不重试，交由上层重建会话
  Future<void> sendChunk(int index, Object data,
      {ProgressCallback? onSendProgress, CancelToken? cancelToken}) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await _sendOnce(index, data, onSendProgress, cancelToken);
      } on DioException catch (e) {
        if (attempt >= 3 || !_isRetryable(e)) rethrow;
        await Future.delayed(Duration(seconds: 1 << attempt));
        // 退避等待期间被取消
        final cancelled = cancelToken?.cancelError;
        if (cancelled != null) throw cancelled;
      }
    }
  }

  static bool _isRetryable(DioException e) => switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError ||
        DioExceptionType.unknown =>
          true,
        DioExceptionType.badResponse => (e.response?.statusCode ?? 0) >= 500,
        _ => false,
      };

  Future<void> _sendOnce(int index, Object chunk,
      ProgressCallback? onSendProgress, CancelToken? cancelToken) async {
    final length =
        chunk is File ? await chunk.length() : (chunk as Uint8List).length;
    // 每次发送都重新打开：流只能读取一次
    Object body([int from = 0]) => chunk is File
        ? chunk.openRead(from)
        : Uint8List.sublistView(chunk as Uint8List, from);
    // 流没有长度信息，必须显式给出，否则会以 chunked 编码发送而被拒绝
    Map<String, String> sized(int from) =>
        {if (chunk is File) Headers.contentLengthHeader: '${length - from}'};

    Future<Response> send(String method, String url,
            {int from = 0, Map<String, String>? headers}) =>
        _send(method, url,
            data: body(from),
            headers: {...sized(from), ...?headers},
            onSendProgress: onSendProgress,
            cancelToken: cancelToken);
    switch (_type) {
      case 'local':
        await FileApi.uploadChunk(_id, index, body(),
            headers: sized(0),
            onSendProgress: onSendProgress, cancelToken: cancelToken);
      case 'remote':
        final res = await send('POST', '${_urls[0]}?chunk=$index',
            headers: {'Authorization': _credential});
        final error = BusinessException.fromBody(res.data);
        if (error != null) throw error;
      case 's3' || 'ks3' || 'cos' || 'obs' || 'oss':
        final res = await send('PUT', _urls[index]);
        _etags['$index'] = res.headers.value('etag') ?? '';
      case 'qiniu':
        final res = await send('PUT', '${_urls[0]}/${index + 1}',
            headers: {'Authorization': 'UpToken $_credential'});
        _etags['$index'] = res.data['etag'];
      case 'onedrive':
        await _sendRange(index * _chunkSize, length, send, cancelToken);
      default:
        // shortcut: 又拍云（upyun）等策略未实现，有用户需要时再补
        throw UnsupportedError('Storage policy: $_type');
    }
  }

  /// OneDrive 只接受它期望的下一段：续传时先跳过已收到的部分
  Future<void> _sendRange(
      int start,
      int length,
      Future<Response> Function(String, String,
              {int from, Map<String, String>? headers})
          send,
      CancelToken? cancelToken) async {
    Future<void> put(int from) => send('PUT', _urls[0],
            from: from - start,
            headers: {
              'Content-Range': 'bytes $from-${start + length - 1}/$size'
            });
    try {
      await put(start);
    } on DioException catch (e) {
      if (e.response?.statusCode != 416) rethrow;
      final status =
          await _send('GET', _urls[0], cancelToken: cancelToken);
      final next = int.parse(
          (status.data['nextExpectedRanges'][0] as String).split('-').first);
      if (next < start) rethrow;
      if (next < start + length) await put(next);
    }
  }

  /// 所有分片上传后收尾：合并分片并通知 Cloudreve。本机存储由服务端自动完成
  Future<void> finish({CancelToken? cancelToken}) async {
    final type = _type;
    if (type == 'local' || type == 'remote') return;
    // 合并只能执行一次：若仅后续通知失败，重试时跳过合并
    if (type != 'onedrive' && session['merged'] != true) {
      // 空文件 / 不分片时也有一个分片
      final count = _chunkSize > 0 && size > 0 ? (size / _chunkSize).ceil() : 1;
      final parts = List.generate(count, (i) => i);
      if (type == 'qiniu') {
        await _send('POST', _urls[0],
            contentType: Headers.jsonContentType,
            headers: {'Authorization': 'UpToken $_credential'},
            data: {
              'mimeType': session['mime_type'],
              'parts': [
                for (final i in parts)
                  {'etag': _etags['$i'], 'partNumber': i + 1}
              ],
            },
            cancelToken: cancelToken);
      } else {
        final xml = [
          for (final i in parts)
            '<Part><PartNumber>${i + 1}</PartNumber><ETag>${_etags['$i']}</ETag></Part>'
        ].join();
        final res = await _send('POST', session['completeURL'],
            data: type == 'oss'
                ? ''
                : '<CompleteMultipartUpload>$xml</CompleteMultipartUpload>',
            headers: {
              if (type == 'oss') ...{
                'x-oss-forbid-overwrite': 'true',
                'x-oss-complete-all': 'yes',
              },
              if (type == 'cos') 'x-cos-forbid-overwrite': 'true',
            },
            cancelToken: cancelToken);
        // S3 合并失败时也可能返回 200，错误写在正文里
        if ('${res.data}'.contains('<Error>')) {
          throw Exception(_reason(res.data) ?? type);
        }
      }
      session['merged'] = true;
    }
    // oss / obs / qiniu 由存储端回调 Cloudreve，无需客户端通知
    if (const ['s3', 'ks3', 'cos', 'onedrive'].contains(type)) {
      await DioUtil().request(
          '/api/v4/callback/$type/$_id/${session['callback_secret']}',
          method: type == 'onedrive' ? DioMethod.post : DioMethod.get,
          cancelToken: cancelToken);
    }
  }

  Future<Response> _send(String method, String url,
      {Object? data,
      Map<String, String>? headers,
      String contentType = 'application/octet-stream',
      ProgressCallback? onSendProgress,
      CancelToken? cancelToken}) async {
    try {
      return await _dio.request(url,
          data: data,
          onSendProgress: onSendProgress,
          cancelToken: cancelToken,
          options: Options(
              method: method, headers: headers, contentType: contentType));
    } on DioException catch (e) {
      // 存储端的错误正文多为 XML：换成简短原因，便于界面展示
      final res = e.response;
      if (res != null) {
        res.data = '$_type ${res.statusCode}: ${_reason(res.data) ?? ''}';
      }
      rethrow;
    }
  }

  static String? _reason(Object? body) =>
      RegExp(r'<Message>(.*?)</Message>', dotAll: true)
          .firstMatch('$body')
          ?.group(1);
}
