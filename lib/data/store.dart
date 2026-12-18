import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'backend.dart';
import 'models.dart';

/// A change the store refuses, with a message that can be shown to the user.
class StoreException implements Exception {
  StoreException(this.message);
  final String message;

  @override
  String toString() => message;
}

class DayTotal {
  const DayTotal(this.day, this.total, this.bills);
  final DateTime day;
  final double total;
  final int bills;
}

class TopSeller {
  TopSeller(this.name);
  final String name;
  int units = 0;
  double revenue = 0;
}

/// All of the app's data and the rules for changing it.
///
/// The data lives in the shared [backend], so every device running the app
/// sees the same medicines, bills and suppliers, and sees changes as they
/// happen. Reading is open; changing needs a signed-in staff account.
class Store extends ChangeNotifier {
  Store({
    required this.backend,
    required this.local,
    required this.loadSeed,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Backend backend;
  final LocalSettings local;
  final Future<String> Function() loadSeed;
  final DateTime Function() _clock;

  /// Changes only when the app as a whole has to rebuild (ready, theme).
  final ValueNotifier<int> appVersion = ValueNotifier<int>(0);

  /// A problem to tell the user about, such as a change that did not save.
  final ValueNotifier<String?> problem = ValueNotifier<String?>(null);

  bool ready = false;
  String storeName = 'MediStore Pharmacy';
  bool darkMode = false;
  List<String> categories = [];
  List<Medicine> medicines = [];
  List<Supplier> suppliers = [];
  List<Sale> sales = [];
  List<Purchase> purchases = [];

  final Set<String> _arrived = {};

  DateTime get now => _clock();

  DateTime get today {
    final n = now;
    return DateTime(n.year, n.month, n.day);
  }

  // ---------------------------------------------------------------- account

  bool get canWrite => backend.canWrite;

  String? get userEmail => backend.userEmail;

  Future<void> signIn(String email, String password) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw StoreException('Enter your email and password.');
    }
    try {
      await backend.signIn(email, password);
    } on BackendException catch (e) {
      throw StoreException(e.message);
    }
  }

  Future<void> signOut() => backend.signOut();

  void _requireStaff() {
    if (!canWrite) {
      throw StoreException('Sign in with a staff account to make changes.');
    }
  }

  // ---------------------------------------------------------------- loading

