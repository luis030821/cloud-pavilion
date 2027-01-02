import 'package:cloudpavilion/model/FileItemModel.dart';

typedef MonthGroup = ({DateTime month, List<FileItemModel> files});

/// 拍摄时间：优先 EXIF，其次修改时间（照片备份会写入拍摄时间）
DateTime takenAt(FileItemModel file) {
  final exif = file.metadata?['exif:taken_at'] ?? '';
  // EXIF 是相机当地时间，服务端却标为 UTC：只取字面值，不做时区换算
  if (exif.length >= 19) {
    final taken = DateTime.tryParse(exif.substring(0, 19));
    if (taken != null) return taken;
  }
  return DateTime.tryParse(file.updatedAt ?? file.createdAt ?? '')?.toLocal() ??
      DateTime(1970);
}

/// 按拍摄时间排序并按月分组。服务端逐层文件夹返回结果，不是全局有序的
List<MonthGroup> groupByMonth(Iterable<FileItemModel> files,
    {bool ascending = false}) {
  final dated = [for (final f in files) (at: takenAt(f), file: f)]..sort(
      (a, b) => ascending ? a.at.compareTo(b.at) : b.at.compareTo(a.at));
  final groups = <MonthGroup>[];
  for (final (:at, :file) in dated) {
    final month = DateTime(at.year, at.month);
    if (groups.isEmpty || groups.last.month != month) {
      groups.add((month: month, files: []));
    }
    groups.last.files.add(file);
  }
  return groups;
}

/// 手机相册的缩放层级：从近到远
enum GalleryLevel {
  day(3),
  compact(5),
  month(7),
  year(10);

  final int columns;
  const GalleryLevel(this.columns);

  DateTime period(DateTime at) => switch (this) {
        day || compact => DateTime(at.year, at.month, at.day),
        month => DateTime(at.year, at.month),
        year => DateTime(at.year),
      };
}

/// 时间线的一行：分组标题或一排缩略图。
/// [start] 为本行（标题则为本组）第一项的下标，[count] 为本行（本组）数量
typedef GalleryRow = ({DateTime period, int start, int count, bool header});

/// [dates] 必须已按时间排序
List<GalleryRow> galleryRows(List<DateTime> dates, GalleryLevel level) {
  final rows = <GalleryRow>[];
  var start = 0;
  while (start < dates.length) {
    final period = level.period(dates[start]);
    var end = start + 1;
    while (end < dates.length && level.period(dates[end]) == period) {
      end++;
    }
    rows.add(
        (period: period, start: start, count: end - start, header: true));
    for (var i = start; i < end; i += level.columns) {
      final count = end - i < level.columns ? end - i : level.columns;
      rows.add((period: period, start: i, count: count, header: false));
    }
    start = end;
  }
  return rows;
}
