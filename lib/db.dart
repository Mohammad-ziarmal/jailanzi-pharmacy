// جیلانزی درملتون — local database (sqflite, offline-first).
// All data stays on the phone. No server, no internet needed.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

// ------------------------------------------------------------------ helpers
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String timeKey(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// 2026-12-01 -> 01-12-2026 (for display).
String fmtDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return iso;
  return '${parts[2]}-${parts[1]}-${parts[0]}';
}

String todayKey() => dateKey(DateTime.now());

/// AFN 1,250 — thousands separator, no decimals.
String fmtAfn(double v) {
  final n = v.round();
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return 'AFN ${n < 0 ? '-' : ''}$buf';
}

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

// ------------------------------------------------------------------ models
class Medicine {
  int? id;
  String name;
  String company;
  double buyPrice;
  double sellPrice;
  int stock;
  String expiry; // yyyy-MM-dd

  Medicine({
    this.id,
    required this.name,
    this.company = '',
    this.buyPrice = 0,
    required this.sellPrice,
    this.stock = 0,
    required this.expiry,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'company': company,
        'buyPrice': buyPrice,
        'sellPrice': sellPrice,
        'stock': stock,
        'expiry': expiry,
      };

  factory Medicine.fromMap(Map<String, Object?> m) => Medicine(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        company: (m['company'] as String?) ?? '',
        buyPrice: (m['buyPrice'] as num?)?.toDouble() ?? 0,
        sellPrice: (m['sellPrice'] as num?)?.toDouble() ?? 0,
        stock: (m['stock'] as num?)?.toInt() ?? 0,
        expiry: (m['expiry'] as String?) ?? '',
      );

  bool get isExpired {
    if (expiry.isEmpty) return false;
    final e = DateTime.tryParse(expiry);
    if (e == null) return false;
    return startOfDay(e).isBefore(startOfDay(DateTime.now()));
  }

  bool get isExpiringSoon {
    if (expiry.isEmpty || isExpired) return false;
    final e = DateTime.tryParse(expiry);
    if (e == null) return false;
    return startOfDay(e).difference(startOfDay(DateTime.now())).inDays <= 30;
  }

  bool get isLowStock => stock < 5;
}

class Sale {
  int? id;
  String date; // yyyy-MM-dd
  String time; // HH:mm
  double total;
  double profit;
  int? customerId;
  String? customerName;
  double paid;
  String itemsSummary;

  Sale({
    this.id,
    required this.date,
    required this.time,
    required this.total,
    required this.profit,
    this.customerId,
    this.customerName,
    required this.paid,
    this.itemsSummary = '',
  });

  double get remaining => total - paid;
  bool get isDebt => remaining > 0.5;

  factory Sale.fromMap(Map<String, Object?> m) => Sale(
        id: m['id'] as int?,
        date: (m['date'] as String?) ?? '',
        time: (m['time'] as String?) ?? '',
        total: (m['total'] as num?)?.toDouble() ?? 0,
        profit: (m['profit'] as num?)?.toDouble() ?? 0,
        customerId: m['customerId'] as int?,
        customerName: m['customerName'] as String?,
        paid: (m['paid'] as num?)?.toDouble() ?? 0,
        itemsSummary: (m['itemsSummary'] as String?) ?? '',
      );
}

class Customer {
  int? id;
  String name;
  String phone;
  String note;

  Customer({this.id, required this.name, this.phone = '', this.note = ''});

  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'phone': phone, 'note': note};

  factory Customer.fromMap(Map<String, Object?> m) => Customer(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        phone: (m['phone'] as String?) ?? '',
        note: (m['note'] as String?) ?? '',
      );
}

// ------------------------------------------------------------------ settings
class Settings {
  static const String defaultPharmacyName = 'جیلانزی درملتون';
  static const String defaultOwnerName = 'ډاکټر عصمت الله جیلانزی';