  Future<void> init() async {
    try {
      darkMode = await local.readDarkMode();
    } catch (_) {
      darkMode = false;
    }
    appVersion.value++;
    backend.onAuthChanged = notifyListeners;

    backend.watch('medicines', (docs) {
      medicines = docs.map(Medicine.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      _loaded('medicines');
    }, _watchFailed);
    backend.watch('suppliers', (docs) {
      suppliers = docs.map(Supplier.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      _loaded('suppliers');
    }, _watchFailed);
    backend.watch('sales', (docs) {
      sales = docs.map(Sale.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      _loaded('sales');
    }, _watchFailed);
    backend.watch('purchases', (docs) {
      purchases = docs.map(Purchase.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      _loaded('purchases');
    }, _watchFailed);
    backend.watch('meta', (docs) {
      for (final d in docs) {
        if (d['_id'] != 'settings') continue;
        storeName = d['storeName'] as String? ?? storeName;
        categories = ((d['categories'] as List?) ?? const [])
            .map((e) => e as String)
            .toList();
      }
      _loaded('meta');
    }, _watchFailed);
  }

  void _loaded(String collection) {
    _arrived.add(collection);
    if (!ready && _arrived.length == 5) {
      ready = true;
      appVersion.value++;
    }
    notifyListeners();
  }

  void _watchFailed(Object error) {
    problem.value =
        'The store data could not be loaded. Check the connection and reload.';
    if (!ready) {
      ready = true;
      appVersion.value++;
    }
    notifyListeners();
  }

  Map<String, dynamic> get _settingsDoc =>
      {'storeName': storeName, 'categories': categories};

  /// Sends the changes to the shared store. The lists were already updated,
  /// so the screen does not wait for the network.
  void _push(List<Change> changes) {
    notifyListeners();
    backend.commit(changes).catchError((Object e) {
      problem.value = e is BackendException
          ? e.message
          : 'A change could not be saved. Check the connection.';
    });
  }

  /// Replaces everything in the shared store with the sample data.
  Future<void> resetDemo() async {
    _requireStaff();
    final seed = jsonDecode(await loadSeed()) as Map<String, dynamic>;
    final t = today;
    final current = now;

    final newCategories =
        (seed['categories'] as List).map((e) => e as String).toList();
    final newSuppliers = (seed['suppliers'] as List)
        .map((e) => Supplier.fromJson(e as Map<String, dynamic>))
        .toList();

    // The seed stores dates relative to "today" so the demo never looks stale.
    final newMedicines = (seed['medicines'] as List).map((e) {
      final j = Map<String, dynamic>.from(e as Map);
      final days = j['expiryInDays'] as int;
      j['expiry'] = DateTime(t.year, t.month, t.day + days).toIso8601String();
      return Medicine.fromJson(j);
    }).toList();

    var clamp = 0;
    final newSales = (seed['sales'] as List).map((e) {
      final j = Map<String, dynamic>.from(e as Map);
      var date = DateTime(t.year, t.month, t.day - (j['daysAgo'] as int), 0,
          j['minuteOfDay'] as int);
      if (date.isAfter(current)) {
        clamp++;
        date = current.subtract(Duration(minutes: 3 * clamp));
      }
      j['date'] = date.toIso8601String();
      return Sale.fromJson(j);
    }).toList();

    final newPurchases = (seed['purchases'] as List).map((e) {
      final j = Map<String, dynamic>.from(e as Map);
      j['date'] = DateTime(t.year, t.month, t.day - (j['daysAgo'] as int), 0,
              j['minuteOfDay'] as int)
          .toIso8601String();
      return Purchase.fromJson(j);
    }).toList();

    final changes = <Change>[];
    void replace(String collection, Iterable<int> oldIds,
        Map<int, Map<String, dynamic>> docs) {
      for (final id in oldIds) {
        if (!docs.containsKey(id)) changes.add(Change.delete(collection, '$id'));
      }
      for (final e in docs.entries) {
        changes.add(Change.set(collection, '${e.key}', e.value));
      }
    }

    replace('medicines', medicines.map((e) => e.id),
        {for (final m in newMedicines) m.id: m.toJson()});
    replace('suppliers', suppliers.map((e) => e.id),
        {for (final s in newSuppliers) s.id: s.toJson()});
    replace('sales', sales.map((e) => e.id),
        {for (final s in newSales) s.id: s.toJson()});
    replace('purchases', purchases.map((e) => e.id),
        {for (final p in newPurchases) p.id: p.toJson()});
    changes.add(Change.set('meta', 'settings',
        {'storeName': storeName, 'categories': newCategories}));

    try {
      await backend.commit(changes);
    } on BackendException catch (e) {
      throw StoreException(e.message);
    }
    categories = newCategories;
    suppliers = newSuppliers;
    medicines = newMedicines;
    sales = newSales;
    purchases = newPurchases;
    notifyListeners();
  }

  int _nextId(Iterable<int> ids) =>
      ids.fold<int>(0, (a, b) => a > b ? a : b) + 1;

  // ---------------------------------------------------------------- lookups

  Medicine? medicineById(int id) {
    for (final m in medicines) {
      if (m.id == id) return m;
    }
    return null;
  }

  Supplier? supplierById(int? id) {
    if (id == null) return null;
    for (final s in suppliers) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<Medicine> medicinesOfSupplier(int supplierId) =>
      medicines.where((m) => m.supplierId == supplierId).toList();

  List<Purchase> purchasesOfSupplier(int supplierId) =>
      purchases.where((p) => p.supplierId == supplierId).toList();

  // ---------------------------------------------------------------- figures

  double get stockCostValue =>
      medicines.fold<double>(0, (s, m) => s + m.quantity * m.purchasePrice);

  double get stockMrpValue =>
      medicines.fold<double>(0, (s, m) => s + m.quantity * m.mrp);

  List<Medicine> get lowStock {
    final list = medicines.where((m) => m.isLow).toList();
    list.sort((a, b) => a.quantity.compareTo(b.quantity));
    return list;
  }

  List<Medicine> get outOfStock => medicines.where((m) => m.isOut).toList();

  /// Not yet expired, but expiring within [withinDays].
  List<Medicine> expiringSoon([int withinDays = 60]) {
    final t = today;
    final list = medicines.where((m) {
      final d = m.daysToExpiry(t);
      return d >= 0 && d <= withinDays;
    }).toList();
    list.sort((a, b) => a.expiry.compareTo(b.expiry));
    return list;
  }

  List<Medicine> get expired {
    final t = today;
    return medicines.where((m) => m.daysToExpiry(t) < 0).toList();
  }

  List<Sale> get salesNewestFirst {
    final list = sales.toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  List<Purchase> get purchasesNewestFirst {
    final list = purchases.toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Sales made today and in the [days] - 1 days before it.
  List<Sale> salesInLastDays(int days) {
    final t = today;
    final from = DateTime(t.year, t.month, t.day - (days - 1));
    return sales.where((s) => !s.date.isBefore(from)).toList();
  }

  /// One entry per day, oldest first, ending today.
  List<DayTotal> dailySales(int days) {
    final t = today;
    final out = <DayTotal>[];
    for (var i = days - 1; i >= 0; i--) {
      final day = DateTime(t.year, t.month, t.day - i);
      var total = 0.0;
      var bills = 0;
      for (final s in sales) {
        if (sameDay(s.date, day)) {
          total += s.total;
          bills++;
        }
      }
      out.add(DayTotal(day, total, bills));
    }
    return out;
  }

  /// Revenue per category over the last [days] days, largest first.
  List<MapEntry<String, double>> salesByCategory(int days) {
    final totals = <String, double>{};
    for (final s in salesInLastDays(days)) {
      final factor = 1 - s.discountPercent / 100;
      for (final i in s.items) {
        final cat = medicineById(i.medicineId)?.category ?? 'Other';
        totals[cat] = (totals[cat] ?? 0) + i.total * factor;
      }
    }
    final list = totals.entries.toList();
    list.sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  List<TopSeller> topSellers(int days, int count) {
    final byName = <String, TopSeller>{};
    for (final s in salesInLastDays(days)) {
      final factor = 1 - s.discountPercent / 100;
      for (final i in s.items) {
        final t = byName.putIfAbsent(i.name, () => TopSeller(i.name));
        t.units += i.quantity;
        t.revenue += i.total * factor;
      }
    }
    final list = byName.values.toList();
    list.sort((a, b) => b.units.compareTo(a.units));
    return list.take(count).toList();
  }

  // ---------------------------------------------------------------- changes

  /// Adds the medicine when its id is 0, otherwise replaces the stored one.
  void saveMedicine(Medicine m) {
    _requireStaff();
    if (m.name.trim().isEmpty) {
      throw StoreException('Give the medicine a name.');
    }
    if (m.quantity < 0 || m.mrp < 0 || m.purchasePrice < 0) {
      throw StoreException('Quantity and prices cannot be negative.');
    }
    final changes = <Change>[];
    if (!categories.contains(m.category)) {
      categories.add(m.category);
      changes.add(Change.set('meta', 'settings', _settingsDoc));
    }
    if (m.id == 0) {
      m.id = _nextId(medicines.map((e) => e.id));
      medicines.add(m);
    } else {
      final i = medicines.indexWhere((e) => e.id == m.id);
      if (i == -1) {
        medicines.add(m);
      } else {
        medicines[i] = m;
      }
    }
    changes.add(Change.set('medicines', '${m.id}', m.toJson()));
    _push(changes);
  }

  void deleteMedicine(int id) {
    _requireStaff();
    medicines.removeWhere((m) => m.id == id);
    _push([Change.delete('medicines', '$id')]);
  }

  void saveSupplier(Supplier s) {
    _requireStaff();
    if (s.agency.trim().isEmpty) {
      throw StoreException('Give the supplier an agency name.');
    }
    if (s.id == 0) {
      s.id = _nextId(suppliers.map((e) => e.id));
      suppliers.add(s);
    } else {
      final i = suppliers.indexWhere((e) => e.id == s.id);
      if (i == -1) {
        suppliers.add(s);
      } else {
        suppliers[i] = s;
      }
    }
    _push([Change.set('suppliers', '${s.id}', s.toJson())]);
  }

  void deleteSupplier(int id) {
    _requireStaff();
    final used = medicines.where((m) => m.supplierId == id).length;
    if (used > 0) {
      throw StoreException(
          '$used medicines still list this supplier. Move them to another supplier first.');
    }
    suppliers.removeWhere((s) => s.id == id);
    _push([Change.delete('suppliers', '$id')]);
  }

  /// Records a sale and takes the sold quantities out of stock.
  Sale addSale({
    required String customer,
    required String payment,
    required double discountPercent,
    required List<LineItem> items,
  }) {
    _requireStaff();
    if (items.isEmpty) {
      throw StoreException('Add at least one medicine to the bill.');
    }
    if (discountPercent < 0 || discountPercent > 100) {
      throw StoreException('The discount must be between 0 and 100%.');
    }
    final wanted = <int, int>{};
    for (final i in items) {
      if (i.quantity <= 0) {
        throw StoreException('The quantity of ${i.name} must be at least 1.');
      }
      wanted[i.medicineId] = (wanted[i.medicineId] ?? 0) + i.quantity;
    }
    final t = today;
    for (final entry in wanted.entries) {
      final m = medicineById(entry.key);
      if (m == null) {
        throw StoreException('A medicine on the bill is no longer in the inventory.');
      }
      if (m.daysToExpiry(t) < 0) {
        throw StoreException('${m.name} has expired and cannot be sold.');
      }
      if (entry.value > m.quantity) {
        throw StoreException('Only ${m.quantity} of ${m.name} in stock.');
      }
    }
    final changes = <Change>[];
    for (final entry in wanted.entries) {
      medicineById(entry.key)!.quantity -= entry.value;
      changes.add(Change.update('medicines', '${entry.key}', const {},
          increments: {'quantity': -entry.value}));
    }
    final sale = Sale(
      id: _nextId(sales.map((e) => e.id)),
      date: now,
      customer: customer.trim().isEmpty ? 'Walk-in customer' : customer.trim(),
      payment: payment,
      discountPercent: discountPercent,
      items: items
          .map((i) => LineItem(
              medicineId: i.medicineId,
              name: i.name,
              quantity: i.quantity,
              price: i.price))
          .toList(),
    );
    sales.add(sale);
    changes.add(Change.set('sales', '${sale.id}', sale.toJson()));
    _push(changes);
    return sale;
  }

  /// Records a supplier bill and adds the received quantities to stock.
  Purchase addPurchase({
    required int supplierId,
    required String invoiceNo,
    required List<LineItem> items,
  }) {
    _requireStaff();
    if (supplierById(supplierId) == null) {
      throw StoreException('Choose a supplier.');
    }
    if (items.isEmpty) {
      throw StoreException('Add at least one medicine to the purchase.');
    }
    for (final i in items) {
      if (i.quantity <= 0) {
        throw StoreException('The quantity of ${i.name} must be at least 1.');
      }
      if (i.price < 0) {
        throw StoreException('The cost of ${i.name} cannot be negative.');
      }
    }
    final changes = <Change>[];
    for (final i in items) {
      final m = medicineById(i.medicineId);
      if (m != null) {
        m.quantity += i.quantity;
        m.purchasePrice = i.price;
        changes.add(Change.update(
            'medicines', '${m.id}', {'purchasePrice': i.price},
            increments: {'quantity': i.quantity}));
      }
    }
    final id = _nextId(purchases.map((e) => e.id));
    final purchase = Purchase(
      id: id,
      date: now,
      supplierId: supplierId,
      invoiceNo: invoiceNo.trim().isEmpty ? 'PO-$id' : invoiceNo.trim(),
      items: items
          .map((i) => LineItem(
              medicineId: i.medicineId,
              name: i.name,
              quantity: i.quantity,
              price: i.price))
          .toList(),
    );
    purchases.add(purchase);
    changes.add(Change.set('purchases', '$id', purchase.toJson()));
    _push(changes);
    return purchase;
  }

  void setStoreName(String name) {
    final n = name.trim();
    if (n.isEmpty || n == storeName) return;
    _requireStaff();
    storeName = n;
    _push([Change.set('meta', 'settings', _settingsDoc)]);
  }

  /// The theme belongs to this device, so it needs no sign-in.
  void setDarkMode(bool value) {
    if (darkMode == value) return;
    darkMode = value;
    appVersion.value++;
    notifyListeners();
    local.writeDarkMode(value).catchError((Object _) {});
  }
}
