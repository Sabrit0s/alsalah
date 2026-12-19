import 'package:material_ui/material_ui.dart';

import '../../../core/content/content_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../prayer_times/data/adhan_sounds.dart';
import '../../../core/layout/responsive.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('عن الصلاح')),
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
              const ListTile(
                leading: Icon(Icons.volunteer_activism_outlined),
                title: Text('مجاني بالكامل'),
                subtitle: Text('بدون إعلانات، بدون اشتراكات، بدون تتبع'),
              ),
              const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('خصوصيتك محفوظة'),
                subtitle: Text(
                  'بياناتك وموقعك على موبايلك بس، ومش بيتبعتوا لأي مكان. '
                  'الاستثناء الوحيد شاشة "أقرب مسجد" لو وافقت: موقعك بيتبعت '
                  'مقرّب لحوالي 100 متر لـ OpenStreetMap عشان تجيب المساجد.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text('نص القرآن الكريم'),
                subtitle: Text('مصحف Tanzil (الرسم العثماني) من tanzil.net، منقول كما هو'),
              ),
              const ListTile(
                leading: Icon(Icons.auto_stories_outlined),
                title: Text('التفسير والترجمة'),
                subtitle: Text(
                  'التفسير الميسر من مجمع الملك فهد لطباعة المصحف الشريف، '
                  'والترجمة الإنجليزية Saheeh International، الاتنين عن tanzil.net',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.format_quote_outlined),
                title: Text('الأحاديث وشرحها'),
                subtitle: Text(
                  'الأحاديث المشروحة من موسوعة الأحاديث النبوية المترجمة (HadeethEnc.com)، '
                  'والأربعين النووية والقدسية عن مشروع hadith-api، كلها منقولة كما هي',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.map_outlined),
                title: Text('خريطة المساجد'),
                subtitle: Text('© OpenStreetMap contributors (بيانات ODbL)'),
              ),
              const ListTile(
                leading: Icon(Icons.calculate_outlined),
                title: Text('المواقيت'),
                subtitle: Text('محسوبة على الجهاز بطريقة الهيئة المصرية العامة للمساحة'),
              ),
              for (final c in credits)
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: Text('صوت الأذان: ${c.muezzin}'),
                  subtitle: Text([c.license, c.source, ?c.changes].join('\n')),
                ),
              const ListTile(
                leading: Icon(Icons.calendar_month_outlined),
                title: Text('التقويم الهجري'),
                subtitle: Text(
                    'محسوب على الجهاز بتقويم أم القرى (مكتبة hijri، رخصة BSD)'),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('تراخيص المكتبات'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'الصلاح',
                  applicationVersion: info.version,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '${info.developerLabel}: ${info.developer}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                'الإصدار ${info.version}',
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
