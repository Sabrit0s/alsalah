import 'package:alsalah/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('اختيار الوضع: كل اختيار ليه ThemeMode مختلف', () {
    expect(themeModeFromSetting('system'), ThemeMode.system);
    expect(themeModeFromSetting('light'), ThemeMode.light);
    expect(themeModeFromSetting('dark'), ThemeMode.dark);
    expect(
      themeModeOptions.map((o) => themeModeFromSetting(o.$1)).toSet().length,
      themeModeOptions.length,
    );
  });

  test('قيمة مش معروفة = حسب الموبايل', () {
    expect(themeModeFromSetting(''), ThemeMode.system);
    expect(themeModeFromSetting('blue'), ThemeMode.system);
  });
}
