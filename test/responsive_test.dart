import 'package:alsalah/core/layout/responsive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('الموبايل: مفيش مسافة زيادة', () {
    expect(sideGutter(390), 0);
    expect(sideGutter(kReadableWidth), 0);
  });

  test('التابلت: المحتوى في النص بالعرض المريح', () {
    expect(sideGutter(1280), (1280 - kReadableWidth) / 2);
    expect(1280 - 2 * sideGutter(1280), kReadableWidth);
    expect(sideGutter(1280, maxWidth: kQuranWidth), (1280 - kQuranWidth) / 2);
  });

  test('مربعات الرئيسية: 2 على الموبايل و3 على الشاشات العريضة', () {
    expect(gridColumnsFor(350), 2);
    expect(gridColumnsFor(539), 2);
    expect(gridColumnsFor(540), 3);
    expect(gridColumnsFor(920), 3);
  });

  testWidgets('ReadableWidth ما يعديش العرض المحدد', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: ReadableWidth(child: SizedBox.expand(key: Key('c'))),
      ),
    );
    expect(tester.getSize(find.byKey(const Key('c'))).width, kReadableWidth);
  });
}
