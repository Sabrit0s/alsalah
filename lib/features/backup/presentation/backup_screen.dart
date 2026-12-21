import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/layout/responsive.dart';
import '../data/backup_service.dart';

/// حفظ واسترجاع بيانات المستخدم في ملف (لو غيّر الموبايل أو مسح التطبيق).
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      await BackupService.export();
    } catch (_) {
      _toast(tr('معرفناش نعمل الملف. جرّب تاني.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('استرجاع نسخة احتياطية')),
        content: Text(tr('البيانات اللي في الملف هتحل مكان بياناتك الحالية (العلامات والختمة وسجل الصلوات والإعدادات).')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('اختار الملف'))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final n = await BackupService.import();
      if (!mounted || n == null) return;
      _toast(n < 0
          ? tr('الملف ده مش نسخة احتياطية من الصلاح.')
          : tr('رجعت بياناتك من النسخة الاحتياطية ✅'));
    } catch (_) {
      _toast(tr('معرفناش نقرا الملف. جرّب تاني.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('النسخة الاحتياطية'))),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: [
          Text(
            tr('احفظ بياناتك في ملف علشان لو غيّرت الموبايل أو مسحت التطبيق ترجّعها: العلامات، وآخر مكان قريت فيه، والختمة، وسجل الصلوات، وقوايم التشغيل، والإعدادات.'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            tr('الملف بيتعمل على موبايلك، وانت اللي بتختار تحفظه فين (Drive أو الملفات أو واتساب). فيه اسمك وموقعك، فاحفظه في مكان خاص بيك. التلاوات المتحمّلة مش جوه الملف.'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.upload_file),
            label: Text(tr('احفظ نسخة احتياطية')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _import,
            icon: const Icon(Icons.restore),
            label: Text(tr('استرجع من ملف')),
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}
