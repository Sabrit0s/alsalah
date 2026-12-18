import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// أقصى عرض مريح للقراية (القوايم والكروت) على التابلت والوضع العرضي.
const double kReadableWidth = 720;

/// أقصى عرض لصفحة المصحف: أوسع شوية عشان سطور الآيات.
const double kQuranWidth = 760;

/// أقصى عرض للرئيسية: أوسع عشان مربعاتها تزيد على الشاشات الكبيرة.
const double kHomeWidth = 960;

/// المسافة الجانبية اللي تخلّي المحتوى في النص بعرض [maxWidth] على الأكتر.
///
/// بتتحط في padding بتاع القايمة نفسها (مش حوالين القايمة)، عشان السحب
/// يشتغل من أي مكان في الشاشة.
double sideGutter(double screenWidth, {double maxWidth = kReadableWidth}) =>
    math.max(0, (screenWidth - maxWidth) / 2);

/// [base] + المسافة الجانبية حسب عرض الشاشة الحالي.
EdgeInsets readableInsets(
  BuildContext context,
  EdgeInsets base, {
  double maxWidth = kReadableWidth,
}) {
  final g = sideGutter(MediaQuery.sizeOf(context).width, maxWidth: maxWidth);
  return base.copyWith(left: base.left + g, right: base.right + g);
}

/// عدد أعمدة مربعات الرئيسية حسب العرض المتاح: 2 على الموبايل، و4 لما
/// تكفي (التابلت والوضع العرضي). مفيش 3 عشان المربعات الأربعة تفضل صفوف كاملة.
int gridColumnsFor(double width, {double minTileWidth = 180}) =>
    width >= minTileWidth * 4 ? 4 : 2;

/// للشاشات اللي مش قايمة: المحتوى في النص بعرض [maxWidth] على الأكتر.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({
    super.key,
    required this.child,
    this.maxWidth = kReadableWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
