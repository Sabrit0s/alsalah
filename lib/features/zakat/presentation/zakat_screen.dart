import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/zakat.dart';
import '../../../core/i18n/tr.dart';

/// حاسبة الزكاة: الفلوس والدهب والفضة والتجارة، مقارنة بالنصاب.
/// الأسعار بيكتبها المستخدم، فمفيش إنترنت، والأرقام محفوظة على الموبايل بس.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  SettingsService get _s => SettingsService.instance;
  late ZakatInput _in = ZakatInput.decode(_s.zakatJson);
  final Map<String, TextEditingController> _c = {};

  TextEditingController _ctrl(String key, double v) =>
      _c[key] ??= TextEditingController(text: v == 0 ? '' : _plain(v));

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(String key) => double.tryParse(_c[key]?.text.trim() ?? '') ?? 0;

  void _changed({NisabBasis? basis}) {
    setState(() {
      _in = ZakatInput(
        cash: _num('cash'),
        gold24: _num('g24'),
        gold21: _num('g21'),
        gold18: _num('g18'),
        silverGrams: _num('silver'),
        tradeGoods: _num('trade'),
        receivables: _num('recv'),
        debtsDue: _num('debts'),
        goldPrice24: _num('gp'),
        silverPrice: _num('sp'),
        basis: basis ?? _in.basis,
      );
    });
    _s.setZakatJson(_in.encode());
  }

  Widget _field(String key, String label, double v, {String? hint, String? suffix}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _ctrl(key, v),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixText: suffix ?? tr('جنيه'),
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (_) => _changed(),
      ),
    );
  }

  Future<void> _clear() async {
    for (final c in _c.values) {
      c.clear();
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = computeZakat(_in);
    Widget section(String t) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Text(t, style: theme.textTheme.titleMedium),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('حاسبة الزكاة')),
        actions: [
          IconButton(tooltip: tr('امسح الأرقام'), onPressed: _clear, icon: const Icon(Icons.restart_alt)),
        ],
      ),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: [
          _ResultCard(result: r, basis: _in.basis),
          section(tr('أسعار النهارده')),
          Text(
            tr('اكتب السعر من محل الدهب أو البنك، والتطبيق مش بيجيبه من النت.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          _field('gp', tr('سعر جرام الدهب عيار 24'), _in.goldPrice24),
          _field('sp', tr('سعر جرام الفضة'), _in.silverPrice),
          SegmentedButton<NisabBasis>(
            segments: [
              ButtonSegment(value: NisabBasis.gold, label: Text(tr('النصاب بالدهب (85 جم)'))),
              ButtonSegment(value: NisabBasis.silver, label: Text(tr('بالفضة (595 جم)'))),
            ],
            selected: {_in.basis},
            onSelectionChanged: (v) => _changed(basis: v.first),
          ),
          section(tr('اللي عندك')),
          _field('cash', tr('فلوس كاش وفي البنك'), _in.cash),
          _field('g24', tr('دهب عيار 24'), _in.gold24, suffix: tr('جم')),
          _field('g21', tr('دهب عيار 21'), _in.gold21, suffix: tr('جم')),
          _field('g18', tr('دهب عيار 18'), _in.gold18, suffix: tr('جم')),
          _field('silver', tr('فضة'), _in.silverGrams, suffix: tr('جم')),
          _field('trade', tr('بضاعة تجارة (بسعر البيع)'), _in.tradeGoods),
          _field('recv', tr('فلوس ليك عند حد ومتوقع ترجع'), _in.receivables),
          section(tr('اللي عليك')),
          _field('debts', tr('ديون لازم تتدفع دلوقتي'), _in.debtsDue),
          const SizedBox(height: 8),
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                tr('الزكاة ربع العشر (2.5%) لما المال يوصل النصاب ويعدّي عليه سنة هجرية كاملة. في مسائل فيها خلاف، زي دهب الزينة والنصاب بالدهب ولا بالفضة، فاسأل شيخ تثق فيه قبل ما تعتمد على الرقم ده.'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('الأرقام دي محفوظة على موبايلك بس.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.basis});
  final ZakatResult result;
  final NisabBasis basis;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final String headline;
    final String detail;
    if (!r.hasNisab) {
      headline = trf('اكتب سعر {0} الأول', [basis == NisabBasis.gold ? tr('الدهب') : tr('الفضة')]);
      detail = tr('عشان نعرف النصاب بالجنيه.');
    } else if (r.reachesNisab) {
      headline = trf('الزكاة: {0} جنيه', [formatMoney(r.zakat)]);
      detail = trf('مالك {0} جنيه، والنصاب {1} جنيه.', [formatMoney(r.total), formatMoney(r.nisab)]);
    } else {
      headline = tr('مالك أقل من النصاب');
      detail = trf('مالك {0} جنيه، والنصاب {1} جنيه، فمفيش زكاة دلوقتي.', [formatMoney(r.total), formatMoney(r.nisab)]);
    }
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline,
              style: const TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(detail, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}
