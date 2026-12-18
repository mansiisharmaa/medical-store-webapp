import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import '../widgets/invoice.dart';

class PurchasesScreen extends StatelessWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final list = store.purchasesNewestFirst;
        final total = list.fold<double>(0, (s, p) => s + p.total);
        return PageFrame(
          title: 'Purchases',
          subtitle:
              '${list.length} supplier bills · ${money(total)} bought in total',
          actions: [
            FilledButton.icon(
              onPressed: () => showPurchaseForm(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Record purchase'),
            ),
          ],
          child: list.isEmpty
              ? const SingleChildScrollView(
                  child: AppCard(
                    child: EmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: 'No purchases yet',
                      message:
                          'Record a supplier bill to add the received stock.',
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 28),
                  itemCount: list.length,
                  separatorBuilder: (context, i) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _PurchaseTile(purchase: list[i]),
                ),
        );
      },
    );
  }
}

class _PurchaseTile extends StatelessWidget {
  const _PurchaseTile({required this.purchase});

  final Purchase purchase;

  @override
  Widget build(BuildContext context) {
    final supplier = store.supplierById(purchase.supplierId);
    final names = purchase.items.map((i) => i.name).join(', ');
    final muted = TextStyle(fontSize: 12.5, color: mutedColor(context));
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: () => showPurchaseDetails(context, purchase),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      supplier?.agency ?? 'Supplier removed',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Pill(purchase.invoiceNo, color: AppColors.info),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                Text(
                  '${fmtDate(purchase.date)} · ${countOf(purchase.items.length, 'medicine', 'medicines')} · ${countOf(purchase.units, 'unit', 'units')}',
                  style: muted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            money(purchase.total),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 20, color: mutedColor(context)),
        ],
      ),
    );
  }
}

Future<void> showPurchaseForm(BuildContext context, {int? supplierId}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _PurchaseForm(supplierId: supplierId),
  );
}

class _PurchaseForm extends StatefulWidget {
  const _PurchaseForm({this.supplierId});

  final int? supplierId;

  @override
  State<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<_PurchaseForm> {
  final TextEditingController _invoice = TextEditingController();
  final List<LineItem> _lines = [];
  int _supplierId = 0;

  @override
  void initState() {
    super.initState();
    final wanted = store.supplierById(widget.supplierId);
    if (wanted != null) {
      _supplierId = wanted.id;
    } else if (store.suppliers.isNotEmpty) {
      _supplierId = store.suppliers.first.id;
    }
  }

  @override
  void dispose() {
    _invoice.dispose();
    super.dispose();
  }

  double get _total => _lines.fold<double>(0, (s, i) => s + i.total);

  Future<void> _addLine() async {
    final picked = await pickMedicine(
      context,
      preferSupplierId: _supplierId,
      excludeIds: _lines.map((l) => l.medicineId).toSet(),
    );
    if (picked == null) return;
    setState(() {
      _lines.add(LineItem(
        medicineId: picked.id,
        name: picked.name,
        quantity: picked.reorderLevel * 2 > 0 ? picked.reorderLevel * 2 : 10,
        price: picked.purchasePrice,
      ));
    });
  }

  void _save() {
    try {
      store.addPurchase(
        supplierId: _supplierId,
        invoiceNo: _invoice.text,
        items: _lines,
      );
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supplierIds = store.suppliers.map((s) => s.id).toList();
    return DialogShell(
      title: 'Record purchase',
      subtitle: 'Received quantities are added to stock',
      maxWidth: 680,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _lines.isEmpty ? null : _save,
          child: const Text('Save purchase'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          if (supplierIds.isEmpty)
            const EmptyState(
              icon: Icons.groups_outlined,
              title: 'Add a supplier first',
              message: 'Purchases are recorded against a supplier.',
            )
          else
            FieldRow(
              children: [
                SelectField<int>(
                  label: 'Supplier',
                  value: _supplierId,
                  items: supplierIds,
                  itemLabel: (id) =>
                      store.supplierById(id)?.agency ?? 'Supplier',
                  onChanged: (v) =>
                      setState(() => _supplierId = v ?? _supplierId),
                ),
                TextField(
                  controller: _invoice,
                  decoration: fieldDecoration(
                    context,
                    label: 'Supplier invoice number',
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          for (final line in _lines) _lineRow(line),
          if (_lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No medicines on this purchase yet.',
                style: TextStyle(color: mutedColor(context)),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: supplierIds.isEmpty ? null : _addLine,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add medicine'),
            ),
          ),
          if (_lines.isNotEmpty) ...[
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
                  money2(_total),
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _lineRow(LineItem line) {
    return Padding(
      key: ValueKey<int>(line.medicineId),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              line.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: TextFormField(
              initialValue: '${line.quantity}',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: fieldDecoration(context, label: 'Qty'),
              onChanged: (v) =>
                  setState(() => line.quantity = int.tryParse(v) ?? 0),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: TextFormField(
              initialValue: line.price.toStringAsFixed(2),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration:
                  fieldDecoration(context, label: 'Cost', prefixText: '₹ '),
              onChanged: (v) =>
                  setState(() => line.price = double.tryParse(v) ?? 0),
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: () => setState(() => _lines.remove(line)),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

/// Opens a searchable list of medicines and returns the one chosen.
Future<Medicine?> pickMedicine(
  BuildContext context, {
  int? preferSupplierId,
  Set<int> excludeIds = const {},
}) {
  return showDialog<Medicine>(
    context: context,
    builder: (dialogContext) => _MedicinePicker(
      preferSupplierId: preferSupplierId,
      excludeIds: excludeIds,
    ),
  );
}

class _MedicinePicker extends StatefulWidget {
  const _MedicinePicker({this.preferSupplierId, required this.excludeIds});

  final int? preferSupplierId;
  final Set<int> excludeIds;

  @override
  State<_MedicinePicker> createState() => _MedicinePickerState();
}

class _MedicinePickerState extends State<_MedicinePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final list = store.medicines.where((m) {
      if (widget.excludeIds.contains(m.id)) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q);
    }).toList();
    // Medicines of the chosen supplier first, then by name.
    list.sort((a, b) {
      final pa = a.supplierId == widget.preferSupplierId ? 0 : 1;
      final pb = b.supplierId == widget.preferSupplierId ? 0 : 1;
      if (pa != pb) return pa.compareTo(pb);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    final shown = list.take(60).toList();
    return DialogShell(
      title: 'Choose a medicine',
      subtitle: 'Medicines from the chosen supplier are listed first',
      maxWidth: 520,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _query = v),
            decoration: fieldDecoration(
              context,
              hint: 'Search by name or category',
              icon: Icons.search,
            ),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            const EmptyState(icon: Icons.search_off, title: 'Nothing matches'),
          for (final m in shown)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).pop(m),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${m.category} · ${m.quantity} in stock',
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedColor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (m.isOut)
                      const Pill('Out of stock', color: AppColors.danger)
                    else if (m.isLow)
                      const Pill('Low', color: AppColors.warn),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
