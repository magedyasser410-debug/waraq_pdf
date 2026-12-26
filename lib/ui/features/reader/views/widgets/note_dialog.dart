import 'package:material_ui/material_ui.dart';

/// Dialog for creating, editing, or deleting a pinned sticky note annotation.
Future<StickyNoteDialogResult?> showStickyNoteDialog(
  BuildContext context, {
  String initialText = '',
  bool isEditing = false,
}) {
  final controller = TextEditingController(text: initialText);
  return showDialog<StickyNoteDialogResult>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(isEditing ? 'تعديل الملاحظة' : 'إضافة ملاحظة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 5,
          minLines: 3,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            hintText: 'اكتب ملاحظتك هنا...',
          ),
        ),
        actions: [
          if (isEditing)
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(
                  const StickyNoteDialogResult(deleted: true),
                );
              },
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              child: const Text('حذف'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) {
                Navigator.of(dialogContext).pop();
                return;
              }
              Navigator.of(dialogContext).pop(
                StickyNoteDialogResult(text: text),
              );
            },
            child: const Text('حفظ'),
          ),
        ],
      );
    },
  ).whenComplete(controller.dispose);
}

class StickyNoteDialogResult {
  const StickyNoteDialogResult({this.text, this.deleted = false});

  final String? text;
  final bool deleted;
}
