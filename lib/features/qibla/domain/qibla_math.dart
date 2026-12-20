import 'package:adhan/adhan.dart' show Coordinates, Qibla;
import 'package:geomag/geomag.dart';
import '../../../core/i18n/tr.dart';

/// حسابات القبلة. كلها على الجهاز ومن غير إنترنت.

/// اتجاه القبلة بالدرجات من الشمال الجغرافي، باتجاه عقارب الساعة.
double qiblaBearing(double lat, double lng) =>
    Qibla(Coordinates(lat, lng)).direction;

/// الانحراف المغناطيسي في المكان ده (موجب = الشمال المغناطيسي شرق
/// الجغرافي)، من نموذج WMM. بيتجمع على قراية البوصلة المغناطيسية
/// عشان نوصل للشمال الجغرافي.
double magneticDeclination(double lat, double lng, [DateTime? date]) =>
    GeoMag().calculate(lat, lng, 0, date ?? DateTime.now()).dec;

/// أي زاوية لـ 0..360.
double normalize360(double deg) {
  final d = deg % 360;
  return d < 0 ? d + 360 : d;
}

/// تلف قد إيه عشان تبقى ناحية القبلة: من −180 لـ 180.
/// موجب = لف يمين (مع عقارب الساعة)، سالب = لف شمال.
double turnAngle(double qibla, double heading) {
  final d = normalize360(qibla - heading);
  return d > 180 ? d - 360 : d;
}

/// لو البوصلة فضلت مثبّتة على نفس القراية المدة دي، يبقى مفيش حساس شغال.
const Duration kCompassCheckDuration = Duration(seconds: 4);

/// السماحية اللي بنعتبر فيها إنك متجه للقبلة.
const double kFacingTolerance = 5;

bool isFacingQibla(double turn) => turn.abs() <= kFacingTolerance;

/// تنعيم قراية البوصلة عشان السهم ما يترعشش، مع مراعاة إن 359 جنب 1.
double smoothHeading(double? previous, double next, {double factor = 0.2}) {
  if (previous == null) return normalize360(next);
  return normalize360(previous + turnAngle(next, previous) * factor);
}

/// الجملة اللي تحت السهم.
String turnHint(double turn) {
  if (isFacingQibla(turn)) return tr('إنت متجه للقبلة');
  final n = turn.abs().round();
  return turn > 0 ? trf('لف يمين {0}°', [n]) : trf('لف شمال {0}°', [n]);
}
