import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:localsend_app/util/native/ios_channel.dart';
import 'package:path/path.dart' as path;
import 'package:super_clipboard/super_clipboard.dart' show SimpleFileFormat;
import 'package:super_drag_and_drop/super_drag_and_drop.dart';

/// Exposes completed local files to other apps without moving the saved original.
class ReceivedFileDrag extends StatelessWidget {
  static final _sessions = <DragSession>{};

  /// desktop_drop also sees drags originating in this app.
  static bool get isDragging => _sessions.isNotEmpty;

  final String? filePath;
  final VoidCallback? onDragStarted;
  final Widget child;

  const ReceivedFileDrag({super.key, required this.filePath, this.onDragStarted, required this.child});

  static bool get _isSupportedPlatform {
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS || TargetPlatform.linux || TargetPlatform.windows => true,
      _ => false,
    };
  }

  /// Builds the native payload separately from gesture handling.
  @visibleForTesting
  static Future<DragItem?> createItem(String filePath) async {
    try {
      if (!path.isAbsolute(filePath)) return null;
      final file = File(filePath);
      // History can outlive a file. Never offer an incomplete or missing file.
      if (!await file.exists()) {
        return null;
      }
      final item = DragItem(suggestedName: path.basename(filePath));
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // A sandbox-local URL alone cannot be read by another iOS app.
        // Supply a typed file representation, streaming bytes only on drop.
        final size = await file.length();
        final typeIdentifier = await fileTypeIdentifierIOS(path.extension(filePath).replaceFirst('.', ''));
        item.addVirtualFile(
          format: SimpleFileFormat(uniformTypeIdentifiers: [typeIdentifier]),
          provider: (sinkProvider, progress) {
            final sink = sinkProvider(fileSize: size);
            late StreamSubscription<List<int>> subscription;
            void cancel() {
              unawaited(subscription.cancel());
              progress.onCancel.removeListener(cancel);
              sink.close();
            }

            subscription = file.openRead().listen(
              sink.add,
              onError: (Object error, StackTrace stack) {
                sink.addError(error, stack);
              },
              onDone: () {
                progress.onCancel.removeListener(cancel);
                sink.close();
              },
            );
            progress.onCancel.addListener(cancel);
          },
        );
      } else {
        item.add(Formats.fileUri(file.uri));
      }
      return item;
    } on FileSystemException {
      // A file can be removed between the existence check and reading its size.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filePath = this.filePath;
    if (filePath == null || !path.isAbsolute(filePath) || !_isSupportedPlatform) {
      return child;
    }

    return DragItemWidget(
      allowedOperations: () => [DropOperation.copy],
      dragItemProvider: (request) async {
        final item = await createItem(filePath);
        if (item == null || !context.mounted) return null;

        final session = request.session;
        _sessions.add(session);
        void finish() {
          // Let pending desktop_drop callbacks reject a drop back into our window.
          Timer.run(() => _sessions.remove(session));
          session.dragCompleted.removeListener(finish);
        }

        session.dragCompleted.addListener(finish);
        item.onDisposed.addListener(() => _sessions.remove(session));
        onDragStarted?.call();
        return item;
      },
      child: DraggableWidget(child: child),
    );
  }
}
