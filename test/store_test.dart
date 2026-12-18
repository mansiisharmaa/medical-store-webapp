import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medical_store/data/models.dart';
import 'package:medical_store/data/store.dart';

final DateTime _now = DateTime(2026, 12, 18, 15, 0);

const Map<String, dynamic> _seed = {
  'categories': ['Pain & Fever', 'Allergy'],
  'suppliers': [
    {
      'id': 1,
      'name': 'Test Person',
      'agency': 'Test Agency',
      'city': 'Testville',
      'phone': '000',
      'email': 'a@example.com',
    },
  ],
  'medicines': [
    {
      'id': 1,
      'name': 'Paracetamol 500 mg',
      'category': 'Pain & Fever',
      'form': 'Tablet',
      'pack': 'Strip of 15',
      'manufacturer': 'Maker',
      'supplierId': 1,
      'batch': 'A1',
      'expiryInDays': 200,
      'quantity': 10,
      'reorderLevel': 5,
      'purchasePrice': 20,
      'mrp': 30,
      'rack': 'A-1',
      'prescription': false,
    },
    {
      'id': 2,
      'name': 'Cetirizine 10 mg',
      'category': 'Allergy',
      'form': 'Tablet',
      'pack': 'Strip of 10',
      'manufacturer': 'Maker',
      'supplierId': 1,
      'batch': 'B1',
      'expiryInDays': -3,
      'quantity': 4,
      'reorderLevel': 5,
      'purchasePrice': 10,
      'mrp': 18,
      'rack': 'B-1',
      'prescription': false,
    },
  ],
  'sales': [
    {
      'id': 1,
      'daysAgo': 1,
      'minuteOfDay': 600,
      'customer': 'Walk-in customer',
      'payment': 'Cash',
      'discountPercent': 10,
      'items': [
        {'medicineId': 1, 'name': 'Paracetamol 500 mg', 'quantity': 2, 'price': 30},
      ],
    },
  ],
  'purchases': [],
};

Store _store(MemoryPersistence persistence) {
  return Store(
    persistence: persistence,
    loadSeed: () async => jsonEncode(_seed),
    clock: () => _now,
  );
}

LineItem _line(int id, String name, int quantity, double price) =>
    LineItem(medicineId: id, name: name, quantity: quantity, price: price);

void main() {
  test('the seed loads with dates relative to today', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    expect(store.ready, isTrue);
    expect(store.medicines.length, 2);
    expect(store.medicines[0].daysToExpiry(store.today), 200);
    expect(store.expired.single.name, 'Cetirizine 10 mg');
    expect(store.lowStock.single.name, 'Cetirizine 10 mg');
    expect(store.sales.single.total, closeTo(54, 0.001));
    expect(daysBetween(store.sales.single.date, store.today), 1);
  });

  test('a sale lowers stock and counts towards today', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    final sale = store.addSale(
      customer: '',
      payment: 'UPI',
      discountPercent: 0,
      items: [_line(1, 'Paracetamol 500 mg', 3, 30)],
    );
    expect(sale.customer, 'Walk-in customer');
    expect(sale.total, 90);
    expect(store.medicineById(1)!.quantity, 7);
    expect(store.dailySales(1).single.total, 90);
    expect(store.salesInLastDays(7).length, 2);
  });

  test('a sale bigger than the stock is refused and changes nothing', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    expect(
      () => store.addSale(
        customer: 'A',
        payment: 'Cash',
        discountPercent: 0,
        items: [_line(1, 'Paracetamol 500 mg', 11, 30)],
      ),
      throwsA(isA<StoreException>()),
    );
    expect(store.medicineById(1)!.quantity, 10);
    expect(store.sales.length, 1);
  });

  test('an expired medicine cannot be sold', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    expect(
      () => store.addSale(
        customer: 'A',
        payment: 'Cash',
        discountPercent: 0,
        items: [_line(2, 'Cetirizine 10 mg', 1, 18)],
      ),
      throwsA(isA<StoreException>()),
    );
  });

  test('a purchase raises stock and updates the cost', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    final purchase = store.addPurchase(
      supplierId: 1,
      invoiceNo: '',
      items: [_line(1, 'Paracetamol 500 mg', 50, 21.5)],
    );
    expect(purchase.invoiceNo, 'PO-1');
    expect(purchase.total, 1075);
    expect(store.medicineById(1)!.quantity, 60);
    expect(store.medicineById(1)!.purchasePrice, 21.5);
  });

  test('a supplier with medicines cannot be deleted', () async {
    final store = _store(MemoryPersistence());
    await store.init();
    expect(() => store.deleteSupplier(1), throwsA(isA<StoreException>()));
    expect(store.suppliers.length, 1);
  });

  test('changes survive a reload', () async {
    final persistence = MemoryPersistence();
    final first = _store(persistence);
    await first.init();
    first.addSale(
      customer: 'Riya',
      payment: 'Card',
      discountPercent: 5,
      items: [_line(1, 'Paracetamol 500 mg', 1, 30)],
    );
    first.setStoreName('Corner Pharmacy');

    final second = _store(persistence);
    await second.init();
    expect(second.storeName, 'Corner Pharmacy');
    expect(second.sales.length, 2);
    expect(second.medicineById(1)!.quantity, 9);
  });

  test('the shipped sample data has 200 categorised medicines', () async {
    final text = File('assets/data/seed.json').readAsStringSync();
    final store = Store(
      persistence: MemoryPersistence(),
      loadSeed: () async => text,
      clock: () => _now,
    );
    await store.init();
    expect(store.medicines.length, 200);
    expect(store.medicines.map((m) => m.name).toSet().length, 200);
    expect(store.categories.length, 12);
    for (final m in store.medicines) {
      expect(store.categories.contains(m.category), isTrue);
      expect(store.supplierById(m.supplierId), isNotNull);
      expect(m.mrp > m.purchasePrice, isTrue);
    }
    for (final s in store.sales) {
      expect(s.date.isAfter(_now), isFalse);
      for (final i in s.items) {
        expect(store.medicineById(i.medicineId), isNotNull);
      }
    }
  });
}
