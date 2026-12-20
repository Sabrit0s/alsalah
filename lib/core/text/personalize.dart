import '../settings/settings_service.dart';
import '../i18n/tr.dart';

/// صياغة النصوص حسب اسم المستخدم ونوعه.
///
/// كل النصوص الموجّهة للمستخدم (خصوصًا الإشعارات) تمر من هنا
/// عشان الصيغة تبقى صحيحة: "اقرأ" للذكر و"اقرئي" للأنثى،
/// ولو مفيش اسم تتشال المناداة خالص.
class Personalize {
  const Personalize({this.name, this.gender});

  final String? name;
  final Gender? gender;

  factory Personalize.fromSettings(SettingsService s) =>
      Personalize(name: s.userName, gender: s.gender);

  bool get hasName => name != null && name!.trim().isNotEmpty;

  /// "يا أحمد، " أو "" لو مفيش اسم.
  String get vocative => hasName ? trf('يا {0}، ', [name!.trim()]) : '';

  /// " يا أحمد" (بمسافة في الأول) أو "" لو مفيش اسم.
  String get trailingName => hasName ? trf(' يا {0}', [name!.trim()]) : '';

  /// يختار الصيغة المناسبة للنوع. لو النوع مش محدد يرجع [neutral] أو صيغة المذكر.
  String pick({required String male, required String female, String? neutral}) {
    return switch (gender) {
      Gender.female => female,
      Gender.male => male,
      null => neutral ?? male,
    };
  }
}
