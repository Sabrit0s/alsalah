import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../i18n/tr.dart';

/// بيعرض معاينة لكارت، ولما المستخدم يضغط "شارك" بيحوّله صورة ويفتح المشاركة.
/// الصورة بتتعمل على الموبايل نفسه ومفيش حاجة بتطلع غير اللي المستخدم يختاره.
Future<void> showShareImageDialog(
  BuildContext context, {
  required Widget card,
  required String fileName,
  String? text,
}) {
  final key = GlobalKey();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      contentPadding: const EdgeInsets.all(12),
      content: SingleChildScrollView(
        child: RepaintBoundary(key: key, child: card),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
        FilledButton.icon(
          icon: const Icon(Icons.share),
          label: Text(tr('شارك')),
          onPressed: () async {
            final boundary =
                key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
            if (boundary == null) return;
            final image = await boundary.toImage(pixelRatio: 3);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            if (bytes == null) return;
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/$fileName.png');
            await file.writeAsBytes(bytes.buffer.asUint8List());
            if (ctx.mounted) Navigator.pop(ctx);
            await SharePlus.instance.share(ShareParams(
              files: [XFile(file.path, mimeType: 'image/png')],
              text: text,
            ));
          },
        ),
      ],
    ),
  );
}
