import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../app_state.dart';
import '../data/models.dart';
import 'common.dart';

Future<void> showSaleInvoice(BuildContext context, Sale sale) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _SaleInvoiceDialog(sale: sale),
  );
}

Future<void> showPurchaseDetails(BuildContext context, Purchase purchase) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _PurchaseDialog(purchase: purchase),
  );
}

class _SaleInvoiceDialog extends StatelessWidget {
  const _SaleInvoiceDialog({required this.sale});

  final Sale sale;

  Future<void> _print(BuildContext context) async {
    try {
      await Printing.layoutPdf(
        name: sale.invoiceNo,
        onLayout: (PdfPageFormat format) =>
            buildSaleInvoicePdf(sale, store.storeName, format),
      );
    } catch (_) {
      if (context.mounted) {
        showSnack(context, 'The print dialog could not be opened.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DialogShell(
      title: 'Invoice ${sale.invoiceNo}',
      subtitle: store.storeName,
      maxWidth: 560,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: () => _print(context),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Print'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MetaRow(label: 'Date', value: fmtDateTime(sale.date)),
          _MetaRow(label: 'Customer', value: sale.customer),
          _MetaRow(label: 'Paid by', value: sale.payment),
          const SizedBox(height: 14),
          _ItemsTable(items: sale.items),
          const SizedBox(height: 14),
          _TotalRow(label: 'Subtotal', value: money2(sale.subtotal)),
          if (sale.discount > 0)
            _TotalRow(
              label: 'Discount (${sale.discountPercent.toStringAsFixed(0)}%)',
              value: '− ${money2(sale.discount)}',
            ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                money2(sale.total),
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PurchaseDialog extends StatelessWidget {
  const _PurchaseDialog({required this.purchase});

  final Purchase purchase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supplier = store.supplierById(purchase.supplierId);
    return DialogShell(
      title: 'Purchase ${purchase.invoiceNo}',
      subtitle: supplier?.agency ?? 'Supplier removed',
      maxWidth: 560,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MetaRow(label: 'Received', value: fmtDateTime(purchase.date)),
          if (supplier != null)
            _MetaRow(label: 'Contact', value: supplier.name),
          _MetaRow(label: 'Units', value: '${purchase.units}'),
          const SizedBox(height: 14),
          _ItemsTable(items: purchase.items, priceLabel: 'Cost'),
          const Divider(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                money2(purchase.total),
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: TextStyle(color: mutedColor(context))),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: mutedColor(context))),
          ),
          Text(value),
        ],
      ),
    );
  }
}

class _ItemsTable extends StatelessWidget {
  const _ItemsTable({required this.items, this.priceLabel = 'Price'});

  final List<LineItem> items;
  final String priceLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final head = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );
    Widget row(String a, String b, String c, String d, TextStyle? style) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Expanded(flex: 5, child: Text(a, style: style)),
            SizedBox(
              width: 44,
              child: Text(b, style: style, textAlign: TextAlign.right),
            ),
            SizedBox(
              width: 76,
              child: Text(c, style: style, textAlign: TextAlign.right),
            ),
            SizedBox(
              width: 86,
              child: Text(d, style: style, textAlign: TextAlign.right),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: row('Medicine', 'Qty', priceLabel, 'Amount', head),
          ),
          for (final i in items) ...[
            const Divider(),
            row(i.name, '${i.quantity}', money2(i.price), money2(i.total),
                null),
          ],
        ],
      ),
    );
  }
}

/// Builds the printable invoice. The built-in PDF font has no rupee sign, so
/// amounts are written with "Rs".
Future<Uint8List> buildSaleInvoicePdf(
  Sale sale,
  String storeName,
  PdfPageFormat format,
) async {
  String rs(double v) => 'Rs ${v.toStringAsFixed(2)}';
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(36),
      build: (pw.Context context) {
        return [
          pw.Text(
            storeName,
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text('Invoice ${sale.invoiceNo}'),
          pw.SizedBox(height: 16),
          pw.Text('Date: ${fmtDateTime(sale.date)}'),
          pw.Text('Customer: ${sale.customer}'),
          pw.Text('Paid by: ${sale.payment}'),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: ['Medicine', 'Qty', 'Price', 'Amount'],
            data: [
              for (final i in sale.items)
                [i.name, '${i.quantity}', rs(i.price), rs(i.total)],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey300),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
          ),
          pw.SizedBox(height: 16),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Subtotal: ${rs(sale.subtotal)}'),
                if (sale.discount > 0)
                  pw.Text(
                    'Discount (${sale.discountPercent.toStringAsFixed(0)}%): - ${rs(sale.discount)}',
                  ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Total: ${rs(sale.total)}',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 28),
          pw.Text(
            'Thank you. This is a demo invoice.',
            style: const pw.TextStyle(color: PdfColors.grey700),
          ),
        ];
      },
    ),
  );
  return doc.save();
}
