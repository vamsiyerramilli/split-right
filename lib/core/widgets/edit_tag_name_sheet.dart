import 'package:flutter/material.dart';
import '../theme/theme.dart';

class EditTagNameSheet extends StatefulWidget {
  const EditTagNameSheet({super.key, required this.currentName});
  final String currentName;

  @override
  State<EditTagNameSheet> createState() => _EditTagNameSheetState();
}

class _EditTagNameSheetState extends State<EditTagNameSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rename tag', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.generalText)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _ctrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Tag name',
                filled: true,
                fillColor: AppColors.highlights,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary)),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(_ctrl.text.trim().isEmpty ? null : _ctrl.text.trim()),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> showEditTagNameSheet(BuildContext context, String currentName) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.highlights,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => EditTagNameSheet(currentName: currentName),
  );
}
