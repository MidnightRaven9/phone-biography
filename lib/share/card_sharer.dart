import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

/// Save/share boundary used by the story page. Keeping it abstract lets UI
/// tests inject a fake without touching platform channels.
abstract class CardSharer {
  Future<void> saveToGallery(Uint8List bytes);
  Future<void> share(Uint8List bytes);
}

/// Android implementation: `gal` writes the PNG to the gallery and
/// `share_plus` opens the system share sheet with a temporary PNG file.
class SystemCardSharer implements CardSharer {
  const SystemCardSharer({this.album = 'Phone Biography'});

  final String album;

  @override
  Future<void> saveToGallery(Uint8List bytes) async {
    await Gal.putImageBytes(bytes, album: album, name: 'phone-biography');
  }

  @override
  Future<void> share(Uint8List bytes) async {
    final file = await _writeTempPng(bytes);
    final xFile = XFile(file.path, mimeType: 'image/png');
    await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        text: 'A story my phone wrote about today.',
        title: 'Phone Biography',
      ),
    );
  }

  /// `share_plus` needs a file path on Android, so the rendered PNG is staged
  /// in its own system-temp directory. The OS reclaims it after the session.
  Future<File> _writeTempPng(Uint8List bytes) async {
    final directory = await Directory.systemTemp.createTemp('phone_biography_');
    final file = File('${directory.path}${Platform.pathSeparator}story.png');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
