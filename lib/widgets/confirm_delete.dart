import 'package:material_ui/material_ui.dart';

/// True only if the user chose Delete.
Future<bool> confirmDelete(
  BuildContext context, {
  required String heading,
  required String name,
}) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(heading),
      content: Text(name),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return sure ?? false;
}
