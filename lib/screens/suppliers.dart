import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import '../widgets/invoice.dart';
import 'purchases.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final list = store.suppliers.toList()
          ..sort((a, b) =>
              a.agency.toLowerCase().compareTo(b.agency.toLowerCase()));
        return PageFrame(
          title: 'Suppliers',
          subtitle: '${list.length} agencies supply this store',
          actions: [
            FilledButton.icon(
              onPressed: () => showSupplierForm(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add supplier'),
            ),
          ],
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              if (list.isEmpty)
                const AppCard(
                  child: EmptyState(
                    icon: Icons.groups_outlined,
                    title: 'No suppliers yet',
                    message: 'Add the agencies you buy medicines from.',
                  ),
                ),
              ResponsiveGrid(
                minItemWidth: 320,
                children: [for (final s in list) _SupplierCard(supplier: s)],
              ),
            ],
          ),
        );
      },
    );
  }
}

String _initials(String text) {
  final parts =
      text.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.supplier});

  final Supplier supplier;

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete ${supplier.agency}?',
      message: 'Past purchases from this supplier stay on record.',
      confirmLabel: 'Delete',
    );
    if (!ok || !context.mounted) return;
    try {
      store.deleteSupplier(supplier.id);
    } on StoreException catch (e) {
      showSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, color: mutedColor(context));
    final medicines = store.medicinesOfSupplier(supplier.id);
    final purchases = store.purchasesOfSupplier(supplier.id);
    final bought = purchases.fold<double>(0, (s, p) => s + p.total);
    Widget line(IconData icon, String text) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(icon, size: 15, color: mutedColor(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
      onTap: () => showSupplierDetails(context, supplier),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _initials(supplier.agency),
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      supplier.agency,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text('${supplier.name} · ${supplier.city}', style: muted),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (value) {
                  if (value == 'edit') {
                    showSupplierForm(context, existing: supplier);
                  } else if (value == 'buy') {
                    showPurchaseForm(context, supplierId: supplier.id);
                  } else if (value == 'delete') {
                    _delete(context);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
                  PopupMenuItem<String>(
                    value: 'buy',
                    child: Text('Record purchase'),
                  ),
                  PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line(Icons.phone_outlined, supplier.phone),
                line(Icons.mail_outline, supplier.email),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill(
                      countOf(medicines.length, 'medicine', 'medicines'),
                      color: AppColors.teal,
                    ),
                    Pill(
                      countOf(purchases.length, 'purchase', 'purchases'),
                      color: AppColors.info,
                    ),
                    if (bought > 0) Pill(money(bought), color: AppColors.ok),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showSupplierDetails(BuildContext context, Supplier supplier) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _SupplierDetails(supplier: supplier),
  );
}

class _SupplierDetails extends StatelessWidget {
  const _SupplierDetails({required this.supplier});

  final Supplier supplier;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12.5, color: mutedColor(context));
    final medicines = store.medicinesOfSupplier(supplier.id)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final purchases = store.purchasesOfSupplier(supplier.id)
      ..sort((a, b) => b.date.compareTo(a.date));
    return DialogShell(
      title: supplier.agency,
      subtitle: '${supplier.name} · ${supplier.city}',
      maxWidth: 600,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: () {
            final navigator = Navigator.of(context);
            navigator.pop();
            showPurchaseForm(navigator.context, supplierId: supplier.id);
          },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Record purchase'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${supplier.phone} · ${supplier.email}', style: muted),
          const SizedBox(height: 18),
          SectionTitle('Purchases', note: '${purchases.length} on record'),
          if (purchases.isEmpty)
            Text('No purchases from this supplier yet.', style: muted),
          for (final p in purchases)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showPurchaseDetails(context, p),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${p.invoiceNo} · ${fmtDate(p.date)} · ${countOf(p.units, 'unit', 'units')}',
                      ),
                    ),
                    Text(
                      money(p.total),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          SectionTitle(
            'Medicines supplied',
            note: '${medicines.length} in the inventory',
          ),
          if (medicines.isEmpty)
            Text('No medicines list this supplier.', style: muted),
          for (final m in medicines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (m.isOut)
                    const Pill('Out of stock', color: AppColors.danger)
                  else if (m.isLow)
                    Pill('${m.quantity} left', color: AppColors.warn)
                  else
                    Text('${m.quantity} in stock', style: muted),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showSupplierForm(BuildContext context, {Supplier? existing}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _SupplierForm(existing: existing),
  );
}

class _SupplierForm extends StatefulWidget {
  const _SupplierForm({this.existing});

  final Supplier? existing;

  @override
  State<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<_SupplierForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _agency;
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _phone;
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _agency = TextEditingController(text: s?.agency ?? '');
    _name = TextEditingController(text: s?.name ?? '');
    _city = TextEditingController(text: s?.city ?? '');
    _phone = TextEditingController(text: s?.phone ?? '');
    _email = TextEditingController(text: s?.email ?? '');
  }

  @override
  void dispose() {
    _agency.dispose();
    _name.dispose();
    _city.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  String? _emailCheck(String? v) {
    final text = (v ?? '').trim();
    if (text.isEmpty) return null;
    return text.contains('@') ? null : 'Enter a valid email address';
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    try {
      store.saveSupplier(Supplier(
        id: widget.existing?.id ?? 0,
        name: _name.text.trim(),
        agency: _agency.text.trim(),
        city: _city.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
      ));
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    Widget text(
      TextEditingController c,
      String label, {
      String? Function(String?)? validator,
    }) {
      return TextFormField(
        controller: c,
        validator: validator,
        decoration: fieldDecoration(context, label: label),
      );
    }

    return DialogShell(
      title: editing ? 'Edit supplier' : 'Add supplier',
      maxWidth: 560,
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(editing ? 'Save changes' : 'Add supplier'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            text(_agency, 'Agency name', validator: _required),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                text(_name, 'Contact person', validator: _required),
                text(_city, 'City'),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                text(_phone, 'Phone', validator: _required),
                text(_email, 'Email', validator: _emailCheck),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
