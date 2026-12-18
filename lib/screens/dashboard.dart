import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/invoice.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  /// Switches to another page of the app, by its index in the navigation.
  final ValueChanged<int> onNavigate;

  String _greeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final now = store.now;
        final today = store.today;
        final daily = store.dailySales(14);
        final todayTotal = daily.last;
        final last30 = store.salesInLastDays(30);
        final total30 = last30.fold<double>(0, (s, e) => s + e.total);
        final low = store.lowStock;
        final out = store.outOfStock;
        final expiring = store.expiringSoon();
        final expired = store.expired;
        final byCategory = store.salesByCategory(30);
        final top = store.topSellers(30, 6);
        final recent = store.salesNewestFirst.take(6).toList();
        final total14 = daily.fold<double>(0, (s, e) => s + e.total);

        return PageFrame(
          title: _greeting(now.hour),
          subtitle: '${store.storeName} · ${fmtLongDate(now)}',
          actions: [
            OutlinedButton.icon(
              onPressed: () => onNavigate(1),
              icon: const Icon(Icons.medication_outlined, size: 18),
              label: const Text('Inventory'),
            ),
            FilledButton.icon(
              onPressed: () => onNavigate(2),
              icon: const Icon(Icons.add_shopping_cart, size: 18),
              label: const Text('New sale'),
            ),
          ],
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              ResponsiveGrid(
                minItemWidth: 250,
                children: [
                  StatCard(
                    label: "Today's sales",
                    value: money(todayTotal.total),
                    note: '${countOf(todayTotal.bills, 'bill', 'bills')} so far',
                    icon: Icons.payments_outlined,
                    color: AppColors.teal,
                    onTap: () => onNavigate(3),
                  ),
                  StatCard(
                    label: 'Sales, last 30 days',
                    value: money(total30),
                    note: countOf(last30.length, 'bill', 'bills'),
                    icon: Icons.trending_up,
                    color: AppColors.info,
                    onTap: () => onNavigate(3),
                  ),
                  StatCard(
                    label: 'Medicines',
                    value: '${store.medicines.length}',
                    note: '${store.categories.length} categories',
                    icon: Icons.medication_outlined,
                    color: AppColors.violet,
                    onTap: () => onNavigate(1),
                  ),
                  StatCard(
                    label: 'Stock value at cost',
                    value: money(store.stockCostValue),
                    note: '${money(store.stockMrpValue)} at MRP',
                    icon: Icons.inventory_2_outlined,
                    color: AppColors.ok,
                    onTap: () => onNavigate(1),
                  ),
                  StatCard(
                    label: 'Low stock',
                    value: '${low.length}',
                    note: '${out.length} out of stock',
                    icon: Icons.warning_amber_rounded,
                    color: AppColors.warn,
                    onTap: () => onNavigate(1),
                  ),
                  StatCard(
                    label: 'Expiring in 60 days',
                    value: '${expiring.length}',
                    note: '${expired.length} already expired',
                    icon: Icons.event_busy_outlined,
                    color: AppColors.danger,
                    onTap: () => onNavigate(1),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TwoColumns(
                left: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(
                        'Sales, last 14 days',
                        note: '${money(total14)} in total',
                      ),
                      BarChartMini(
                        height: 220,
                        values: [for (final d in daily) d.total],
                        labels: [for (final d in daily) fmtDayMonth(d.day)],
                        tooltips: [
                          for (final d in daily)
                            '${fmtDayMonth(d.day)}: ${money(d.total)} from ${countOf(d.bills, 'bill', 'bills')}',
                        ],
                      ),
                    ],
                  ),
                ),
                right: _AlertsCard(
                  today: today,
                  low: low,
                  out: out,
                  expiring: expiring,
                  expired: expired,
                  onOpenInventory: () => onNavigate(1),
                ),
              ),
              const SizedBox(height: 16),
              TwoColumns(
                leftFlex: 1,
                rightFlex: 1,
                left: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionTitle(
                        'Sales by category',
                        note: 'Last 30 days',
                      ),
                      if (byCategory.isEmpty)
                        const EmptyState(
                          icon: Icons.pie_chart_outline,
                          title: 'No sales yet',
                        ),
                      for (final entry in byCategory.take(8))
                        _CategoryBar(
                          label: entry.key,
                          value: entry.value,
                          max: byCategory.first.value,
                        ),
                    ],
                  ),
                ),
                right: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionTitle(
                        'Top sellers',
                        note: 'By units sold in the last 30 days',
                      ),
                      if (top.isEmpty)
                        const EmptyState(
                          icon: Icons.leaderboard_outlined,
                          title: 'No sales yet',
                        ),
                      for (var i = 0; i < top.length; i++)
                        _RankRow(
                          rank: i + 1,
                          name: top[i].name,
                          detail: countOf(top[i].units, 'unit', 'units'),
                          amount: money(top[i].revenue),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(
                      'Recent sales',
                      trailing: TextButton(
                        onPressed: () => onNavigate(3),
                        child: const Text('See all'),
                      ),
                    ),
                    if (recent.isEmpty)
                      const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No sales yet',
                      ),
                    for (final sale in recent) _RecentSaleRow(sale: sale),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({
    required this.today,
    required this.low,
    required this.out,
    required this.expiring,
    required this.expired,
    required this.onOpenInventory,
  });

  final DateTime today;
  final List<Medicine> low;
  final List<Medicine> out;
  final List<Medicine> expiring;
  final List<Medicine> expired;
  final VoidCallback onOpenInventory;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (final m in out.take(3)) {
      rows.add(_AlertRow(
        name: m.name,
        detail: m.category,
        pill: const Pill('Out of stock', color: AppColors.danger),
      ));
    }
    for (final m in low.take(4)) {
      rows.add(_AlertRow(
        name: m.name,
        detail: 'Reorder at ${m.reorderLevel}',
        pill: Pill('${m.quantity} left', color: AppColors.warn),
      ));
    }
    for (final m in expired.take(2)) {
      rows.add(_AlertRow(
        name: m.name,
        detail: 'Batch ${m.batch}',
        pill: const Pill('Expired', color: AppColors.danger),
      ));
    }
    for (final m in expiring.take(3)) {
      final days = m.daysToExpiry(today);
      rows.add(_AlertRow(
        name: m.name,
        detail: 'Batch ${m.batch}',
        pill: Pill(
          days == 0 ? 'Expires today' : 'Expires in $days d',
          color: AppColors.warn,
        ),
      ));
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            'Needs attention',
            note: 'Stock running out and batches near expiry',
            trailing: TextButton(
              onPressed: onOpenInventory,
              child: const Text('Open inventory'),
            ),
          ),
          if (rows.isEmpty)
            const EmptyState(
              icon: Icons.check_circle_outline,
              title: 'Nothing needs attention',
              message: 'Stock levels and expiry dates all look fine.',
            ),
          ...rows,
        ],
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.name,
    required this.detail,
    required this.pill,
  });

  final String name;
  final String detail;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          pill,
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.label,
    required this.value,
    required this.max,
  });

  final String label;
  final double value;
  final double max;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                money(value),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              backgroundColor: scheme.primary.withValues(alpha: 0.1),
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.rank,
    required this.name,
    required this.detail,
    required this.amount,
  });

  final int rank;
  final String name;
  final String detail;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$rank',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: scheme.primary,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  detail,
                  style: TextStyle(fontSize: 12, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(amount, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _RecentSaleRow extends StatelessWidget {
  const _RecentSaleRow({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showSaleInvoice(context, sale),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${sale.invoiceNo} · ${sale.customer}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${fmtDateTime(sale.date)} · ${countOf(sale.units, 'unit', 'units')} · ${sale.payment}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: mutedColor(context)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              money(sale.total),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: mutedColor(context)),
          ],
        ),
      ),
    );
  }
}
