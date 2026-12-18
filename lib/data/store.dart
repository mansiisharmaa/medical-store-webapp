import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Where the app state is kept between visits.
abstract class Persistence {
  Future<String?> read();
  Future<void> write(String value);
}

/// Keeps the state in memory only. Used by the tests.
class MemoryPersistence implements Persistence {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async {
    value = v;
  }
}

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
class Store extends ChangeNotifier {
  Store({
    required this.persistence,
    required this.loadSeed,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Persistence persistence;
  final Future<String> Function() loadSeed;
  final DateTime Function() _clock;

  /// Changes only when the app as a whole has to rebuild (ready, theme).
  final ValueNotifier<int> appVersion = ValueNotifier<int>(0);

  bool ready = false;
  String storeName = 'MediStore Pharmacy';
  bool darkMode = false;
  List<String> categories = [];
  List<Medicine> medicines = [];
  List<Supplier> suppliers = [];
  List<Sale> sales = [];
  List<Purchase> purchases = [];

  DateTime get now => _clock();

  DateTime get today {
    final n = now;
    return DateTime(n.year, n.month, n.day);
  }

  // ---------------------------------------------------------------- loading

  Future<void> init() async {
    var loaded = false;
    try {
      final saved = await persistence.read();
      if (saved != null && saved.isNotEmpty) {
        _fromState(jsonDecode(saved) as Map<String, dynamic>);
        loaded = true;
      }
    } catch (_) {
      loaded = false;
    }
    if (!loaded) {
      await _loadSeedData();
      await _save();
    }
    ready = true;
    appVersion.value++;
    notifyListeners();
  }

  /// Throws away every change and loads the sample data again.
  Future<void> resetDemo() async {
    await _loadSeedData();
    await _save();
    notifyListeners();
  }

  Future<void> _loadSeedData() async {
    final seed = jsonDecode(await loadSeed()) as Map<String, dynamic>;
    final t = today;
    final current = now;

    categories = (seed['categories'] as List).map((e) => e as String).toList();
    suppliers = (seed['suppliers'] as List)
        .map((e) => Supplier.fromJson(e as Map<String, dynamic>))
        .toList();

    // The seed stores dates relative to "today" so the demo never looks stale.
    medicines = (seed['medicines'] as List).map((e) {
      final j = Map<String, dynamic>.from(e as Map);
      final days = j['expiryInDays'] as int;
      j['expiry'] = DateTime(t.year, t.month, t.day + days).toIso8601String();
      return Medicine.fromJson(j);
    }).toList();

    var clamp = 0;
    sales = (seed['sales'] as List).map((e) {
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

    purchases = (seed['purchases'] as List).map((e) {
      final j = Map<String, dynamic>.from(e as Map);
      j['date'] = DateTime(t.year, t.month, t.day - (j['daysAgo'] as int), 0,
              j['minuteOfDay'] as int)
          .toIso8601String();
      return Purchase.fromJson(j);
    }).toList();
  }

  void _fromState(Map<String, dynamic> s) {
    storeName = s['storeName'] as String? ?? storeName;
    darkMode = s['darkMode'] as bool? ?? false;
    categories = (s['categories'] as List).map((e) => e as String).toList();
    suppliers = (s['suppliers'] as List)
        .map((e) => Supplier.fromJson(e as Map<String, dynamic>))
        .toList();
    medicines = (s['medicines'] as List)
        .map((e) => Medicine.fromJson(e as Map<String, dynamic>))
        .toList();
    sales = (s['sales'] as List)
        .map((e) => Sale.fromJson(e as Map<String, dynamic>))
        .toList();
    purchases = (s['purchases'] as List)
        .map((e) => Purchase.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Map<String, dynamic> _toState() {
    return {
      'v': 1,
      'storeName': storeName,
      'darkMode': darkMode,
      'categories': categories,
      'suppliers': suppliers.map((e) => e.toJson()).toList(),
      'medicines': medicines.map((e) => e.toJson()).toList(),
      'sales': sales.map((e) => e.toJson()).toList(),
      'purchases': purchases.map((e) => e.toJson()).toList(),
    };
  }

  Future<void> _save() async {
    try {
      await persistence.write(jsonEncode(_toState()));
    } catch (_) {
      // Storage can be full or blocked; the app keeps working in memory.
    }
  }

  void _commit() {
    notifyListeners();
    _save();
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
    if (m.name.trim().isEmpty) {
      throw StoreException('Give the medicine a name.');
    }
    if (m.quantity < 0 || m.mrp < 0 || m.purchasePrice < 0) {
      throw StoreException('Quantity and prices cannot be negative.');
    }
    if (!categories.contains(m.category)) categories.add(m.category);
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
    _commit();
  }

  void deleteMedicine(int id) {
    medicines.removeWhere((m) => m.id == id);
    _commit();
  }

  void saveSupplier(Supplier s) {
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
    _commit();
  }

  void deleteSupplier(int id) {
    final used = medicines.where((m) => m.supplierId == id).length;
    if (used > 0) {
      throw StoreException(
          '$used medicines still list this supplier. Move them to another supplier first.');
    }
    suppliers.removeWhere((s) => s.id == id);
    _commit();
  }

  /// Records a sale and takes the sold quantities out of stock.
  Sale addSale({
    required String customer,
    required String payment,
    required double discountPercent,
    required List<LineItem> items,
  }) {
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
    for (final entry in wanted.entries) {
      medicineById(entry.key)!.quantity -= entry.value;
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
    _commit();
    return sale;
  }

  /// Records a supplier bill and adds the received quantities to stock.
  Purchase addPurchase({
    required int supplierId,
    required String invoiceNo,
    required List<LineItem> items,
  }) {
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
    for (final i in items) {
      final m = medicineById(i.medicineId);
      if (m != null) {
        m.quantity += i.quantity;
        m.purchasePrice = i.price;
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
    _commit();
    return purchase;
  }

  void setStoreName(String name) {
    final n = name.trim();
    if (n.isEmpty || n == storeName) return;
    storeName = n;
    _commit();
  }

  void setDarkMode(bool value) {
    if (darkMode == value) return;
    darkMode = value;
    appVersion.value++;
    _commit();
  }
}
