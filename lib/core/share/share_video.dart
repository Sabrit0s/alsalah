import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../i18n/tr.dart';

/// فيديو الآية بصوت الشيخ (أندرويد بس): صورة الكارت ثابتة والصوت من ملفات
/// الآيات المتحمّلة. بيتعمل على الموبايل من غير إنترنت.
class AyahVideo {
  AyahVideo._();

  static const _ch = MethodChannel('alsalah/video');

  static bool get supported => defaultTargetPlatform == TargetPlatform.android;

  static Future<String> make({
    required String imagePath,
    required List<String> audioPaths,
    required String outPath,
  }) async {
    final r = await _ch.invokeMethod<String>('makeAyahVideo', {
      'image': imagePath,
      'audios': audioPaths,
      'out': outPath,
    });
    return r ?? outPath;
  }
}

Future<void> showShareVideoDialog(
  BuildContext context, {
  required Widget card,
  required String fileName,
  required List<String> audioPaths,
  String? text,
}) {
  final key = GlobalKey();
  var busy = false;
  String? error;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        contentPadding: const EdgeInsets.all(12),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(key: key, child: card),
              if (busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text(tr('بنعمل الفيديو على موبايلك...')),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(ctx),
            child: Text(tr('إلغاء')),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.movie_outlined),
            label: Text(tr('اعمل الفيديو وشاركه')),
            onPressed: busy
                ? null
                : () async {
                    final boundary =
                        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                    if (boundary == null) return;
                    setState(() {
                      busy = true;
                      error = null;
                    });
                    try {
                      final image = await boundary.toImage(pixelRatio: 3);
                      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
                      if (bytes == null) throw Exception('image');
                      final dir = await getTemporaryDirectory();
                      final png = File('${dir.path}/$fileName.png');
                      await png.writeAsBytes(bytes.buffer.asUint8List());
                      final out = await AyahVideo.make(
                        imagePath: png.path,
                        audioPaths: audioPaths,
                        outPath: '${dir.path}/$fileName.mp4',
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      await SharePlus.instance.share(ShareParams(
                        files: [XFile(out, mimeType: 'video/mp4')],
                        text: text,
                      ));
                    } catch (_) {
                      setState(() {
                        busy = false;
                        error = tr('معرفناش نعمل الفيديو. جرّب تاني، أو شارك الآية كصورة.');
                      });
                    }
                  },
          ),
        ],
      ),
    ),
  );
}
