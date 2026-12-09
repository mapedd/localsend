import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/ui/snackbar.dart';

class CopyPathButton extends StatelessWidget {
  final String? filePath;

  const CopyPathButton({super.key, required this.filePath});

  @override
  Widget build(BuildContext context) {
    final filePath = this.filePath;
    if (filePath == null) return const SizedBox.shrink();

    return IconButton(
      tooltip: t.receiveHistoryPage.entryActions.copyPath,
      icon: const Icon(Icons.copy),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: filePath));
        if (context.mounted) {
          context.showSnackBar(t.general.copiedToClipboard);
        }
      },
    );
  }
}
