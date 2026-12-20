import '../i18n/tr.dart';
/// تنسيق الوقت بنظام 12 ساعة مع ص/م.
String formatTime(DateTime t) {
  final local = t.toLocal();
  var h = local.hour % 12;
  if (h == 0) h = 12;
  final m = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? tr('ص') : tr('م');
  return '$h:$m $period';
}

/// تنسيق المدة المتبقية: 01:23:45
String formatCountdown(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}
