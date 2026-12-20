import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/scan_history_entry.dart';
import '../models/trusted_recipient.dart';
import '../models/verification_result.dart';
import 'iban_validator.dart';
import 'recipient_matcher.dart';

class LocalDatabase {
  static const _dbName = 'rechnungs_check.db';
  static const _dbVersion = 3;

  static const _recipientsTable = 'trusted_recipients';
  static const _historyTable = 'scan_history';

  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_recipientsTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            normalized_name TEXT NOT NULL,
            iban TEXT NOT NULL UNIQUE,
            street TEXT NOT NULL,
            postal_code TEXT NOT NULL,
            city TEXT NOT NULL,
            country TEXT NOT NULL,
            bank_name TEXT NOT NULL,
            note TEXT NOT NULL,
            verified_at INTEGER NOT NULL,
            last_checked_at INTEGER NOT NULL,
            check_count INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await db.execute('''
          CREATE TABLE $_historyTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            recipient_name TEXT NOT NULL,
            iban TEXT NOT NULL,
            formatted_amount TEXT NOT NULL,
            status TEXT NOT NULL,
            scanned_at INTEGER NOT NULL,
            raw_payload TEXT NOT NULL DEFAULT '',
            confirmed_at INTEGER,
            reference TEXT NOT NULL DEFAULT '',
            message TEXT NOT NULL DEFAULT ''
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE $_historyTable ADD COLUMN raw_payload TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE $_historyTable ADD COLUMN confirmed_at INTEGER',
          );
          await db.execute(
            "ALTER TABLE $_historyTable ADD COLUMN reference TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE $_historyTable ADD COLUMN message TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
    return _db!;
  }

  Future<List<TrustedRecipient>> getAllRecipients() async {
    final db = await _getDb();
    final rows = await db.query(
      _recipientsTable,
      orderBy: 'LOWER(name) ASC',
    );
    return rows.map(TrustedRecipient.fromMap).toList();
  }

  Future<TrustedRecipient> saveRecipient(TrustedRecipient recipient) async {
    final db = await _getDb();
    final cleanIban = IbanValidator.normalize(recipient.iban);
    final normalized = recipient.copyWith(
      iban: cleanIban,
      normalizedName: RecipientMatcher.normalizeName(recipient.name),
    );

    final existing = await db.query(
      _recipientsTable,
      where: 'iban = ?',
      whereArgs: [cleanIban],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final current = TrustedRecipient.fromMap(existing.first);
      final updated = normalized.copyWith(
        id: current.id,
        verifiedAt: current.verifiedAt,
        checkCount: current.checkCount + 1,
      );
      await db.update(
        _recipientsTable,
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [current.id],
      );
      return updated;
    }

    final id = await db.insert(_recipientsTable, normalized.toMap());
    return normalized.copyWith(id: id);
  }

  Future<void> updateRecipient(TrustedRecipient recipient) async {
    if (recipient.id == null) return;
    final db = await _getDb();
    final updated = recipient.copyWith(
      iban: IbanValidator.normalize(recipient.iban),
      normalizedName: RecipientMatcher.normalizeName(recipient.name),
    );
    await db.update(
      _recipientsTable,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [recipient.id],
    );
  }

  Future<void> markRecipientChecked(int id) async {
    final db = await _getDb();
    await db.rawUpdate(
      '''
      UPDATE $_recipientsTable
      SET check_count = check_count + 1,
          last_checked_at = ?
      WHERE id = ?
      ''',
      [DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> deleteRecipient(int id) async {
    final db = await _getDb();
    await db.delete(
      _recipientsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<ScanHistoryEntry>> getRecentHistory({int limit = 200}) async {
    final db = await _getDb();
    final rows = await db.query(
      _historyTable,
      orderBy: 'scanned_at DESC',
      limit: limit,
    );
    return rows.map(ScanHistoryEntry.fromMap).toList();
  }

  Future<int> addHistoryEntry(ScanHistoryEntry entry) async {
    final db = await _getDb();
    return db.insert(_historyTable, entry.toMap());
  }

  Future<void> updateHistoryEntry(ScanHistoryEntry entry) async {
    if (entry.id == null) return;
    final db = await _getDb();
    await db.update(
      _historyTable,
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  Future<void> markHistoryEntryConfirmed(
    int id, {
    required VerificationStatus status,
    required DateTime confirmedAt,
  }) async {
    final db = await _getDb();
    await db.update(
      _historyTable,
      {
        'status': status.name,
        'confirmed_at': confirmedAt.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteHistoryEntry(int id) async {
    final db = await _getDb();
    await db.delete(
      _historyTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearHistory() async {
    final db = await _getDb();
    await db.delete(_historyTable);
  }
}