  static String pharmacyName = defaultPharmacyName;
  static String ownerName = defaultOwnerName;

  // ۴ عدده PIN قلف — یوازې په تلیفون کې خوندي کېږي (SharedPreferences).
  // null یعنې کوډ لا نه دی ټاکل سوی (لومړی خلاصېدل).
  static String? pin;

  static bool get hasPin => pin != null && pin!.isNotEmpty;

  // Default PIN chosen by the owner (2026-12-12). Used ONLY when no
  // PIN has been set yet, so first launch goes straight to the lock
  // screen. An existing PIN is never overwritten. Changeable anytime
  // in Settings -> «کوډ بدلول».
  static const String _defaultPin = '5437';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    pharmacyName =
        prefs.getString('pharmacy_name') ?? defaultPharmacyName;
    ownerName = prefs.getString('owner_name') ?? defaultOwnerName;
    pin = prefs.getString('app_pin');
    if (pin == null || pin!.isEmpty) {
      pin = _defaultPin;
      await prefs.setString('app_pin', pin!);
    }
  }

  static Future<void> setPin(String newPin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_pin', newPin);
    pin = newPin;
  }

  static Future<void> save(String pharmacy, String owner) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pharmacy_name', pharmacy);
    await prefs.setString('owner_name', owner);
    pharmacyName = pharmacy;
    ownerName = owner;
  }
}

// ------------------------------------------------------------------ database
class PharmacyDb {
  static Database? _db;

