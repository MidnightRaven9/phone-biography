import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/share/card_sharer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bytes = Uint8List.fromList([137, 80, 78, 71]); // PNG signature.
  const galChannel = MethodChannel('gal');
  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(galChannel, null);
    messenger.setMockMethodCallHandler(shareChannel, null);
  });

  test('sharer writes bytes to the gallery and share sheet', () async {
    final sharer = FakeCardSharer();

    await sharer.saveToGallery(bytes);
    await sharer.share(bytes);

    expect(sharer.saved, isNotNull);
    expect(sharer.shared, isNotNull);
    expect(sharer.saved, same(bytes));
    expect(sharer.shared, same(bytes));
  });

  test('SystemCardSharer delegates the exact bytes to gal', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(galChannel, (call) async {
          calls.add(call);
          if (call.method == 'requestPermission') return true;
          return null;
        });

    await const SystemCardSharer().saveToGallery(bytes);

    expect(
      calls.map((call) => call.method),
      containsAll(<String>['requestPermission', 'putImageBytes']),
    );
    final put = calls.firstWhere((call) => call.method == 'putImageBytes');
    final arguments = put.arguments! as Map<Object?, Object?>;
    expect(arguments['bytes'], bytes);
    expect(arguments['album'], 'Phone Biography');
    expect(arguments['name'], 'phone-biography');
  });

  test('SystemCardSharer stages the PNG in the injected cache directory',
      () async {
    final cacheRoot = await Directory.systemTemp.createTemp('card_sharer_test_');
    addTearDown(() => cacheRoot.delete(recursive: true));

    final shareCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, (call) async {
          shareCalls.add(call);
          return 'shared';
        });

    await SystemCardSharer(cacheDirectory: cacheRoot).share(bytes);

    final staged = File(
      '${cacheRoot.path}${Platform.pathSeparator}phone_biography'
      '${Platform.pathSeparator}story.png',
    );
    expect(await staged.exists(), isTrue);
    expect(await staged.readAsBytes(), bytes);

    expect(shareCalls, hasLength(1));
    expect(shareCalls.single.method, 'share');
    final arguments = shareCalls.single.arguments! as Map<Object?, Object?>;
    expect(arguments['paths'], <Object?>[staged.path]);
    expect(arguments['mimeTypes'], <Object?>['image/png']);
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
