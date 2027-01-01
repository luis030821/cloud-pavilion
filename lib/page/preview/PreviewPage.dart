import 'dart:ui' show ImageFilter;

import 'package:cloudpavilion/page/tools/notices.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/ShareApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/enums/FileType.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/tools/ShareSheet.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/VideoPositions.dart';
import 'package:cloudpavilion/util/unlockDelete.dart';
import 'package:cloudpavilion/exception/DebugReportException.dart';
import 'package:video_player/video_player.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 文件在线预览页（图片 / 视频 / 文本；音频由 AudioPlayerPage 处理）
/// 支持：同目录左右滑动切换、图片沉浸式单击收起/恢复控制栏、底部快捷操作栏
class PreviewPage extends StatefulWidget {
  final String fileUri;
  final String fileName;

  /// 同目录可预览文件列表（为空则单文件预览，无滑动切换）
  final List<FileItemModel>? siblings;

  /// 当前文件在 siblings 中的位置
  final int initialIndex;

  const PreviewPage({
    super.key,
    required this.fileUri,
    required this.fileName,
    this.siblings,
    this.initialIndex = 0,
  });

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  late List<FileItemModel> _items;
  late int _index;
  late PageController _pageController;
  VideoPlayerController? _videoController;
  final TextEditingController _editController = TextEditingController();
  final Map<String, Future<String>> _urls = {};
  bool _editing = false;
  bool _editLoading = false;
  bool _immersive = false;

  /// 视频控制条拖拽中的临时进度（毫秒），松手后 seek 并清空
  double? _dragValue;

  /// 视频音量静音切换前记住的原音量
  double _lastVolume = 1.0;

  /// 播放速度（切换视频后沿用）
  double _speed = 1;

  /// 正在记录进度的视频；开始播放前为空，避免把未就绪的 0 秒当作进度
  String? _trackedPath;
  Duration _savedPosition = Duration.zero;

  /// 是否有修改（重命名 / 删除），返回列表时通知刷新
  bool _changed = false;

  /// 当前视频无法播放（编码 / 容器不受支持）
  bool _videoFailed = false;

  /// 正在下载并用外部应用打开当前文件（非空即进行中）及其进度
  CancelToken? _openToken;
  double? _openProgress;

  /// 站点能否为当前文档提供 WOPI 在线编辑（null=查询中）
  bool? _wopiAvailable;
  bool _checkingWopi = false;
  bool _officeBusy = false;

  /// 文本阅读设置（字号 / 行距）
  double _fontSize = 16;
  double _lineHeight = 1.7;

