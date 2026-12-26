# مصادر المحتوى

كل محتوى شرعي في التطبيق يجب أن يُسجَّل هنا قبل إضافته.

| المحتوى | المصدر | الترخيص / الشروط | تمت المراجعة بواسطة | الحالة |
|---|---|---|---|---|
| نص القرآن (الرسم العثماني، الإصدار 1.1) | Tanzil.net | Creative Commons Attribution 3.0 — نسخ حرفي، ممنوع التعديل (`content/quran/LICENSE-tanzil.txt`) | فريق Tanzil | ✅ مضاف — 6236 آية، SHA-256 مسجّلة |
| بيانات السور والأجزاء | Tanzil.net (`quran-data.xml`) | Tanzil | — | ✅ مضاف |
| الآيات المختارة (آية اليوم والتذكيرات) | مراجع فقط في `content/quran/selected_ayat.json` (61 مقطع)، والنص من Tanzil | — | — | ✅ مضاف (الاختيار يحتاج مراجعة شرعية) |
| ترتيب سطور المصحف (604 صفحة، 15 سطر) | مصحف المدينة طبعة 1441، عبر [MohamadHajjRabee/quran-qcf4](https://github.com/MohamadHajjRabee/quran-qcf4) @5130511 (ملف الصفحات JSON بس) | MIT (`content/quran/LICENSE-quran-qcf4.md`)؛ الخطوط اللي في المستودع ده مش مستخدمة | — | ✅ مضاف (بيتحمّل بـ `Fetch mushaf layout`، والنص نفسه من Tanzil) |
| خط المصحف | Amiri Quran — Google Fonts | SIL Open Font License | — | ✅ مضاف |
| التلاوات الصوتية (32 قارئ، ملف لكل آية) | [EveryAyah.com](https://everyayah.com) — الخمسة الأوائل: الحصري (Husary_64kbps)، المنشاوي (Minshawy_Murattal_128kbps)، عبد الباسط (Abdul_Basit_Murattal_64kbps)، العفاسي (Alafasy_64kbps)، السديس (Abdurrahmaan_As-Sudais_64kbps)؛ والباقيين بأسماء فولدراتهم في `.github/workflows/audio-manifest.yml` وفي `content/audio/<id>.json` (حقل `folder`) | مستخدمة على نطاق واسع في التطبيقات المجانية؛ **يُستحسن تأكيد الإذن من EveryAyah قبل النشر** | — | ✅ مضاف |
| التفسير الميسر | مجمع الملك فهد لطباعة المصحف الشريف، عبر [Tanzil.net](https://tanzil.net/trans/) (`ar.muyassar`) | Tanzil: للاستخدام غير التجاري مع ذكر المصدر والمترجم | `content/tafsir/ar.muyassar.txt.sha256` | ✅ مضاف (بيتحمّل بـ `Fetch tafsir and translation`) |
| الترجمة الإنجليزية | Saheeh International، عبر [Tanzil.net](https://tanzil.net/trans/) (`en.sahih`) | نفس شروط Tanzil | `content/tafsir/en.sahih.txt.sha256` | ✅ مضاف |
| الأربعون النووية (42) والأربعون القدسية (40) | [fawazahmed0/hadith-api](https://github.com/fawazahmed0/hadith-api) (`ara-nawawi`، `ara-qudsi`) | Unlicense (ملك عام) | `content/hadith/*.json.sha256` | ✅ مضاف (يحتاج مراجعة شرعية) |
| الأحاديث المشروحة (الحديث، الدرجة، التخريج، الشرح، الفوائد) | [موسوعة الأحاديث النبوية المترجمة HadeethEnc.com](https://hadeethenc.com) عبر واجهتهم `api/v1` بالعربي | شروطهم: مسموح التنزيل للاستخدام من غير نت، بشرط ذكر المصدر وعدم تعديل النص ([الشروط](https://documenter.getpostman.com/view/5211979/TVev3j7q)) | `content/hadith/hadeethenc-ar.json.sha256` | ✅ مضاف (يحتاج مراجعة شرعية) |
| خريطة المساجد وبياناتها | [OpenStreetMap](https://www.openstreetmap.org/copyright): الخريطة من tile.openstreetmap.org، والمساجد من Overpass API، وقت فتح الشاشة بس | ODbL، مع ذكر "© OpenStreetMap contributors" على الخريطة وفي "عن الصلاح" | — | ✅ مضاف |
| مدن ومراكز مصر (اختيار الموقع من غير GPS) | [OpenStreetMap](https://www.openstreetmap.org/copyright) (Geofabrik) و[GeoNames](https://www.geonames.org/): `content/places/egypt.json` من workflow `Fetch places` | ODbL و CC BY 4.0، مع ذكر المصدرين في "عن الصلاح" | — | ✅ مضاف |
| بصمات ملفات التلاوة (SHA-256) | متولّدة بـ GitHub Action (`Build audio manifests`) من EveryAyah — 6236 ملف لكل قارئ، 0 ناقص (والاختبار `reciters_list_test` بيتأكد من ده) | — | — | ✅ `content/audio/*.json` |
| أذكار الصباح والمساء (48 ذكر) | حصن المسلم — عبر [Seen-Arabic/Morning-And-Evening-Adhkar-DB](https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB) @39d422f | MIT | — | ✅ مضاف (يحتاج مراجعة شرعية) |
| أذكار النوم + بعد الصلاة (21 ذكر) | حصن المسلم — عبر [kosratdev/muslim-data-android](https://github.com/kosratdev/muslim-data-android) @f7968b8 | Apache 2.0 | — | ✅ مضاف (يحتاج مراجعة شرعية) |
| الأدعية: حصن المسلم كامل (11 قسم، 129 باب، 222 دعاء) | نفس المصدر: kosratdev/muslim-data-android @f7968b8 (`tools/build_adhkar.py`) | Apache 2.0 | — | ✅ مضاف (يحتاج مراجعة شرعية) |
| أسماء الله الحسنى (99) | نفس المصدر | Apache 2.0 | — | ✅ مضاف (يحتاج مراجعة شرعية) |
| أصوات الأذان | `content/adhan/sounds.json` — صوت الإشعار العادي، اهتزاز بس، وأذان **أحمد خلف** (تسجيلين + نسخة للفجر) من [github.com/nandxorandor/Athan](https://github.com/nandxorandor/Athan) (التسجيلات بصوت صاحب المستودع، والـ README بيقول: "The three `Developer_Athan-*` recordings are mine, under CC BY 4.0"). التعديلات: ضبط مستوى الصوت (-16 LUFS)، MP3 أحادي 64kbps، ونسخة iOS أول 30 ثانية. اسمه والرخصة مكتوبين في شاشة "عن الصلاح" | CC BY 4.0 | ذكر الاسم + رابط الرخصة + ذكر التعديلات | ✅ |
| أذان الحرم المكي | تسجيلين من Wikimedia Commons: [Adhan, Great Mosque of Mecca - Jan 21, 2013](https://commons.wikimedia.org/wiki/File:Adhan,_Great_Mosque_of_Mecca_-_Jan_21,_2013.webm) (Seyfula Islam) و[Maghrib Adhan at the Masjid al Haram, Mecca - 25 Feb, 2012](https://commons.wikimedia.org/wiki/File:Maghrib_Adhan_at_the_Masjid_al_Haram,_Mecca_-_25_Feb,_2012.webm) (3omar Faruq)، اتحمّلوا بـ `.github/workflows/fetch-haram-adhan.yml` وبياناتهم في `content/adhan/haram_sources.json`. التعديلات: الصوت بس، قصّ الأذان، ضبط مستوى الصوت (-16 LUFS)، MP3 أحادي 64kbps، ونسخة iOS أول 30 ثانية. أذان الفجر معاهم بصوت أحمد خلف. التسجيلات من زوار، والمؤذن نفسه ماعطاش إذن مكتوب | CC BY 3.0 | ذكر اسم صاحب التسجيل + رابط الرخصة + ذكر التعديلات | ✅ |
| أذان المسجد النبوي وأذان فجر بسيم عزمي | من Wikimedia Commons: [33937 ejaz215 call-to-prayer-from-the-prophet-s-mo.ogg](https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg) (ejaz215 على Freesound) و[Eid al-Fitr Fajr azan at Malmö Mosque - 19 August 2012](https://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malm%C3%B6_Mosque_-_19_August_2012.webm) (قناة المركز الإسلامي في مالمو)، اتحمّلوا بـ `.github/workflows/fetch-more-adhan.yml` وبياناتهم في `content/adhan/more_sources.json`. التعديلات: الصوت بس، ضبط مستوى الصوت (-16 LUFS)، MP3 أحادي 64kbps، ونسخة iOS أول 30 ثانية | CC BY 3.0 | ذكر اسم صاحب التسجيل + رابط الرخصة + ذكر التعديلات | ✅ |
| التقويم الهجري (تقويم أم القرى) | مكتبة [hijri](https://pub.dev/packages/hijri) 3.0.1 (جداول أم القرى جوه المكتبة، محسوب على الجهاز) | BSD 2-Clause (نص الرخصة في شاشة "تراخيص المكتبات") | — | ✅ مضاف (المناسبات تحتاج مراجعة شرعية) |
| الانحراف المغناطيسي (للقبلة) | نموذج WMM-2025 عبر مكتبة [geomag](https://pub.dev/packages/geomag) 0.3.0 | MIT (والنموذج نفسه من NOAA، ملك عام) | — | ✅ مضاف |
| خط Tajawal + خط Amiri | Google Fonts | SIL Open Font License (الملفات في `assets/fonts/`) | — | ✅ مضاف |
| التلاوات بملف لكل سورة (11 شيخ) | [mp3quran.net](https://mp3quran.net) — بإذن منهم (المستخدم أخده 21 ديسمبر، والنص لسه هيتحفظ) | حسب الإذن | — | ✅ مضاف (يحتاج حفظ نص الإذن) |
| تفاسير بتتحمّل: السعدي، ابن كثير، البغوي، القرطبي، الطبري | [quran.com API v4](https://api.quran.com/api/v4) (tafsirs 91، 14، 94، 90، 15)، محفوظة في `downloads/tafsir/` ببصمة SHA-256 (`content/tafsir/downloads.json`)، ومتولّدة بـ `Fetch tafsirs` | كتب تراثية؛ شروط quran.com لاستخدام النص الرقمي محتاجة تأكيد | — | ✅ مضاف (يحتاج مراجعة شرعية وتأكيد الشروط) |
| ألوان التجويد | بيانات التجويد في [quran.com](https://api.quran.com/api/v4/quran/verses/uthmani_tajweed) (text_uthmani_tajweed)، متطابقة حرف بحرف على نص Tanzil بـ `tool/build_tajweed.py` (`content/quran/tajweed.json`)؛ النص نفسه ما اتغيرش | شروط quran.com | — | ✅ مضاف (يحتاج مراجعة عيّنة من شيخ متخصص في التجويد) |
| دعاء الإهداء | صحيح مسلم (دعاء الصلاة على الميت) | نص حديث | — | ✅ مضاف |

## طريقة توليد الأذكار
الملفات في `content/adhkar/` متولّدة بالسكريبت `tools/build_adhkar.py` من المصادر أعلاه، والنص منقول **حرفيًا** بدون تعديل.
لإعادة التوليد: راجع التعليمات أول السكريبت.

## نص القرآن
يُحمَّل من Tanzil.net بواسطة GitHub Action (`Fetch Quran text`)، ويتم التأكد إنه 114 سورة و6236 آية، ومعاه بصمة SHA-256.

## قواعد
1. لا يُضاف نص قرآني أو حديث إلا من مصدر موثّق ومذكور هنا.
2. لكل حديث: المصدر + الدرجة (صحيح/حسن/ضعيف).
3. ممنوع توليد أو تعديل أي نص شرعي بالذكاء الاصطناعي.
4. أي تعديل في المحتوى يُسجَّل في سجل التغييرات ويُراجع.