  /// Bumped after a backup restore so every tab rebuilds with the
  /// restored data instead of showing stale lists (see main.dart).
  static final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'jailanzi_pharmacy.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE medicines(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          company TEXT NOT NULL DEFAULT '',
          buyPrice REAL NOT NULL DEFAULT 0,
          sellPrice REAL NOT NULL DEFAULT 0,
          stock INTEGER NOT NULL DEFAULT 0,
          expiry TEXT NOT NULL DEFAULT ''
        )''');
      await db.execute('''
        CREATE TABLE sales(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          time TEXT NOT NULL,
          total REAL NOT NULL DEFAULT 0,
          profit REAL NOT NULL DEFAULT 0,
          customerId INTEGER,
          customerName TEXT,
          paid REAL NOT NULL DEFAULT 0,
          itemsSummary TEXT NOT NULL DEFAULT ''
        )''');
      await db.execute('''
        CREATE TABLE sale_items(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          saleId INTEGER NOT NULL,
          medicineId INTEGER NOT NULL,
          name TEXT NOT NULL,
          qty INTEGER NOT NULL,
          price REAL NOT NULL,
          buyPrice REAL NOT NULL
        )''');
      await db.execute('''
        CREATE TABLE customers(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          phone TEXT NOT NULL DEFAULT '',
          note TEXT NOT NULL DEFAULT ''
        )''');
    });
    return _db!;
  }

  // ---- medicines ----
  static Future<List<Medicine>> getMedicines({String search = ''}) async {
    final d = await db;
    final rows = await d.query('medicines', orderBy: 'name COLLATE NOCASE');
    var list = rows.map(Medicine.fromMap).toList();
    if (search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      list = list
          .where((m) =>
              m.name.toLowerCase().contains(q) ||
              m.company.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  static Future<int> insertMedicine(Medicine m) async {
    final d = await db;
    return d.insert('medicines', m.toMap());
  }

  static Future<int> updateMedicine(Medicine m) async {
    final d = await db;
    return d.update('medicines', m.toMap(),
        where: 'id = ?', whereArgs: [m.id]);
  }

  static Future<int> deleteMedicine(int id) async {
    final d = await db;
    return d.delete('medicines', where: 'id = ?', whereArgs: [id]);
  }

  // ---- sales ----
  static Future<List<Sale>> getSales({String? fromDate, int limit = 100}) async {
    final d = await db;
    final rows = await d.query(
      'sales',
      where: fromDate == null ? null : 'date >= ?',
      whereArgs: fromDate == null ? null : [fromDate],
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.map(Sale.fromMap).toList();
  }

  /// Creates a sale, its items, and reduces stock — all in one transaction.
  static Future<int> insertSale({
    required Medicine medicine,
    required int qty,
    required double unitPrice,
    Customer? customer,
    required double paid,
  }) async {
    final d = await db;
    final now = DateTime.now();
    final total = qty * unitPrice;
    final profit = qty * (unitPrice - medicine.buyPrice);
    return d.transaction<int>((txn) async {
      final saleId = await txn.insert('sales', {
        'date': dateKey(now),
        'time': timeKey(now),
        'total': total,
        'profit': profit,
        'customerId': customer?.id,
        'customerName': customer?.name,
        'paid': paid,
        'itemsSummary': '${medicine.name} × $qty',
      });
      await txn.insert('sale_items', {
        'saleId': saleId,
        'medicineId': medicine.id,
        'name': medicine.name,
        'qty': qty,
        'price': unitPrice,
        'buyPrice': medicine.buyPrice,
      });
      await txn.update(
        'medicines',
        {'stock': medicine.stock - qty},
        where: 'id = ?',
        whereArgs: [medicine.id],
      );
      return saleId;
    });
  }

  static Future<double> sumSales(String fromDate) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COALESCE(SUM(total), 0) AS s FROM sales WHERE date >= ?',
        [fromDate]);
    return (rows.first['s'] as num?)?.toDouble() ?? 0;
  }

  static Future<double> sumProfit(String fromDate) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COALESCE(SUM(profit), 0) AS s FROM sales WHERE date >= ?',
        [fromDate]);
    return (rows.first['s'] as num?)?.toDouble() ?? 0;
  }

  static Future<int> countSales(String fromDate) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COUNT(*) AS c FROM sales WHERE date >= ?', [fromDate]);
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  static Future<double> sumDebts() async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COALESCE(SUM(total - paid), 0) AS s FROM sales WHERE customerId IS NOT NULL AND total > paid');
    return (rows.first['s'] as num?)?.toDouble() ?? 0;
  }

  static Future<List<Map<String, Object?>>> topMedicines(
      String fromDate) async {
    final d = await db;
    return d.rawQuery(
        'SELECT name, SUM(qty) AS qty, SUM(qty * price) AS amount '
        'FROM sale_items JOIN sales ON sales.id = sale_items.saleId '
        'WHERE sales.date >= ? GROUP BY name ORDER BY qty DESC LIMIT 5',
        [fromDate]);
  }

  static Future<void> recordPayment(int saleId, double amount) async {
    final d = await db;
    await d.rawUpdate(
        'UPDATE sales SET paid = MIN(total, paid + ?) WHERE id = ?',
        [amount, saleId]);
  }

  // ---- customers ----
  static Future<List<Customer>> getCustomers() async {
    final d = await db;
    final rows = await d.query('customers', orderBy: 'name COLLATE NOCASE');
    return rows.map(Customer.fromMap).toList();
  }

  static Future<int> insertCustomer(Customer c) async {
    final d = await db;
    return d.insert('customers', c.toMap());
  }

  static Future<int> updateCustomer(Customer c) async {
    final d = await db;
    return d.update('customers', c.toMap(),
        where: 'id = ?', whereArgs: [c.id]);
  }

  static Future<double> customerDebt(int customerId) async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COALESCE(SUM(total - paid), 0) AS s FROM sales '
        'WHERE customerId = ? AND total > paid',
        [customerId]);
    return (rows.first['s'] as num?)?.toDouble() ?? 0;
  }

  static Future<List<Sale>> customerUnpaidSales(int customerId) async {
    final d = await db;
    final rows = await d.query(
      'sales',
      where: 'customerId = ? AND total > paid',
      whereArgs: [customerId],
      orderBy: 'id DESC',
    );
    return rows.map(Sale.fromMap).toList();
  }
}
