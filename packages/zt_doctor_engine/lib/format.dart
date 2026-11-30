/// `512 MB`, `3.4 GB`, `1.8 TB`: sizes as a person reads them.
String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit < 3 || value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

/// `3 d`, `5 h`, `40 min`: an age in the evidence lines, which are not
/// translated.
String formatAge(Duration age) {
  if (age.inDays >= 2) return '${age.inDays} d';
  if (age.inHours >= 1) return '${age.inHours} h';
  return '${age.inMinutes} min';
}
