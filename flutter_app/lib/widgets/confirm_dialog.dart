import 'package:flutter/material.dart';
import '../theme/netzone_theme.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool isDanger = false,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: NetzoneColors.navyPrimary,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          fontSize: 13.5,
          color: NetzoneColors.textMain,
          height: 1.45,
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: isDanger
              ? ElevatedButton.styleFrom(
                  backgroundColor: NetzoneColors.statusError,
                  foregroundColor: Colors.white,
                )
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return res == true;
}

Future<String?> showVoidReasonDialog(
  BuildContext context, {
  required String invoiceNumber,
}) async {
  final ctrl = TextEditingController();
  String? errorText;

  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Void Invoice $invoiceNumber',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: NetzoneColors.navyPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Voiding keeps the invoice record for audit history while excluding it from active sales, pending balances, and reports.',
              style: TextStyle(
                fontSize: 12.5,
                color: NetzoneColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              maxLength: 200,
              maxLines: 2,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Void Reason *',
                hintText: 'e.g., Duplicate entry, Customer canceled order',
                errorText: errorText,
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: NetzoneColors.statusError,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final reason = ctrl.text.trim();
              if (reason.length < 3) {
                setState(() => errorText = 'Enter at least 3 characters.');
                return;
              }
              Navigator.of(ctx).pop(reason);
            },
            child: const Text('Void Invoice'),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return res;
}
