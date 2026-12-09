import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/widget/received_file_drag.dart';
import 'package:super_native_extensions/raw_clipboard.dart' as raw;

class _Cancellation extends ChangeNotifier {
  bool get hasSubscribers => hasListeners;
  void cancel() => notifyListeners();
}

class _Progress extends raw.WriteProgress {
  @override
  final _Cancellation onCancel = _Cancellation();

  @override
  void updateProgress(double fraction) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late File file;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    directory = await Directory.systemTemp.createTemp('localsend-drag-test-');
    file = await File('${directory.path}/zażółć #1.txt').writeAsString('Received file contents');
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await directory.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ios-delegate-channel'), null);
  });

  test('macOS exports an encoded file URL and preserves the original filename', () async {
    final item = (await ReceivedFileDrag.createItem(file.path))!;
    expect(item.suggestedName, 'zażółć #1.txt');
    final data = await item.data.single;
    final representation = data.representations.single as raw.DataRepresentationSimple;
    expect(representation.format, 'public.file-url');
    expect(Uri.parse(representation.data as String).toFilePath(), file.path);
    expect(await file.readAsString(), 'Received file contents');
  });

  test('missing files and non-file paths cannot start a drag', () async {
    expect(await ReceivedFileDrag.createItem('${directory.path}/deleted.txt'), isNull);
    expect(await ReceivedFileDrag.createItem('relative.txt'), isNull);
    expect(await ReceivedFileDrag.createItem('content://documents/123'), isNull);
    expect(await ReceivedFileDrag.createItem(directory.path), isNull);
  });

  Future<raw.DataRepresentationVirtualFile> iosRepresentation() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('ios-delegate-channel'), (
      call,
    ) async {
      expect(call.method, 'fileTypeIdentifier');
      expect(call.arguments, 'txt');
      return 'public.plain-text';
    });
    final item = (await ReceivedFileDrag.createItem(file.path))!;
    return (await item.data.single).representations.single as raw.DataRepresentationVirtualFile;
  }

  test('iOS offers typed file contents, not a sandbox-local URL', () async {
    final bytes = List.generate(200000, (index) => index % 256);
    await file.writeAsBytes(bytes);
    final representation = await iosRepresentation();
    expect(representation.format, 'public.plain-text');
    final controller = StreamController<List<int>>();
    final result = controller.stream.fold<List<int>>([], (bytes, chunk) => bytes..addAll(chunk));
    final progress = _Progress();
    representation.virtualFileProvider(({required fileSize}) {
      expect(fileSize, bytes.length);
      return controller.sink;
    }, progress);
    expect(await result, bytes);
    expect(await file.readAsBytes(), bytes);
    expect(progress.onCancel.hasSubscribers, isFalse);
    progress.onCancel.dispose();
  });

  test('iOS reports a file removed after the drag started', () async {
    final representation = await iosRepresentation();
    await file.delete();
    final controller = StreamController<List<int>>();
    final result = controller.stream.drain<void>();
    final expectation = expectLater(result, throwsA(isA<FileSystemException>()));
    final progress = _Progress();
    representation.virtualFileProvider(({required fileSize}) => controller.sink, progress);
    await expectation;
    // Let the source stream finish and remove its cancellation listener.
    await Future<void>.delayed(Duration.zero);
    progress.onCancel.dispose();
  });

  test('cancelling an iOS export closes its stream and leaves the original intact', () async {
    final representation = await iosRepresentation();
    final controller = StreamController<List<int>>();
    final result = controller.stream.toList();
    final progress = _Progress();
    representation.virtualFileProvider(({required fileSize}) => controller.sink, progress);
    progress.onCancel.cancel();
    await result;
    expect(progress.onCancel.hasSubscribers, isFalse);
    expect(await file.readAsString(), 'Received file contents');
    progress.onCancel.dispose();
  });
}
