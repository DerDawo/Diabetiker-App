import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Schreibt eine Datei in den temporären Ordner und öffnet den System-Teilen-
/// Dialog. Die Daten verlassen das Gerät nur, wenn der Nutzer das will.
Future<void> shareFile(String name, Uint8List bytes, String mimeType) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, name));
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
  );
}
