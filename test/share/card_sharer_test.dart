import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/share/card_sharer.dart';

void main() {
  final bytes = Uint8List.fromList([137, 80, 78, 71]); // PNG signature.

  test('sharer writes bytes to the gallery and share sheet', () async {
    final sharer = FakeCardSharer();

    await sharer.saveToGallery(bytes);
    await sharer.share(bytes);

    expect(sharer.saved, isNotNull);
    expect(sharer.shared, isNotNull);
    expect(sharer.saved, same(bytes));
    expect(sharer.shared, same(bytes));
  });
}

/// Ledgered ruling T10: this fake lives in this test file, not a helper file.
class FakeCardSharer implements CardSharer {
  Uint8List? saved;
  Uint8List? shared;

  @override
  Future<void> saveToGallery(Uint8List bytes) async {
    saved = bytes;
  }

  @override
  Future<void> share(Uint8List bytes) async {
    shared = bytes;
  }
}
