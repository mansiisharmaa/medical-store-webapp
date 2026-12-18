import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/billing.dart';
import 'screens/dashboard.dart';
import 'screens/inventory.dart';
import 'screens/purchases.dart';
import 'screens/sales.dart';
import 'screens/settings.dart';
import 'screens/suppliers.dart';
import 'widgets/common.dart';
import 'widgets/sign_in.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<NavItem> navItems = [
  NavItem('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard),
  NavItem('Inventory', Icons.medication_outlined, Icons.medication),
  NavItem('New sale', Icons.point_of_sale_outlined, Icons.point_of_sale),
  NavItem('Sales', Icons.receipt_long_outlined, Icons.receipt_long),
  NavItem('Purchases', Icons.local_shipping_outlined, Icons.local_shipping),
  NavItem('Suppliers', Icons.groups_outlined, Icons.groups),
  NavItem('Settings', Icons.settings_outlined, Icons.settings),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    store.problem.addListener(_showProblem);
  }

  @override
  void dispose() {
    store.problem.removeListener(_showProblem);
    super.dispose();
  }

  void _showProblem() {
    final message = store.problem.value;
    if (message == null || !mounted) return;
    store.problem.value = null;
    showSnack(context, message);
  }

  void _go(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Every page stays alive, so a half-made bill survives a look at the
    // inventory.
    final pages = IndexedStack(
      index: _index,
      children: [
        DashboardScreen(onNavigate: _go),
        const InventoryScreen(),
        const BillingScreen(),
        const SalesScreen(),
        const PurchasesScreen(),
        const SuppliersScreen(),
        const SettingsScreen(),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                _Sidebar(index: _index, onSelect: _go),
                Expanded(child: pages),
              ],
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            backgroundColor: scheme.surface,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            titleSpacing: 0,
            title: const _Brand(compact: true),
          ),
          drawer: Drawer(
            backgroundColor: scheme.surface,
            child: Builder(
              builder: (drawerContext) {
                return _Sidebar(
                  index: _index,
                  onSelect: (i) {
                    Navigator.of(drawerContext).pop();
                    _go(i);
                  },
                );
              },
            ),
          ),
          body: pages,
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 32 : 38,
          height: compact ? 32 : 38,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            Icons.local_pharmacy_rounded,
            color: scheme.onPrimary,
            size: compact ? 19 : 22,
          ),
        ),
        const SizedBox(width: 11),
        Text(
          'MediStore',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            fontSize: compact ? 19 : 21,
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: 252,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          right: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 22),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Brand(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < navItems.length; i++)
                    _NavTile(
                      item: navItems[i],
                      selected: i == index,
                      onTap: () => onSelect(i),
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: _AccountBox(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows who is signed in, with the button to sign in or out.
class _AccountBox extends StatelessWidget {
  const _AccountBox();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small =
        theme.textTheme.bodySmall?.copyWith(color: mutedColor(context));
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final email = store.userEmail;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    email == null ? Icons.visibility_outlined : Icons.badge_outlined,
                    size: 16,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      email == null
                          ? 'View only. Sign in to make changes.'
                          : 'Signed in as $email',
                      style: small,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('Live data, shared by the web and Android apps.',
                  style: small),
              if (email == null) ...[
                const SizedBox(height: 4),
                Text('Demo login: $demoEmail, password: $demoPassword',
                    style: small),
              ],
              const SizedBox(height: 8),
              if (email == null)
                FilledButton.tonal(
                  onPressed: () => showSignIn(context),
                  child: const Text('Staff sign-in'),
                )
              else
                OutlinedButton(
                  onPressed: () => store.signOut(),
                  child: const Text('Sign out'),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.11)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 21,
                  color: color,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: selected ? scheme.primary : scheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
