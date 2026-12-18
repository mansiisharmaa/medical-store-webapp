import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/store.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name;
  bool _resetting = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: store.storeName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _saveName() {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'The store needs a name.');
      return;
    }
    try {
      store.setStoreName(_name.text);
    } on StoreException catch (e) {
      showSnack(context, e.message);
      return;
    }
    showSnack(context, 'Store name saved.');
  }

  Future<void> _reset() async {
    final ok = await confirmDialog(
      context,
      title: 'Reset the demo data?',
      message:
          'This replaces the shared data for everyone, on the web and on Android, with the 200 sample medicines, suppliers, sales and purchases.',
      confirmLabel: 'Reset',
    );
    if (!ok || !mounted) return;
    setState(() => _resetting = true);
    String message = 'Demo data loaded again.';
    try {
      await store.resetDemo();
    } on StoreException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _resetting = false);
    showSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final muted = TextStyle(color: mutedColor(context));
        return PageFrame(
          title: 'Settings',
          subtitle: 'Store details, appearance and shared data',
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle(
                              'Store',
                              note: 'Shown on the dashboard and on invoices',
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _name,
                                    onSubmitted: (v) => _saveName(),
                                    decoration: fieldDecoration(
                                      context,
                                      label: 'Store name',
                                      icon: Icons.storefront_outlined,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                FilledButton(
                                  onPressed: _saveName,
                                  child: const Text('Save'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle('Appearance'),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Dark mode'),
                              subtitle: const Text(
                                'Easier on the eyes at the counter in the evening',
                              ),
                              value: store.darkMode,
                              onChanged: store.setDarkMode,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle(
                              'Data',
                              note:
                                  'Kept in Firebase and shared live by the web and Android apps.',
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Pill(
                                  countOf(store.medicines.length, 'medicine', 'medicines'),
                                  color: AppColors.teal,
                                ),
                                Pill(
                                  '${store.categories.length} categories',
                                  color: AppColors.violet,
                                ),
                                Pill(
                                  '${store.suppliers.length} suppliers',
                                  color: AppColors.info,
                                ),
                                Pill(
                                  '${store.sales.length} sales',
                                  color: AppColors.ok,
                                ),
                                Pill(
                                  '${store.purchases.length} purchases',
                                  color: AppColors.warn,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'The sample medicines use common generic names. Suppliers, customers, batches and prices are made up.',
                              style: muted,
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: _resetting ? null : _reset,
                                icon: const Icon(Icons.restart_alt, size: 18),
                                label: Text(
                                  _resetting
                                      ? 'Resetting…'
                                      : 'Reset demo data',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle('About'),
                            Text(
                              'MediStore is a Flutter app for a pharmacy counter, on Android and the web: inventory with expiry and stock alerts, billing with printable invoices, supplier purchases and sales figures.',
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
