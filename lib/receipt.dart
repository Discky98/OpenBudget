import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'ledger.dart';

class Receipt {
  final String merchant, items;
  final int? total;
  final DateTime? date;
  Receipt(this.merchant, this.total, this.date, this.items);
  static Receipt parse(String text) {
    final lines = text
        .split('\n')
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    final amount = RegExp(
      r'(\d+(?:[., ]\d{3})*(?:[.,]\d{1,2})?)\s*(?:TZS|KES|TSH|USD|/=)?$',
      caseSensitive: false,
    );
    final summary = RegExp(
      r'\b(grand\s*total|total(?:\s+due)?|amount due|jumla)\b',
      caseSensitive: false,
    );
    final skip = RegExp(
      r'\b(tax|vat|sub\s*total|change|cash|balance|discount|card|tin|tel|phone|receipt|date|time|invoice|ref|qty|total items)\b',
      caseSensitive: false,
    );
    final stamp = RegExp(
      r'\b(\d{4}|\d{1,2})[./-](\d{1,2})[./-](\d{4}|\d{2})\b',
    );
    String shop = '';
    int? total;
    DateTime? date;
    final items = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = stamp.firstMatch(line);
      if (match != null) {
        final iso = match[1]!.length == 4;
        final year = int.parse(match[iso ? 1 : 3]!);
        final month = int.parse(match[2]!);
        final d = int.parse(match[iso ? 3 : 1]!);
        final value = DateTime(year < 100 ? 2000 + year : year, month, d);
        if (value.year >= 1900 &&
            value.year <= 2200 &&
            value.month == month &&
            value.day == d) {
          date ??= value;
        }
        continue;
      }
      if (skip.hasMatch(line)) continue;
      if (summary.hasMatch(line)) {
        final raw =
            (amount.firstMatch(line) ??
            (i + 1 < lines.length
                ? amount.firstMatch(lines[i + 1])
                : null))?[1];
        if (raw != null) {
          final normalized = raw
              .replaceAll(RegExp(r'[., ](?=\d{3}(?:[., ]|$))'), '')
              .replaceAll(',', '.');
          total = cents(normalized) ?? total;
        }
        continue;
      }
      if (!RegExp('[a-zA-Z]').hasMatch(line)) continue;
      if (shop.isEmpty) {
        shop = line.substring(0, line.length.clamp(0, 100));
        continue;
      }
      if (total == null &&
          amount.hasMatch(line) &&
          !RegExp(
            r'^(?:TZS|TSH|KES|USD)\s*[\d,. ]+$',
            caseSensitive: false,
          ).hasMatch(line)) {
        items.add(line);
      }
    }
    return Receipt(shop, total, date, items.join('\n'));
  }
}

Future<Receipt?> captureReceipt(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Take receipt photo'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Choose receipt image'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  final image = await ImagePicker().pickImage(
    source: source,
    maxWidth: 2200,
    maxHeight: 3000,
    requestFullMetadata: false,
  );
  if (image == null) return null;
  try {
    final text = await const MethodChannel(
      'openbudget/ocr',
    ).invokeMethod<String>('read', image.path);
    if (text == null || text.trim().isEmpty) throw const FormatException();
    return Receipt.parse(text);
  } finally {
    if (source == ImageSource.camera) {
      try {
        await File(image.path).delete();
      } on FileSystemException {
        /* Temporary camera cache may have expired. */
      }
    }
  }
}
