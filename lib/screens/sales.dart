import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/invoice.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final q = _query.trim().toLowerCase();
        final all = store.salesNewestFirst;
        final list = all.where((s) {
          if (q.isEmpty) return true;
          return s.invoiceNo.toLowerCase().contains(q) ||
              s.customer.toLowerCase().contains(q) ||
              s.payment.toLowerCase().contains(q) ||
              s.items.any((i) => i.name.toLowerCase().contains(q));
        }).toList();
        final today = store.dailySales(1).first;
        final week = store.salesInLastDays(7);
        final month = store.salesInLastDays(30);
        final weekTotal = week.fold<double>(0, (s, e) => s + e.total);
        final monthTotal = month.fold<double>(0, (s, e) => s + e.total);
        final average = month.isEmpty ? 0.0 : monthTotal / month.length;

        return PageFrame(
          title: 'Sales',
          subtitle: '${countOf(all.length, 'bill', 'bills')} on record',
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ResponsiveGrid(
                      minItemWidth: 220,
                      children: [
                        StatCard(
                          label: 'Today',
                          value: money(today.total),
                          note: countOf(today.bills, 'bill', 'bills'),
                          icon: Icons.today_outlined,
                          color: AppColors.teal,
                        ),
                        StatCard(
                          label: 'Last 7 days',
                          value: money(weekTotal),
                          note: countOf(week.length, 'bill', 'bills'),
                          icon: Icons.date_range_outlined,
                          color: AppColors.info,
                        ),
                        StatCard(
                          label: 'Last 30 days',
                          value: money(monthTotal),
                          note: countOf(month.length, 'bill', 'bills'),
                          icon: Icons.calendar_month_outlined,
                          color: AppColors.violet,
                        ),
                        StatCard(
                          label: 'Average bill',
                          value: money(average),
                          note: 'Over the last 30 days',
                          icon: Icons.receipt_outlined,
                          color: AppColors.ok,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: fieldDecoration(
                        context,
                        hint: 'Search by invoice number, customer or medicine',
                        icon: Icons.search,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (list.isEmpty)
                      const AppCard(
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'No bills match',
                        ),
                      ),
                  ],
                ),
              ),
              SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (context, i) => const SizedBox(height: 8),
                itemBuilder: (context, i) => _SaleTile(sale: list[i]),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        );
      },
    );
  }
}

class _SaleTile extends StatelessWidget {
  const _SaleTile({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final names = sale.items.map((i) => i.name).join(', ');
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: () => showSaleInvoice(context, sale),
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
                      sale.invoiceNo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(sale.customer),
                    Pill(sale.payment, color: AppColors.info),
                    if (sale.discountPercent > 0)
                      Pill(
                        '${sale.discountPercent.toStringAsFixed(0)}% off',
                        color: AppColors.ok,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
                ),
                Text(
                  '${fmtDateTime(sale.date)} · ${countOf(sale.units, 'unit', 'units')}',
                  style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            money(sale.total),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 20, color: mutedColor(context)),
        ],
      ),
    );
  }
}
