import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import '../widgets/invoice.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _customer = TextEditingController();
  final List<LineItem> _cart = [];
  String _query = '';
  String _payment = 'UPI';
  double _discount = 0;

  @override
  void dispose() {
    _search.dispose();
    _customer.dispose();
    super.dispose();
  }

  double get _subtotal => _cart.fold<double>(0, (s, i) => s + i.total);
  double get _discountAmount => _subtotal * _discount / 100;
  double get _total => _subtotal - _discountAmount;

  int _inCart(int medicineId) {
    for (final line in _cart) {
      if (line.medicineId == medicineId) return line.quantity;
    }
    return 0;
  }

  void _add(Medicine m) {
    final index = _cart.indexWhere((l) => l.medicineId == m.id);
    if (index != -1 && _cart[index].quantity >= m.quantity) {
      showSnack(context, 'Only ${m.quantity} of ${m.name} in stock.');
      return;
    }
    setState(() {
      if (index == -1) {
        _cart.add(LineItem(
          medicineId: m.id,
          name: m.name,
          quantity: 1,
          price: m.mrp,
        ));
      } else {
        _cart[index].quantity++;
      }
    });
  }

  void _changeQuantity(LineItem line, int delta) {
    final stock = store.medicineById(line.medicineId)?.quantity ?? 0;
    final next = line.quantity + delta;
    if (next > stock) {
      showSnack(context, 'Only $stock of ${line.name} in stock.');
      return;
    }
    setState(() {
      if (next <= 0) {
        _cart.remove(line);
      } else {
        line.quantity = next;
      }
    });
  }

  Future<void> _complete() async {
    Sale sale;
    try {
      sale = store.addSale(
        customer: _customer.text,
        payment: _payment,
        discountPercent: _discount,
        items: _cart,
      );
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    setState(() {
      _cart.clear();
      _customer.clear();
      _discount = 0;
    });
    await showSaleInvoice(context, sale);
  }

  List<Medicine> _results() {
    final q = _query.trim().toLowerCase();
    final list = store.medicines.where((m) {
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q) ||
          m.manufacturer.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final today = store.today;
        final results = _results();
        final searchField = TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          decoration: fieldDecoration(
            context,
            hint: 'Search a medicine to add to the bill',
            icon: Icons.search,
          ),
        );
        return PageFrame(
          title: 'New sale',
          subtitle:
              'Add medicines to the bill and complete the sale. Stock updates straight away.',
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 24),
                              child: AppCard(
                                padding: EdgeInsets.zero,
                                child: results.isEmpty
                                    ? const Center(
                                        child: EmptyState(
                                          icon: Icons.search_off,
                                          title: 'No medicines match',
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: results.length,
                                        separatorBuilder: (context, i) =>
                                            const Divider(),
                                        itemBuilder: (context, i) =>
                                            _productTile(results[i], today),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: _cartCard(context),
                      ),
                    ),
                  ],
                );
              }
              final shown = results.take(40).toList();
              return ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _cartCard(context),
                  const SizedBox(height: 16),
                  searchField,
                  const SizedBox(height: 12),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (shown.isEmpty)
                          const EmptyState(
                            icon: Icons.search_off,
                            title: 'No medicines match',
                          ),
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i > 0) const Divider(),
                          _productTile(shown[i], today),
                        ],
                      ],
                    ),
                  ),
                  if (results.length > shown.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Showing the first ${shown.length} of ${results.length}. Search to narrow the list.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: mutedColor(context),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _productTile(Medicine m, DateTime today) {
    final expired = m.daysToExpiry(today) < 0;
    final inCart = _inCart(m.id);
    Widget trailing;
    if (expired) {
      trailing = const Pill('Expired', color: AppColors.danger);
    } else if (m.isOut) {
      trailing = const Pill('Out of stock', color: AppColors.danger);
    } else {
      trailing = IconButton.filledTonal(
        tooltip: 'Add to bill',
        onPressed: () => _add(m),
        icon: const Icon(Icons.add, size: 20),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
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
                    if (inCart > 0) ...[
                      const SizedBox(width: 6),
                      Pill('$inCart on bill', color: AppColors.teal),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${m.category} · ${m.pack} · ${m.quantity} in stock',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(money(m.mrp), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }

  Widget _cartCard(BuildContext context) {
    final theme = Theme.of(context);
    final units = _cart.fold<int>(0, (s, i) => s + i.quantity);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            'Current bill',
            note: _cart.isEmpty
                ? 'Nothing added yet'
                : '${countOf(_cart.length, 'medicine', 'medicines')} · ${countOf(units, 'unit', 'units')}',
            trailing: _cart.isEmpty
                ? null
                : TextButton(
                    onPressed: () => setState(_cart.clear),
                    child: const Text('Clear'),
                  ),
          ),
          TextField(
            controller: _customer,
            decoration: fieldDecoration(
              context,
              label: 'Customer name (optional)',
              icon: Icons.person_outline,
            ),
          ),
          const SizedBox(height: 12),
          if (_cart.isEmpty)
            const EmptyState(
              icon: Icons.shopping_basket_outlined,
              title: 'The bill is empty',
              message: 'Use the + button next to a medicine to add it.',
            ),
          for (final line in _cart) _cartLine(line),
          if (_cart.isNotEmpty) ...[
            const Divider(height: 24),
            FieldRow(
              children: [
                SelectField<double>(
                  label: 'Discount',
                  value: _discount,
                  items: const [0, 5, 10, 15, 20],
                  itemLabel: (d) =>
                      d == 0 ? 'No discount' : '${d.toStringAsFixed(0)}%',
                  onChanged: (v) => setState(() => _discount = v ?? 0),
                ),
                SelectField<String>(
                  label: 'Paid by',
                  value: _payment,
                  items: const ['UPI', 'Cash', 'Card'],
                  onChanged: (v) => setState(() => _payment = v ?? 'UPI'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _amountRow('Subtotal', money2(_subtotal)),
            if (_discount > 0)
              _amountRow('Discount', '− ${money2(_discountAmount)}'),
            const SizedBox(height: 6),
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
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _complete,
              icon: const Icon(Icons.check_circle_outline, size: 19),
              label: const Text('Complete sale'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _amountRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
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

  Widget _cartLine(LineItem line) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${money2(line.price)} each',
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: line.quantity == 1 ? 'Remove' : 'One less',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeQuantity(line, -1),
            icon: Icon(
              line.quantity == 1 ? Icons.delete_outline : Icons.remove,
              size: 18,
            ),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '${line.quantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'One more',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeQuantity(line, 1),
            icon: const Icon(Icons.add, size: 18),
          ),
          SizedBox(
            width: 82,
            child: Text(
              money2(line.total),
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