  static const _imageExts = ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp',
    // 由系统解码（Android）；其余平台解码失败时改用外部应用
    'heic', 'heif', 'avif',
  ];
  static const _videoExts = ['mp4', 'webm', 'mkv', 'avi', 'mov', '3gp',
    'm4v', 'flv', 'wmv', 'rmvb', 'mpg', 'mpeg',
  ];
  /// 在线编辑（WOPI）覆盖的 Office 后缀；是否可用取决于站点配置
  static const _officeExts = [
    'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'odp',
  ];
  static const _textExts = [
    'txt', 'md', 'json', 'js', 'css', 'html', 'xml', 'yaml', 'yml',
    'log', 'csv', 'conf', 'ini', 'sh', 'java', 'py', 'go', 'c', 'cpp',
    'h', 'dart', 'ts', 'php', 'rb',
    'htm', 'tsv', 'toml', 'env', 'properties', 'gradle', 'kt', 'swift',
    'rs', 'cs', 'hpp', 'sql', 'bat', 'ps1', 'jsx', 'tsx', 'vue', 'scss',
    'lua', 'tex', 'srt', 'vtt',
  ];

  FileItemModel get _current => _items[_index];
  String get _ext => _current.name.split('.').last.toLowerCase();
  bool get _isImage => _imageExts.contains(_ext);
  bool get _isVideo => _videoExts.contains(_ext);
  bool get _isPdf => _ext == 'pdf';
  bool get _hasSiblings => _items.length > 1;

  /// 获取文件预览地址（带缓存）
  Future<String> _urlOf(String path) =>
      _urls.putIfAbsent(path, () => FileApi.getDownloadUrl(path, download: false));

  @override
  void initState() {
    super.initState();
    if (widget.siblings != null && widget.siblings!.isNotEmpty) {
      _items = List.of(widget.siblings!);
      _index = widget.initialIndex.clamp(0, _items.length - 1);
    } else {
      _items = [
        FileItemModel(
            type: 0, id: '', name: widget.fileName, size: 0, path: widget.fileUri)
      ];
      _index = 0;
    }
    _pageController = PageController(initialPage: _index);
    _setupVideo();
    // 文档：站点提供 WOPI 在线编辑时由用户选择打开方式；否则保持原行为，
    // 自动下载并用外部应用打开
    if (!_canPreview(_ext) && FileType.isDoc(_current.type, _current.name)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _decideExternal());
    }
  }

  /// 查询站点是否为当前文档配置了在线编辑；没有时自动用外部应用打开
  Future<void> _decideExternal() async {
    if (_checkingWopi) return;
    _checkingWopi = true;
    try {
      final has = await FileApi.hasOfficeViewer(_ext);
      if (!mounted) return;
      setState(() => _wopiAvailable = has);
    } catch (_) {
      if (!mounted) return;
      setState(() => _wopiAvailable = false);
    }
    if (_wopiAvailable == false) _openExternal();
  }

  /// 用站点的 WOPI 查看器在浏览器打开当前文档
  Future<void> _openOffice() async {
    if (_officeBusy) return;
    setState(() => _officeBusy = true);
    try {
      final lang = LocaleController.selected.isNotEmpty
          ? LocaleController.selected
          : WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final url = await FileApi.openInOfficeUrl(_current.contentPath, _ext,
          dark: AppColors.dark, lang: lang);
      if (url == null) {
        throw DebugReportException(l10n.officeUnavailable);
      }
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(errorText(e, l10n.openFailed)));
      }
    } finally {
      if (mounted) setState(() => _officeBusy = false);
    }
  }

  static bool _canPreview(String ext) =>
      _imageExts.contains(ext) ||
      _videoExts.contains(ext) ||
      _textExts.contains(ext) ||
      ext == 'pdf';

  /// 下载当前文件并交给系统默认应用打开
  Future<void> _openExternal() async {
    if (_openToken != null) return;
    final token = CancelToken();
    setState(() {
      _openToken = token;
      _openProgress = null;
    });
    try {
      await openExternally(_current, cancelToken: token,
          onProgress: (received, total) {
        if (!mounted || token.isCancelled || total <= 0) return;
        setState(() => _openProgress = received / total);
      });
    } catch (_) {
      if (mounted && !token.isCancelled) {
        ScaffoldMessenger.of(context).showSnackBar(appSnack(l10n.openFailed));
      }
    } finally {
      if (mounted && _openToken == token) setState(() => _openToken = null);
    }
  }

  @override
  void dispose() {
    _openToken?.cancel();
    _saveVideoPosition();
    _videoController?.dispose();
    _editController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  /// 为当前文件初始化视频播放器（切换文件时重建）
  void _setupVideo() {
    _saveVideoPosition();
    _trackedPath = null;
    _videoController?.dispose();
    _videoController = null;
    _dragValue = null;
    _videoFailed = false;
    if (!_isVideo) return;
    final path = _current.path;
    _urlOf(_current.contentPath).then((url) {
      if (!mounted || _current.path != path) return;
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      _videoController = c;
      c.initialize().then((_) async {
        final last = await VideoPositions.read(path);
        if (!mounted || _videoController != c) return;
        if (last > Duration.zero && last < c.value.duration) {
          await c.seekTo(last);
        }
        await c.setPlaybackSpeed(_speed);
        if (!mounted || _videoController != c) return;
        _trackedPath = path;
        _savedPosition = last;
        c.addListener(_onVideoTick);
        setState(() {});
        c.play();
      }).catchError((_) {
        if (!mounted || _videoController != c) return;
        setState(() => _videoFailed = true);
      });
    });
  }

  /// 每播放 5 秒记录一次进度，应用被系统结束时也能续播
  void _onVideoTick() {
    final position = _videoController?.value.position;
    if (position != null &&
        (position - _savedPosition).abs() >= const Duration(seconds: 5)) {
      _saveVideoPosition();
    }
  }

  void _saveVideoPosition() {
    final path = _trackedPath;
    final value = _videoController?.value;
    if (path == null || value == null) return;
    _savedPosition = value.position;
    VideoPositions.save(path, value.position, value.duration);
  }

  /// 沉浸模式：仅收起 / 恢复应用内顶栏 + 操作栏（系统状态栏保持可见）
  void _setImmersive(bool value) {
    setState(() => _immersive = value);
  }

  /// 退出文本编辑
  void _exitEdit() {
    setState(() => _editing = false);
  }

  /// 进入文本编辑模式（隐藏顶部栏，底部保留取消 / 保存）
  Future<void> _startEdit() async {
    final path = _current.path;
    setState(() {
      _editing = true;
      _editLoading = true;
    });
    try {
      final url = await _urlOf(_current.contentPath);
      final r = await Dio()
          .get(url, options: Options(responseType: ResponseType.plain));
      if (!mounted || !_editing || _current.path != path) return;
      _editController.text = r.data?.toString() ?? '';
      setState(() => _editLoading = false);
    } catch (_) {
      if (!mounted || !_editing || _current.path != path) return;
      // 读取失败绝不能进入编辑：保存空白内容会覆盖原文件
      _exitEdit();
      ScaffoldMessenger.of(context).showSnackBar(appSnack(l10n.textLoadFailed));
    }
  }

  Future<void> _saveEdit() async {
    if (_editLoading) return;
    final item = _current;
    try {
      await FileApi.updateFileContent(item.path, _editController.text);
      // 旧直链指向旧版本：不更换的话，再次编辑会以旧内容覆盖刚保存的
      _urls[item.contentPath] = FileApi.getDownloadUrl(item.contentPath,
          download: false, useCache: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnack(l10n.saved));
      _exitEdit();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.saveFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 下载当前文件
  Future<void> _downloadCurrent() async {
    try {
      final url = await FileApi.getDownloadUrl(_current.contentPath);
      DownloadManager.instance.startDownload(_current.name, url,
          sourceUri: _current.contentPath, entity: _current.primaryEntity);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(transferSnack(context, l10n.downloadStarted(_current.name)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.downloadFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 分享当前文件（完整配置弹窗）
  Future<void> _shareCurrent() async {
    final share = await showShareDialog(context, _current.name);
    if (share == null || !mounted) return;
    try {
      final siteUrl = await SpUtils.getString('CurrentBaseUrl');
      final path = await ShareApi.createShare(
        _current.path,
        isPrivate: share.password.isNotEmpty,
        expireSeconds: share.expireSeconds,
        password: share.password.isEmpty ? null : share.password,
        remainDownloads: share.remainDownloads,
      );
      final fullUrl = ShareApi.buildFullUrl(siteUrl, path);
      await Clipboard.setData(ClipboardData(text: fullUrl));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.shareLinkCopied(fullUrl)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.createShareFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 删除当前文件（进回收站，返回列表）
  Future<void> _deleteCurrent() async {
    final confirmed = await showAppConfirm(
      context: context,
      title: l10n.delete,
      content: l10n.trashItemConfirm(_current.name),
      danger: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final ok = await deleteWithUnlock(context, [_current.path]);
      if (!ok || !mounted) return;
      // 返回列表并通知刷新
      _changed = true;
      ScaffoldMessenger.of(context).showSnackBar(trashedSnack(context, 1));
      Navigator.pop(context, _changed);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.deleteFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 视频播放 / 暂停
  void _togglePlay() {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    setState(() {
      c.value.isPlaying ? c.pause() : c.play();
    });
  }

  /// 阅读设置弹窗：字号 / 行距
  void _showReaderSettings() {
    showAppSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(pagePad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                const SheetHandle(),
                const SizedBox(height: 16),
                Text(l10n.fontSize,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink3)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final s in const [14.0, 16.0, 18.0, 20.0])
                      ChoiceChip(
                        label: Text('${s.round()}'),
                        selected: _fontSize == s,
                        showCheckmark: false,
                        selectedColor: AppColors.primarySoft,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _fontSize == s
                              ? AppColors.primary
                              : AppColors.ink2,
                        ),
                        onSelected: (_) {
                          setSheet(() {});
                          setState(() => _fontSize = s);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(l10n.lineSpacing,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink3)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final h in const [1.4, 1.7, 2.0])
                      ChoiceChip(
                        label: Text(
                            h == 1.4 ? l10n.spacingCompact : (h == 1.7 ? l10n.spacingNormal : l10n.spacingWide)),
                        selected: _lineHeight == h,
                        showCheckmark: false,
                        selectedColor: AppColors.primarySoft,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _lineHeight == h
                              ? AppColors.primary
                              : AppColors.ink2,
                        ),
                        onSelected: (_) {
                          setSheet(() {});
                          setState(() => _lineHeight = h);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 更多弹窗：重命名 / 详情
  void _showMore() {
    showAppSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(pagePad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              const SheetHandle(),
              const SizedBox(height: 16),
              if (_officeExts.contains(_ext) && _wopiAvailable == true)
                ListTile(
                  leading:
                      Icon(Icons.edit_document, color: AppColors.primary),
                  title: Text(l10n.openInOffice),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openOffice();
                  },
                ),
              ListTile(
                leading: Icon(Icons.drive_file_rename_outline,
                    color: AppColors.primary),
                title: Text(l10n.rename),
                onTap: () {
                  Navigator.pop(ctx);
                  _renameCurrent();
                },
              ),
              ListTile(
                leading: Icon(Icons.info_outline, color: AppColors.ink3),
                title: Text(l10n.details),
                onTap: () {
                  Navigator.pop(ctx);
                  showFileDetailSheet(context, _current.path, _current.name);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 重命名当前文件
  Future<void> _renameCurrent() async {
    final name = await _promptRename();
    if (name == null || name.isEmpty || name == _current.name) return;
    try {
      await FileApi.renameFile(_current.path, name);
      if (!mounted) return;
      final old = _current;
      final slash = old.path.lastIndexOf('/');
      final newPath =
          slash <= 0 ? name : '${old.path.substring(0, slash)}/$name';
      setState(() {
        _items[_index] = FileItemModel(
          type: old.type,
          id: old.id,
          name: name,
          size: old.size,
          path: newPath,
          createdAt: old.createdAt,
          updatedAt: old.updatedAt,
          metadata: old.metadata,
        );
        _changed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(appSnack(l10n.renamed));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.renameFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 重命名输入弹窗
  Future<String?> _promptRename() {
    return showAppInput(
      context: context,
      title: l10n.rename,
      label: l10n.newName,
      hint: l10n.enterNewName,
      initial: _current.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建预览页配色
    Theme.of(context);
    // 顶栏 / 操作栏作为浮层叠加在内容之上（沉浸时滑出），
    // 内容区始终占满屏幕，避免收起控制栏时图片发生位移
    return CallbackShortcuts(
      // 编辑文本时方向键属于输入框
      bindings: _editing
          ? const {}
          : {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _step(-1),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _step(1),
              const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
              const SingleActivator(LogicalKeyboardKey.delete): _deleteCurrent,
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.pop(context, _changed),
            },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: _editing
                ? _buildTextEditor()
                : (_hasSiblings
                    ? PageView.builder(
                        controller: _pageController,
                        onPageChanged: (i) {
                          _setImmersive(false);
                          _openToken?.cancel();
                          _openToken = null;
                          setState(() {
                            _index = i;
                            _wopiAvailable = null;
                            _checkingWopi = false;
                            _officeBusy = false;
                          });
                          _setupVideo();
                          if (!_canPreview(_ext) &&
                              FileType.isDoc(_current.type, _current.name)) {
                            WidgetsBinding.instance
                                .addPostFrameCallback((_) => _decideExternal());
                          }
                        },
                        itemCount: _items.length,
                        itemBuilder: (context, i) => _buildPage(_items[i]),
                      )
                    : _buildPage(_current)),
          ),
          if (!_editing && _hasSiblings && useToolbar(context)) ...[
            if (_index > 0) _buildStepButton(-1),
            if (_index < _items.length - 1) _buildStepButton(1),
          ],
          if (!_editing) _buildTopBar(),
          _buildBottomControlGroup(),
        ],
      ),
    ),
      ),
    );
  }

  /// 切换到相邻文件
  void _step(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _items.length) return;
    _pageController.animateToPage(next,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  /// 宽屏两侧的上一个 / 下一个按钮（鼠标无法横向滑动）
  Widget _buildStepButton(int delta) => Align(
        alignment: delta < 0 ? Alignment.centerLeft : Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: IconButton.filledTonal(
            tooltip: delta < 0 ? l10n.previousFile : l10n.nextFile,
            icon: Icon(delta < 0 ? Icons.chevron_left : Icons.chevron_right),
            onPressed: () => _step(delta),
          ),
        ),
      );

  /// 顶部浮层：返回 + 文件名 + 详情（沉浸时滑出屏幕）
  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        offset: _immersive ? const Offset(0, -1) : Offset.zero,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _immersive ? 0 : 1,
          child: IgnorePointer(
            ignoring: _immersive,
            child: Material(
              color: AppColors.surface,
              elevation: 0.5,
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: kToolbarHeight,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                        color: AppColors.ink,
                        onPressed: () => Navigator.pop(context, _changed),
                      ),
                      Expanded(
                        child: Text(
                          _current.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 单页内容（图片 / 视频 / 文本 / 其他），非图片类型点击同样切换沉浸
  Widget _buildPage(FileItemModel item) {
    final ext = item.name.split('.').last.toLowerCase();
    final Widget child;
    if (_imageExts.contains(ext)) {
      child = _buildImagePage(item);
    } else if (_videoExts.contains(ext)) {
      child = _buildVideoPage(item);
    } else if (_textExts.contains(ext)) {
      child = _buildTextViewer(item);
    } else if (ext == 'pdf') {
      // PDF 自带缩放与点击手势，不包沉浸切换
      return _buildPdfPage(item);
    } else {
      child = _buildExternalPage(item);
    }
    // 图片页已自带点击切换沉浸，其余类型统一包裹点击手势
    if (_imageExts.contains(ext)) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _setImmersive(!_immersive),
      child: child,
    );
  }

  /// 应用内无法显示的文件：图标 + 「用其他应用打开」（下载中显示进度）
  Widget _buildExternalPage(FileItemModel item) {
    if (item.isDir) return const SizedBox.shrink();
    final ext = item.name.split('.').last.toLowerCase();
    final opening = _openToken != null && item.path == _current.path;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(FileType.getIconByTypeAndName(item.type, item.name),
                size: 64,
                color: FileType.getColorByValue(item.type, item.name)),
            const SizedBox(height: 16),
            Text(l10n.previewUnsupported,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.ink3)),
            const SizedBox(height: 20),
            if (opening)
              SizedBox(
                  width: 200,
                  child: LinearProgressIndicator(value: _openProgress))
            else if (_officeExts.contains(ext) && _wopiAvailable == true) ...[
              FilledButton.icon(
                onPressed: _officeBusy ? null : _openOffice,
                icon: _officeBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.edit_document, size: 18),
                label: Text(l10n.openInOffice),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(l10n.openWithApp),
              ),
            ] else
              FilledButton.icon(
                onPressed: _openExternal,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(l10n.openWithApp),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfPage(FileItemModel item) {
    final padding = MediaQuery.of(context).padding;
    return Padding(
      // 让出顶栏与底部操作栏
      padding: EdgeInsets.only(
          top: padding.top + kToolbarHeight, bottom: padding.bottom + 62),
      child: FutureBuilder<String>(
        future: _urlOf(item.contentPath),
        builder: (context, snapshot) {
          if (snapshot.hasError) return _buildExternalPage(item);
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return PdfViewer.uri(
            Uri.parse(snapshot.data!),
            params: PdfViewerParams(
              backgroundColor: AppColors.bg,
              errorBannerBuilder: (_, __, ___, ____) =>
                  _buildExternalPage(item),
            ),
          );
        },
      ),
    );
  }

  Widget _buildImagePage(FileItemModel item) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _setImmersive(!_immersive),
      child: FutureBuilder<String>(
        future: _urlOf(item.contentPath),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.network(snapshot.data!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => _buildExternalPage(item)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoPage(FileItemModel item) {
    if (_videoFailed && item.path == _current.path) {
      return _buildExternalPage(item);
    }
    final c = _videoController;
    if (item.path != _current.path || c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    // 视频铺满内容底层，不叠加任何控件；控制胶囊位于底部浮层组中
    return Center(
      child: AspectRatio(
        aspectRatio: c.value.aspectRatio,
        child: VideoPlayer(c),
      ),
    );
  }

  /// 视频播放控制胶囊：系统相册磨砂半透明大圆角胶囊，
  /// 播放 / 当前时间 / 可拖拽进度 / 总时长 / 音量；
  /// 显隐由底部浮层组统一控制，位置跟随底部菜单栏
  Widget _buildVideoControls(VideoPlayerController c) {
    // 拦截点击，避免胶囊空白区域误触发「点击画面切换显隐」
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(20),
            ),
            child: ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: c,
              builder: (context, value, _) {
                final maxMs = value.duration.inMilliseconds > 0
                    ? value.duration.inMilliseconds.toDouble()
                    : 1.0;
                final curMs = (_dragValue ??
                        value.position.inMilliseconds.toDouble())
                    .clamp(0.0, maxMs);
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  child: Row(
                    children: [
                      _ctrlIconButton(
                        icon: value.isPlaying
                            ? Icons.pause
                            : Icons.play_arrow,
                        onTap: _togglePlay,
                      ),
                      const SizedBox(width: 3),
                      Text(_fmt(value.position),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white)),
                      Expanded(
                        child: SliderTheme(
                          data: SliderThemeData(
                            trackHeight: 2,
                            activeTrackColor: Colors.white,
                            inactiveTrackColor:
                                Colors.white.withValues(alpha: 0.25),
                            thumbColor: Colors.white,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 5),
                            overlayShape: SliderComponentShape.noOverlay,
                          ),
                          child: Slider(
                            value: curMs,
                            max: maxMs,
                            onChanged: (v) =>
                                setState(() => _dragValue = v),
                            onChangeEnd: (v) {
                              c.seekTo(
                                  Duration(milliseconds: v.round()));
                              setState(() => _dragValue = null);
                            },
                          ),
                        ),
                      ),
                      Text(_fmt(value.duration),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white)),
                      const SizedBox(width: 3),
                      _ctrlIconButton(
                        icon: value.volume > 0
                            ? Icons.volume_up
                            : Icons.volume_off,
                        onTap: _toggleVolume,
                      ),
                      _buildSpeedButton(c),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedButton(VideoPlayerController c) {
    String label(double v) =>
        '${v == v.roundToDouble() ? v.toInt() : v}×';
    return PopupMenuButton<double>(
      tooltip: l10n.playbackSpeed,
      initialValue: _speed,
      onSelected: (v) {
        setState(() => _speed = v);
        c.setPlaybackSpeed(v);
      },
      itemBuilder: (_) => [
        for (final v in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
          PopupMenuItem(value: v, child: Text(label(v))),
      ],
      child: Container(
        constraints: const BoxConstraints(minWidth: 36, minHeight: 28),
        alignment: Alignment.center,
        child: Text(label(_speed),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
      ),
    );
  }

  /// 控制条上的小按钮（白色图标，紧凑）
  Widget _ctrlIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return IconButton(
      icon: Icon(icon, color: Colors.white, size: 18),
      onPressed: onTap,
      padding: const EdgeInsets.all(3),
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      visualDensity: VisualDensity.compact,
    );
  }

  /// 视频音量静音 / 恢复（记住切换前音量）
  void _toggleVolume() {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.volume > 0) {
      _lastVolume = c.value.volume;
      c.setVolume(0);
    } else {
      c.setVolume(_lastVolume > 0 ? _lastVolume : 1.0);
    }
  }

  /// 视频时长格式化：mm:ss，超过 1 小时为 h:mm:ss
  String _fmt(Duration d) {
    if (d.isNegative) d = Duration.zero;
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  Widget _buildTextViewer(FileItemModel item) {
    return FutureBuilder<String>(
      future: _urlOf(item.contentPath).then((url) => Dio()
          .get(url, options: Options(responseType: ResponseType.plain))
          .then((r) => r.data?.toString() ?? '')),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
              child: Text(l10n.textLoadFailed, style: TextStyle(color: AppColors.ink3)));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return PageWidth(
          maxWidth: 860,
          child: SingleChildScrollView(
          // 上下加大留白，避免文字贴边 / 底部大段空白
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 48),
          child: item.name.toLowerCase().endsWith('.md')
              ? _buildMarkdown(snapshot.data!)
              : SelectableText(
                  snapshot.data!,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: _fontSize,
                    height: _lineHeight,
                  ),
                ),
          ),
        );
      },
    );
  }

  Widget _buildMarkdown(String data) {
    // 文档内容不可信：链接与图片只放行 http(s)
    bool web(Uri? u) => u != null && (u.scheme == 'http' || u.scheme == 'https');
    final base = Theme.of(context);
    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: MarkdownStyleSheet.fromTheme(base.copyWith(
        textTheme: base.textTheme.apply(
            bodyColor: AppColors.ink, displayColor: AppColors.ink),
      )).copyWith(
        p: TextStyle(
            color: AppColors.ink, fontSize: _fontSize, height: _lineHeight),
      ),
      onTapLink: (_, href, __) {
        final uri = Uri.tryParse(href ?? '');
        if (web(uri)) launchUrl(uri!, mode: LaunchMode.externalApplication);
      },
      // No se cargan solas: revelarían la IP a quien escribió el documento
      imageBuilder: (uri, _, alt) => web(uri)
          ? TextButton.icon(
              onPressed: () =>
                  launchUrl(uri, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(alt == null || alt.isEmpty ? uri.host : alt))
          : Text(alt ?? ''),
    );
  }

  Widget _buildTextEditor() {
    if (_editLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: const EdgeInsets.all(4),
      child: TextField(
        controller: _editController,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        autofocus: true,
        style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.ink),
        cursorColor: AppColors.primary,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: l10n.enterContent,
          hintStyle: TextStyle(color: AppColors.ink3),
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
    );
  }

  /// 底部浮层组：视频控制胶囊 + 快捷操作栏，成对滑入 / 滑出。
  /// 胶囊位于操作栏上方固定间距，位置由底部菜单栏决定
  Widget _buildBottomControlGroup() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        offset: _immersive ? const Offset(0, 1) : Offset.zero,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _immersive ? 0 : 1,
          child: IgnorePointer(
            ignoring: _immersive,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 视频控制胶囊：位于操作栏上方、左右留边距，跟随底部组一起滑入 / 滑出
                if (_isVideo && _videoController != null && !_videoFailed) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: _buildVideoControls(_videoController!),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildActionBarBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 底部快捷操作栏主体（样式参考多选功能栏，按文件类型差异化展示）
  /// 文本编辑态替换为「取消 / 保存」
  Widget _buildActionBarBody() {
    final Widget bar;
    if (_editing) {
      bar = Row(
        children: [
          Expanded(
            child: _PreviewAction(
              icon: Icons.close,
              label: l10n.cancel,
              onTap: _exitEdit,
            ),
          ),
          Expanded(
            child: _PreviewAction(
              icon: Icons.check,
              label: l10n.save,
              onTap: _saveEdit,
            ),
          ),
        ],
      );
    } else {
      final items = <Widget>[
        if (_textExts.contains(_ext)) ...[
          // 写入快捷方式会覆盖它本身
          if (!_current.isShortcut)
            _PreviewAction(
              icon: Icons.edit_outlined,
              label: l10n.edit,
              onTap: _startEdit,
            ),
          _PreviewAction(
            icon: Icons.format_size,
            label: l10n.fontSize,
            onTap: _showReaderSettings,
          ),
        ],
        if (_isPdf)
          _PreviewAction(
            icon: Icons.open_in_new,
            label: l10n.open,
            onTap: _openExternal,
          ),
        _PreviewAction(
          icon: Icons.download_outlined,
          label: l10n.download,
          onTap: _downloadCurrent,
        ),
        if (_isImage || _isVideo) ...[
          if (!_current.isShortcut)
            _PreviewAction(
              icon: Icons.share_outlined,
              label: l10n.share,
              onTap: _shareCurrent,
            ),
          _PreviewAction(
            icon: Icons.delete_outline,
            label: l10n.delete,
            danger: true,
            onTap: _deleteCurrent,
          ),
        ],
        _PreviewAction(
          icon: Icons.more_horiz,
          label: l10n.more,
          onTap: _showMore,
        ),
      ];
      bar = Row(
        children: [for (final it in items) Expanded(child: it)],
      );
    }
    return Container(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SizedBox(height: 62, child: bar),
          ),
        ),
      ),
    );
  }
}

/// 预览页底部操作项（样式与存储页多选功能栏保持一致）
class _PreviewAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;

  const _PreviewAction({
    required this.icon,
    required this.label,
    this.danger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.ink2;
    return InkWell(
      onTap: onTap,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11.5,
                    color: danger ? AppColors.danger : AppColors.ink2)),
          ],
        ),
      ),
    );
  }
}
