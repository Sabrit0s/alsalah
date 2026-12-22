import 'package:material_ui/material_ui.dart';

import '../../../core/content/content_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../prayer_times/data/adhan_sounds.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/widgets/developer_credit.dart';
import '../../../core/i18n/tr.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('عن الصلاح'))),
      body: FutureBuilder(
        future: (
          ContentRepository.dedication(),
          ContentRepository.appInfo(),
          AdhanSoundsRepository.load(),
        ).wait,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (d, info, sounds) = snap.data!;
          // تسجيلات الأذان بأسماء أصحابها ورخصها (رخص CC BY بتطلب ده).
          final credits = {
            for (final x in sounds.where((x) => x.kind == AdhanSoundKind.recording))
              x.source: x,
          }.values;
          return ListView(
            padding: readableInsets(context, const EdgeInsets.all(24)),
            children: [
              Text(
                info.nameAr,
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              Text(
                info.slogan,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: AppFonts.scripture,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 28),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(d.title, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 4),
                      Text(
                        d.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final dua in d.duas) ...[
                        Text(
                          dua.text,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: AppFonts.scripture,
                            fontSize: 19,
                            height: 1.9,
                          ),
                        ),
                        if (dua.source != null)
                          Text('(${dua.source})', style: theme.textTheme.bodySmall),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: Icon(Icons.volunteer_activism_outlined),
                title: Text(tr('مجاني بالكامل')),
                subtitle: Text(tr('بدون إعلانات، بدون اشتراكات، بدون تتبع')),
              ),
              ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text(tr('خصوصيتك محفوظة')),
                subtitle: Text(
                  tr('بياناتك وموقعك على موبايلك بس، ومش بيتبعتوا لأي مكان. الاستثناء الوحيد شاشة "أقرب مسجد" لو وافقت: المساجد بتظهر الأول من قايمة جوه التطبيق، وبعدين موقعك بيتبعت مقرّب لحوالي 100 متر لسيرفرات Overpass اللي فيها بيانات OpenStreetMap علشان نزوّد أي مسجد جديد.'),
                ),
              ),
              ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text(tr('نص القرآن الكريم')),
                subtitle: Text(tr('مصحف Tanzil (الرسم العثماني) من tanzil.net، منقول كما هو')),
              ),
              ListTile(
                leading: Icon(Icons.headphones_outlined),
                title: Text(tr('التلاوات')),
                subtitle: Text(
                  tr('من EveryAyah.com (ملف لكل آية) ومن mp3quran.net (ملف لكل سورة، بإذن منهم)، منقولة كما هي'),
                ),
              ),
              ListTile(
                leading: Icon(Icons.auto_stories_outlined),
                title: Text(tr('التفسير والترجمة')),
                subtitle: Text(
                  tr('التفسير الميسر من مجمع الملك فهد لطباعة المصحف الشريف، والترجمة الإنجليزية Saheeh International، الاتنين عن tanzil.net'),
                ),
              ),
              ListTile(
                leading: Icon(Icons.format_quote_outlined),
                title: Text(tr('الأحاديث وشرحها')),
                subtitle: Text(
                  tr('الأحاديث المشروحة من موسوعة الأحاديث النبوية المترجمة (HadeethEnc.com)، والأربعين النووية والقدسية عن مشروع hadith-api، كلها منقولة كما هي'),
                ),
              ),
              ListTile(
                leading: Icon(Icons.map_outlined),
                title: Text(tr('خريطة المساجد')),
                subtitle: Text(tr('© OpenStreetMap contributors (بيانات ODbL)')),
              ),
              ListTile(
                leading: Icon(Icons.location_city_outlined),
                title: Text(tr('أسماء المدن والمراكز')),
                subtitle: Text(tr('© OpenStreetMap contributors (ODbL) و GeoNames (CC BY 4.0)')),
              ),
              ListTile(
                leading: Icon(Icons.calculate_outlined),
                title: Text(tr('المواقيت')),
                subtitle: Text(tr('محسوبة على الجهاز بطريقة الهيئة المصرية العامة للمساحة')),
              ),
              for (final c in credits)
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: Text(trf('صوت الأذان: {0}', [c.muezzin])),
                  subtitle: Text([c.license, c.source, ?c.changes].join('\n')),
                ),
              ListTile(
                leading: Icon(Icons.calendar_month_outlined),
                title: Text(tr('التقويم الهجري')),
                subtitle: Text(
                    tr('محسوب على الجهاز بتقويم أم القرى (مكتبة hijri، رخصة BSD)')),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(tr('تراخيص المكتبات')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: tr('الصلاح'),
                  applicationVersion: info.version,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '${tr(info.developerLabel)}: ${tr(info.developer)}\n${developerCopyright()}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                trf('الإصدار {0}', [info.version]),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}
