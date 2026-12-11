// بیک اپ (کاپي) — offline backup / restore (Build 3).
//
// Export: ALL pharmacy data (every table + pharmacy/owner settings,
// never the PIN) into ONE JSON file the owner can share to his own
// WhatsApp or save in Files. Restore: pick that file, validate it,
// then replace all data in ONE database transaction — a bad file can
// never half-apply or wipe existing data. No server, no internet.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'db.dart';

/// Error with a ready-to-show Pashto message.
class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

/// A validated backup, ready to restore.
class BackupData {
  final Map<String, List<Map<String, Object?>>> tables;
  final String? pharmacyName;
  final String? ownerName;

  const BackupData({
    required this.tables,
    this.pharmacyName,
    this.ownerName,
  });

  int count(String table) => tables[table]?.length ?? 0;
}

class BackupService {
  static const String _format = 'jailanzi-pharmacy-backup';
  static const int _version = 1;

  /// Every table in the database (see db.dart). Order matters only
  /// for readability; there are no foreign-key constraints.
  static const List<String> _tables = [
    'medicines',
    'sales',
    'sale_items',
    'customers',
  ];

  /// Known columns per table with their kind, used to clean rows on
  /// restore: 'int', 'int?' (nullable), 'double', 'text', 'text?'.
  /// Unknown columns in a file are dropped; missing NOT NULL values
  /// get safe defaults, so a hand-edited file cannot break the DB.
  static const Map<String, Map<String, String>> _columns = {
    'medicines': {
      'id': 'int',
      'name': 'text',
      'company': 'text',
      'buyPrice': 'double',
      'sellPrice': 'double',
      'stock': 'int',
      'expiry': 'text',
    },
    'sales': {
      'id': 'int',
      'date': 'text',
      'time': 'text',
      'total': 'double',
      'profit': 'double',
      'customerId': 'int?',
      'customerName': 'text?',
      'paid': 'double',
      'itemsSummary': 'text',
    },
    'sale_items': {
      'id': 'int',
      'saleId': 'int',
      'medicineId': 'int',
      'name': 'text',
      'qty': 'int',
      'price': 'double',
      'buyPrice': 'double',
    },
    'customers': {
      'id': 'int',
      'name': 'text',
      'phone': 'text',
      'note': 'text',
    },
  };

  static const String _invalidMsg =
      'دا فایل د بیک اپ فایل نه دی. سم فایل وټاکه.';

