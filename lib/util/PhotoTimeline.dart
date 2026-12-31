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
