// Plain data classes for the store. Everything serialises to JSON, which is
// how each record is kept in the shared Firestore database.

/// Whole days from [from] to [to], ignoring the time of day.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

double _toDouble(dynamic v) => (v as num).toDouble();

int _toInt(dynamic v) => (v as num).toInt();

class Medicine {
  Medicine({
    required this.id,
    required this.name,
    required this.category,
    required this.form,
    required this.pack,
    required this.manufacturer,
    required this.supplierId,
    required this.batch,
    required this.expiry,
    required this.quantity,
    required this.reorderLevel,
    required this.purchasePrice,
    required this.mrp,
    required this.rack,
    required this.prescription,
  });

  int id;
  String name;
  String category;
  String form;
  String pack;
  String manufacturer;
  int? supplierId;
  String batch;
  DateTime expiry;
  int quantity;
  int reorderLevel;
  double purchasePrice;
  double mrp;
  String rack;
  bool prescription;

  bool get isOut => quantity <= 0;
  bool get isLow => quantity > 0 && quantity <= reorderLevel;

  /// Negative when the medicine has already expired.
  int daysToExpiry(DateTime today) => daysBetween(today, expiry);

  factory Medicine.fromJson(Map<String, dynamic> j) {
    return Medicine(
      id: _toInt(j['id']),
      name: j['name'] as String,
      category: j['category'] as String,
      form: j['form'] as String,
      pack: j['pack'] as String,
      manufacturer: j['manufacturer'] as String,
      supplierId: (j['supplierId'] as num?)?.toInt(),
      batch: j['batch'] as String,
      expiry: DateTime.parse(j['expiry'] as String),
      quantity: _toInt(j['quantity']),
      reorderLevel: _toInt(j['reorderLevel']),
      purchasePrice: _toDouble(j['purchasePrice']),
      mrp: _toDouble(j['mrp']),
      rack: j['rack'] as String,
      prescription: j['prescription'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'form': form,
      'pack': pack,
      'manufacturer': manufacturer,
      'supplierId': supplierId,
      'batch': batch,
      'expiry': expiry.toIso8601String(),
      'quantity': quantity,
      'reorderLevel': reorderLevel,
      'purchasePrice': purchasePrice,
      'mrp': mrp,
      'rack': rack,
      'prescription': prescription,
    };
  }
}

class Supplier {
  Supplier({
    required this.id,
    required this.name,
    required this.agency,
    required this.city,
    required this.phone,
    required this.email,
  });

  int id;
  String name;
  String agency;
  String city;
  String phone;
  String email;

  factory Supplier.fromJson(Map<String, dynamic> j) {
    return Supplier(
      id: _toInt(j['id']),
      name: j['name'] as String,
      agency: j['agency'] as String,
      city: j['city'] as String,
      phone: j['phone'] as String,
      email: j['email'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'agency': agency,
      'city': city,
      'phone': phone,
      'email': email,
    };
  }
}

/// One line of a sale or a purchase.
class LineItem {
  LineItem({
    required this.medicineId,
    required this.name,
    required this.quantity,
    required this.price,
  });

  final int medicineId;
  final String name;
  int quantity;
  double price;

  double get total => quantity * price;

  factory LineItem.fromJson(Map<String, dynamic> j) {
    return LineItem(
      medicineId: _toInt(j['medicineId']),
      name: j['name'] as String,
      quantity: _toInt(j['quantity']),
      price: _toDouble(j['price']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'medicineId': medicineId,
      'name': name,
      'quantity': quantity,
      'price': price,
    };
  }
}

List<LineItem> _items(dynamic list) {
  return (list as List)
      .map((e) => LineItem.fromJson(Map<String, dynamic>.from(e as Map)))
      .toList();
}

class Sale {
  Sale({
    required this.id,
    required this.date,
    required this.customer,
    required this.payment,
    required this.discountPercent,
    required this.items,
  });

  final int id;
  final DateTime date;
  final String customer;
  final String payment;
  final double discountPercent;
  final List<LineItem> items;

  String get invoiceNo => 'MS-${id.toString().padLeft(4, '0')}';
  int get units => items.fold<int>(0, (s, i) => s + i.quantity);
  double get subtotal => items.fold<double>(0, (s, i) => s + i.total);
  double get discount => subtotal * discountPercent / 100;
  double get total => subtotal - discount;

  factory Sale.fromJson(Map<String, dynamic> j) {
    return Sale(
      id: _toInt(j['id']),
      date: DateTime.parse(j['date'] as String),
      customer: j['customer'] as String,
      payment: j['payment'] as String,
      discountPercent: _toDouble(j['discountPercent']),
      items: _items(j['items']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'customer': customer,
      'payment': payment,
      'discountPercent': discountPercent,
      'items': items.map((i) => i.toJson()).toList(),
    };
  }
}

class Purchase {
  Purchase({
    required this.id,
    required this.date,
    required this.supplierId,
    required this.invoiceNo,
    required this.items,
  });

  final int id;
  final DateTime date;
  final int supplierId;
  final String invoiceNo;
  final List<LineItem> items;

  int get units => items.fold<int>(0, (s, i) => s + i.quantity);
  double get total => items.fold<double>(0, (s, i) => s + i.total);

  factory Purchase.fromJson(Map<String, dynamic> j) {
    return Purchase(
      id: _toInt(j['id']),
      date: DateTime.parse(j['date'] as String),
      supplierId: _toInt(j['supplierId']),
      invoiceNo: j['invoiceNo'] as String,
      items: _items(j['items']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'supplierId': supplierId,
      'invoiceNo': invoiceNo,
      'items': items.map((i) => i.toJson()).toList(),
    };
  }
}