  /// Builds the backup JSON file in the temp folder and returns it.
  /// The PIN is never included.
  static Future<File> createBackupFile() async {
    final d = await PharmacyDb.db;
    final tables = <String, Object?>{};
    for (final table in _tables) {
      final rows = await d.query(table, orderBy: 'id ASC');
      // Copy into plain maps so jsonEncode gets simple values.
      tables[table] = rows.map((r) => Map<String, Object?>.from(r)).toList();
    }
    final now = DateTime.now();
    final data = <String, Object?>{
      'format': _format,
      'version': _version,
      'app': 'جیلانزی درملتون',
      'exportedAt': now.toIso8601String(),
      'settings': {
        'pharmacy_name': Settings.pharmacyName,
        'owner_name': Settings.ownerName,
        // app_pin is deliberately NOT backed up.
      },
      'tables': tables,
    };
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'jailanzi-backup-${dateKey(now)}.json'));
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(data),
      flush: true,
    );
    return file;
  }

  /// Reads and fully validates a backup file. Throws [BackupException]
  /// with a Pashto message if the file is not one of ours. Nothing in
  /// the database is touched here.
  static Future<BackupData> readBackupFile(String path) async {
    final file = File(path);
    int length;
    try {
      length = await file.length();
    } catch (_) {
      throw const BackupException(_invalidMsg);
    }
    // A pharmacy backup is kilobytes to a few MB. Refuse huge files
    // (e.g. a video picked by mistake) before reading them.
    if (length == 0 || length > 100 * 1024 * 1024) {
      throw const BackupException(_invalidMsg);
    }

    Object? decoded;
    try {
      decoded = jsonDecode(await file.readAsString());
    } catch (_) {
      throw const BackupException(_invalidMsg);
    }
    if (decoded is! Map) throw const BackupException(_invalidMsg);
    final root = Map<String, Object?>.from(decoded);

    if (root['format'] != _format) {
      throw const BackupException(_invalidMsg);
    }
    final version = root['version'];
    if (version is! int || version < 1) {
      throw const BackupException(_invalidMsg);
    }
    if (version > _version) {
      throw const BackupException(
          'دا بیک اپ د اپ د نوي نسخي دی. لومړی اپ تازه کړه.');
    }

    final rawTables = root['tables'];
    if (rawTables is! Map) throw const BackupException(_invalidMsg);

    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in _tables) {
      final rawRows = rawTables[table];
      if (rawRows is! List) throw const BackupException(_invalidMsg);
      final seenIds = <int>{};
      final rows = <Map<String, Object?>>[];
      for (final rawRow in rawRows) {
        if (rawRow is! Map) throw const BackupException(_invalidMsg);
        final row = _cleanRow(table, Map<String, Object?>.from(rawRow));
        final id = row['id'] as int;
        if (!seenIds.add(id)) throw const BackupException(_invalidMsg);
        rows.add(row);
      }
      tables[table] = rows;
    }

    String? pharmacyName;
    String? ownerName;
    final rawSettings = root['settings'];
    if (rawSettings is Map) {
      final s = Map<String, Object?>.from(rawSettings);
      // Only these two settings are restored. A PIN in the file
      // (there should never be one) is ignored on purpose.
      if (s['pharmacy_name'] is String &&
          (s['pharmacy_name'] as String).trim().isNotEmpty) {
        pharmacyName = s['pharmacy_name'] as String;
      }
      if (s['owner_name'] is String &&
          (s['owner_name'] as String).trim().isNotEmpty) {
        ownerName = s['owner_name'] as String;
      }
    }

    return BackupData(
      tables: tables,
      pharmacyName: pharmacyName,
      ownerName: ownerName,
    );
  }

  /// Replaces ALL data with the backup in one transaction: either
  /// everything is restored or nothing changes. IDs are preserved,
  /// so sales keep pointing at the right customers and medicines.
  /// Settings (pharmacy/owner names) are restored too; the PIN on
  /// this phone is left exactly as it is.
  static Future<void> restoreBackup(BackupData data) async {
    final d = await PharmacyDb.db;
    await d.transaction((txn) async {
      // Children first, then parents (no FK constraints, but keep
      // the order sensible anyway).
      for (final table in _tables.reversed) {
        await txn.delete(table);
      }
      for (final table in _tables) {
        for (final row in data.tables[table]!) {
          await txn.insert(table, row);
        }
      }
    });
    if (data.pharmacyName != null || data.ownerName != null) {
      await Settings.save(
        data.pharmacyName ?? Settings.pharmacyName,
        data.ownerName ?? Settings.ownerName,
      );
    }
  }

  /// Keeps only known columns and coerces JSON values to the column
  /// types. A row without a valid id makes the whole file invalid.
  static Map<String, Object?> _cleanRow(
      String table, Map<String, Object?> raw) {
    final spec = _columns[table]!;
    final row = <String, Object?>{};
    for (final entry in spec.entries) {
      final value = raw[entry.key];
      switch (entry.value) {
        case 'int':
          if (value is num) {
            row[entry.key] = value.toInt();
          } else if (entry.key == 'id') {
            throw const BackupException(_invalidMsg);
          } else {
            row[entry.key] = 0;
          }
          break;
        case 'int?':
          row[entry.key] = value is num ? value.toInt() : null;
          break;
        case 'double':
          row[entry.key] = value is num ? value.toDouble() : 0.0;
          break;
        case 'text?':
          row[entry.key] = value is String ? value : null;
          break;
        default: // 'text'
          row[entry.key] = value is String ? value : '';
      }
    }
    return row;
  }
}
