import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';

enum StockFilter { all, low, out, expiring, expired, rx }

enum SortBy { name, stock, expiry, price }

const String _allCategories = 'All categories';

const Map<SortBy, String> _sortLabels = {
  SortBy.name: 'Name, A to Z',
  SortBy.stock: 'Stock, lowest first',
  SortBy.expiry: 'Expiry, soonest first',
  SortBy.price: 'MRP, highest first',
};

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  String _category = _allCategories;
  StockFilter _filter = StockFilter.all;
  SortBy _sort = SortBy.name;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Medicine m, StockFilter filter, DateTime today) {
    switch (filter) {
      case StockFilter.all:
        return true;
      case StockFilter.low:
        return m.isLow;
      case StockFilter.out:
        return m.isOut;
      case StockFilter.expiring:
        final days = m.daysToExpiry(today);
        return days >= 0 && days <= 60;
      case StockFilter.expired:
        return m.daysToExpiry(today) < 0;
      case StockFilter.rx:
        return m.prescription;
    }
  }

  List<Medicine> _visible(String category, DateTime today) {
    final q = _query.trim().toLowerCase();
    final list = store.medicines.where((m) {
      if (category != _allCategories && m.category != category) return false;
      if (!_matches(m, _filter, today)) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.manufacturer.toLowerCase().contains(q) ||
          m.batch.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q);
    }).toList();
    switch (_sort) {
      case SortBy.name:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case SortBy.stock:
        list.sort((a, b) => a.quantity.compareTo(b.quantity));
      case SortBy.expiry:
        list.sort((a, b) => a.expiry.compareTo(b.expiry));
      case SortBy.price:
        list.sort((a, b) => b.mrp.compareTo(a.mrp));
    }
    return list;
  }

  Future<void> _delete(Medicine m) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete ${m.name}?',
      message:
          'This removes the medicine and its ${countOf(m.quantity, 'unit', 'units')} from the inventory. Past bills keep their lines.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      store.deleteMedicine(m.id);
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    showSnack(context, '${m.name} deleted.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final today = store.today;
        final categories = [_allCategories, ...store.categories];
        final category =
            categories.contains(_category) ? _category : _allCategories;
        final visible = _visible(category, today);

        int count(StockFilter f) =>
            store.medicines.where((m) => _matches(m, f, today)).length;

        final filters = <StockFilter, String>{
          StockFilter.all: 'All',
          StockFilter.low: 'Low stock',
          StockFilter.out: 'Out of stock',
          StockFilter.expiring: 'Expiring soon',
          StockFilter.expired: 'Expired',
          StockFilter.rx: 'Prescription',
        };

        return PageFrame(
          title: 'Inventory',
          subtitle:
              '${countOf(store.medicines.length, 'medicine', 'medicines')} in ${countOf(store.categories.length, 'category', 'categories')}',
          actions: [
            FilledButton.icon(
              onPressed: () => showMedicineForm(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add medicine'),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final searchField = TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: fieldDecoration(
                      context,
                      hint: 'Search by name, maker, batch or category',
                      icon: Icons.search,
                    ),
                  );
                  final categoryField = SelectField<String>(
                    value: category,
                    items: categories,
                    icon: Icons.category_outlined,
                    onChanged: (v) =>
                        setState(() => _category = v ?? _allCategories),
                  );
                  final sortField = SelectField<SortBy>(
                    value: _sort,
                    items: SortBy.values,
                    icon: Icons.sort,
                    itemLabel: (s) => _sortLabels[s]!,
                    onChanged: (v) => setState(() => _sort = v ?? SortBy.name),
                  );
                  if (constraints.maxWidth < 760) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        searchField,
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: categoryField),
                            const SizedBox(width: 10),
                            Expanded(child: sortField),
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 5, child: searchField),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: categoryField),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: sortField),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in filters.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterPill(
                          label: '${entry.value}  ${count(entry.key)}',
                          selected: _filter == entry.key,
                          onTap: () => setState(() => _filter = entry.key),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Showing ${visible.length} of ${store.medicines.length}',
                style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: visible.isEmpty
                    ? const SingleChildScrollView(
                        child: AppCard(
                          child: EmptyState(
                            icon: Icons.search_off,
                            title: 'No medicines match',
                            message:
                                'Try another search, category or stock filter.',
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth >= 860) {
                            return _table(visible, today);
                          }
                          return ListView.separated(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: visible.length,
                            separatorBuilder: (context, i) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, i) =>
                                _card(visible[i], today),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stockPill(Medicine m) {
    if (m.isOut) return const Pill('Out of stock', color: AppColors.danger);
    if (m.isLow) return const Pill('Low', color: AppColors.warn);
    return const Pill('In stock', color: AppColors.ok);
  }

  Widget? _expiryPill(Medicine m, DateTime today) {
    final days = m.daysToExpiry(today);
    if (days < 0) return const Pill('Expired', color: AppColors.danger);
    if (days <= 60) return Pill('$days d left', color: AppColors.warn);
    return null;
  }

  Widget _table(List<Medicine> list, DateTime today) {
    final scheme = Theme.of(context).colorScheme;
    final head = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
      color: scheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Container(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                children: [
                  Expanded(flex: 6, child: Text('MEDICINE', style: head)),
                  Expanded(flex: 4, child: Text('CATEGORY', style: head)),
                  Expanded(flex: 3, child: Text('BATCH · RACK', style: head)),
                  Expanded(flex: 3, child: Text('EXPIRY', style: head)),
                  Expanded(flex: 3, child: Text('STOCK', style: head)),
                  Expanded(
                    flex: 2,
                    child: Text('MRP', style: head, textAlign: TextAlign.right),
                  ),
                  const SizedBox(width: 96),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (context, i) => const Divider(),
                itemBuilder: (context, i) => _tableRow(list[i], today),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tableRow(Medicine m, DateTime today) {
    final muted = TextStyle(fontSize: 12, color: mutedColor(context));
    final expiryPill = _expiryPill(m, today);
    return InkWell(
      onTap: () => showMedicineForm(context, existing: m),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (m.prescription) ...[
                        const SizedBox(width: 6),
                        const Pill('Rx', color: AppColors.violet),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${m.form} · ${m.pack} · ${m.manufacturer}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(
                m.category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.batch, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('Rack ${m.rack}', style: muted),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fmtDate(m.expiry), maxLines: 1),
                  if (expiryPill != null) ...[
                    const SizedBox(height: 3),
                    expiryPill,
                  ],
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${m.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  _stockPill(m),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                money(m.mrp),
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(
              width: 96,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: () => showMedicineForm(context, existing: m),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: () => _delete(m),
                    icon: const Icon(Icons.delete_outline, size: 19),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Medicine m, DateTime today) {
    final muted = TextStyle(fontSize: 12.5, color: mutedColor(context));
    final expiryPill = _expiryPill(m, today);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      onTap: () => showMedicineForm(context, existing: m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text('${m.category} · ${m.form} · ${m.pack}', style: muted),
                Text(
                  'Batch ${m.batch} · Rack ${m.rack} · Exp ${fmtDate(m.expiry)}',
                  style: muted,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${m.quantity} in stock',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    _stockPill(m),
                    if (expiryPill != null) expiryPill,
                    if (m.prescription)
                      const Pill('Rx', color: AppColors.violet),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  money(m.mrp),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => _delete(m),
                icon: const Icon(Icons.delete_outline, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showMedicineForm(BuildContext context, {Medicine? existing}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _MedicineForm(existing: existing),
  );
}

class _MedicineForm extends StatefulWidget {
  const _MedicineForm({this.existing});

  final Medicine? existing;

  @override
  State<_MedicineForm> createState() => _MedicineFormState();
}

class _MedicineFormState extends State<_MedicineForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _form;
  late final TextEditingController _pack;
  late final TextEditingController _maker;
  late final TextEditingController _batch;
  late final TextEditingController _rack;
  late final TextEditingController _quantity;
  late final TextEditingController _reorder;
  late final TextEditingController _cost;
  late final TextEditingController _mrp;
  late String _category;
  late int _supplierId;
  late DateTime _expiry;
  late bool _prescription;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    final t = store.today;
    _name = TextEditingController(text: m?.name ?? '');
    _form = TextEditingController(text: m?.form ?? 'Tablet');
    _pack = TextEditingController(text: m?.pack ?? 'Strip of 10');
    _maker = TextEditingController(text: m?.manufacturer ?? '');
    _batch = TextEditingController(text: m?.batch ?? '');
    _rack = TextEditingController(text: m?.rack ?? '');
    _quantity = TextEditingController(text: '${m?.quantity ?? 0}');
    _reorder = TextEditingController(text: '${m?.reorderLevel ?? 10}');
    _cost = TextEditingController(text: _num(m?.purchasePrice));
    _mrp = TextEditingController(text: _num(m?.mrp));
    _category = m?.category ??
        (store.categories.isEmpty ? 'General' : store.categories.first);
    final supplier = store.supplierById(m?.supplierId);
    _supplierId = supplier?.id ?? 0;
    _expiry = m?.expiry ?? DateTime(t.year + 1, t.month, t.day);
    _prescription = m?.prescription ?? false;
  }

  String _num(double? v) {
    if (v == null) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _form,
      _pack,
      _maker,
      _batch,
      _rack,
      _quantity,
      _reorder,
      _cost,
      _mrp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  String? _wholeNumber(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return 'Enter a whole number';
    if (n < 0) return 'Cannot be negative';
    return null;
  }

  String? _price(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null) return 'Enter an amount';
    if (n <= 0) return 'Must be more than 0';
    return null;
  }

  Future<void> _pickExpiry() async {
    final t = store.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry,
      firstDate: DateTime(t.year - 3),
      lastDate: DateTime(t.year + 10),
      helpText: 'Expiry date',
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final medicine = Medicine(
      id: widget.existing?.id ?? 0,
      name: _name.text.trim(),
      category: _category,
      form: _form.text.trim(),
      pack: _pack.text.trim(),
      manufacturer: _maker.text.trim(),
      supplierId: _supplierId == 0 ? null : _supplierId,
      batch: _batch.text.trim(),
      expiry: _expiry,
      quantity: int.parse(_quantity.text.trim()),
      reorderLevel: int.parse(_reorder.text.trim()),
      purchasePrice: double.parse(_cost.text.trim()),
      mrp: double.parse(_mrp.text.trim()),
      rack: _rack.text.trim(),
      prescription: _prescription,
    );
    try {
      store.saveMedicine(medicine);
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final categories = store.categories.contains(_category)
        ? store.categories
        : [...store.categories, _category];
    final supplierIds = [0, ...store.suppliers.map((s) => s.id)];
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final decimals = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
    ];
    Widget text(
      TextEditingController c,
      String label, {
      String? Function(String?)? validator,
      List<TextInputFormatter>? formatters,
      String? prefix,
    }) {
      return TextFormField(
        controller: c,
        validator: validator,
        inputFormatters: formatters,
        keyboardType: formatters == null ? null : TextInputType.number,
        decoration: fieldDecoration(context, label: label, prefixText: prefix),
      );
    }

    return DialogShell(
      title: editing ? 'Edit medicine' : 'Add medicine',
      subtitle: editing ? widget.existing!.name : 'New item for the inventory',
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(editing ? 'Save changes' : 'Add medicine'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            text(_name, 'Medicine name', validator: _required),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                SelectField<String>(
                  label: 'Category',
                  value: _category,
                  items: categories,
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
                text(_form, 'Form', validator: _required),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                text(_pack, 'Pack size', validator: _required),
                text(_maker, 'Manufacturer'),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                SelectField<int>(
                  label: 'Supplier',
                  value: _supplierId,
                  items: supplierIds,
                  itemLabel: (id) => id == 0
                      ? 'No supplier'
                      : (store.supplierById(id)?.agency ?? 'Supplier'),
                  onChanged: (v) => setState(() => _supplierId = v ?? 0),
                ),
                text(_batch, 'Batch number'),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pickExpiry,
                  child: InputDecorator(
                    decoration: fieldDecoration(
                      context,
                      label: 'Expiry date',
                      icon: Icons.event_outlined,
                    ),
                    child: Text(fmtDate(_expiry)),
                  ),
                ),
                text(_rack, 'Rack'),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                text(
                  _quantity,
                  'Quantity in stock',
                  validator: _wholeNumber,
                  formatters: digits,
                ),
                text(
                  _reorder,
                  'Reorder level',
                  validator: _wholeNumber,
                  formatters: digits,
                ),
              ],
            ),
            const SizedBox(height: 14),
            FieldRow(
              children: [
                text(
                  _cost,
                  'Purchase price',
                  validator: _price,
                  formatters: decimals,
                  prefix: '₹ ',
                ),
                text(
                  _mrp,
                  'MRP',
                  validator: _price,
                  formatters: decimals,
                  prefix: '₹ ',
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Needs a prescription'),
              subtitle: const Text('Shown with an Rx tag in lists and bills'),
              value: _prescription,
              onChanged: (v) => setState(() => _prescription = v),
            ),
          ],
        ),
      ),
    );
  }
}
