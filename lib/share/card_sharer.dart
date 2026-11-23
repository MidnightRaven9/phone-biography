import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart' show getTemporaryDirectory;
import 'package:share_plus/share_plus.dart';

/// Save/share boundary used by the story page. Keeping it abstract lets UI
/// tests inject a fake without touching platform channels.
abstract class CardSharer {
  Future<void> saveToGallery(Uint8List bytes);
  Future<void> share(Uint8List bytes);
}

/// Android implementation: `gal` writes the PNG to the gallery and
/// `share_plus` opens the system share sheet with a PNG staged in the app's
/// own cache directory (the only root its Android FileProvider exposes).
class SystemCardSharer implements CardSharer {
  const SystemCardSharer({this.album = 'Phone Biography', this.cacheDirectory});

  final String album;

  /// Test seam. Defaults to `getTemporaryDirectory()` (Android `cacheDir`).
  final Directory? cacheDirectory;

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

  /// `share_plus` 13.x Android exposes only `<cacheDir>/share_plus/` through
  /// its FileProvider, and copies the supplied file there before sharing
  /// (rejecting files already inside that folder). Stage in a sibling
  /// `phone_biography` folder under `cacheDir` instead; using a stable name
  /// also avoids accumulating stale PNGs on every share.
  Future<File> _writeTempPng(Uint8List bytes) async {
    final base = cacheDirectory ?? await getTemporaryDirectory();
    final directory = Directory(
      '${base.path}${Platform.pathSeparator}phone_biography',
    );
    await directory.create(recursive: true);
    final file = File('${directory.path}${Platform.pathSeparator}story.png');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
