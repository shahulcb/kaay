import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'notifications.dart';
import 'reminders.dart';
import 'vehicle.dart';

class Store extends ChangeNotifier {
  late final Database _db;
  late final SharedPreferences _prefs;
  List<Account> accounts = [];
  List<Emi> emis = [];
  List<Loan> loans = [];
  List<Vehicle> vehicles = [];

  /// Days between prompts to update the odometer; 0 turns them off.
  int odometerDays = 14;

  Set<int> daysBefore = {3, 1, 0};
  int hour = 9;
  int minute = 0;
  bool appLock = false;

  Future<void> open() async {
    _prefs = await SharedPreferences.getInstance();
    daysBefore =
        _prefs.getStringList('daysBefore')?.map(int.parse).toSet() ??
        daysBefore;
    hour = _prefs.getInt('hour') ?? hour;
    minute = _prefs.getInt('minute') ?? minute;
    appLock = _prefs.getBool('appLock') ?? false;
    odometerDays = _prefs.getInt('odometerDays') ?? odometerDays;
    _db = await openDatabase(
      p.join(await getDatabasesPath(), 'emi.db'),
      version: 3,
      onUpgrade: (db, from, _) async {
        if (from < 2) await db.execute(_loansTable);
        if (from < 3) await db.execute(_vehiclesTable);
      },
      onCreate: (db, _) async {
        await db.execute(_loansTable);
        await db.execute(_vehiclesTable);
        await db.execute(
          'CREATE TABLE accounts(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'bank TEXT NOT NULL, nickname TEXT NOT NULL, last4 TEXT NOT NULL, balance INTEGER)',
        );
        await db.execute(
          'CREATE TABLE emis(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'name TEXT NOT NULL, lender TEXT NOT NULL, amount INTEGER NOT NULL, '
          'dueDay INTEGER NOT NULL, totalMonths INTEGER NOT NULL, paidBefore INTEGER NOT NULL, '
          'firstMonth TEXT NOT NULL, accountId INTEGER, payments TEXT NOT NULL)',
        );
      },
    );
    await _load();
  }

  static const _loansTable =
      'CREATE TABLE loans(id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'person TEXT NOT NULL, lent INTEGER NOT NULL, amount INTEGER NOT NULL, '
      'date TEXT NOT NULL, dueDate TEXT, note TEXT NOT NULL, '
      'repayments TEXT NOT NULL)';

  static const _vehiclesTable =
      'CREATE TABLE vehicles(id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'name TEXT NOT NULL, type TEXT NOT NULL, regNo TEXT NOT NULL, '
      'model TEXT NOT NULL, fuel TEXT NOT NULL, purchased TEXT, '
      'dailyKm INTEGER NOT NULL, readings TEXT NOT NULL, items TEXT NOT NULL, '
      'logs TEXT NOT NULL)';

  Future<void> _load() async {
    vehicles = (await _db.query(
      'vehicles',
      orderBy: 'name',
    )).map(Vehicle.fromMap).toList();
    loans = (await _db.query(
      'loans',
      orderBy: 'date DESC',
    )).map(Loan.fromMap).toList();
    accounts = (await _db.query(
      'accounts',
      orderBy: 'bank',
    )).map(Account.fromMap).toList();
    emis = (await _db.query('emis')).map(Emi.fromMap).toList()
      // Soonest due first, closed ones last.
      ..sort(
        (a, b) => (a.nextDue ?? DateTime(9999)).compareTo(
          b.nextDue ?? DateTime(9999),
        ),
      );
  }

  Future<void> _changed() async {
    await _load();
    notifyListeners();
    await reschedule();
  }

  Future<void> reschedule() async {
    try {
      await Notifications.replaceAll(
        buildReminders(
          emis: emis,
          loans: loans,
          accounts: accounts,
          vehicles: vehicles,
          odometerDays: odometerDays,
          daysBefore: daysBefore,
          hour: hour,
          minute: minute,
          now: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('Could not schedule reminders: $e');
    }
  }

  Account? account(int? id) => accounts.where((a) => a.id == id).firstOrNull;
  Emi? emi(int id) => emis.where((e) => e.id == id).firstOrNull;

  Future<void> saveAccount(Account a) async {
    await _db.insert(
      'accounts',
      a.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _changed();
  }

  Future<void> deleteAccount(int id) async {
    await _db.transaction((t) async {
      await t.update(
        'emis',
        {'accountId': null},
        where: 'accountId = ?',
        whereArgs: [id],
      );
      await t.delete('accounts', where: 'id = ?', whereArgs: [id]);
    });
    await _changed();
  }

  Future<void> saveEmi(Emi e) async {
    await _db.insert(
      'emis',
      e.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _changed();
  }

  Future<void> deleteEmi(int id) async {
    await _db.delete('emis', where: 'id = ?', whereArgs: [id]);
    await _changed();
  }

  Future<void> markPaid(Emi e) =>
      saveEmi(e.withPayments([...e.payments, DateTime.now()]));

  Future<void> undoPaid(Emi e) =>
      saveEmi(e.withPayments(e.payments.sublist(0, e.payments.length - 1)));

  Loan? loan(int id) => loans.where((l) => l.id == id).firstOrNull;

  Future<void> saveLoan(Loan l) async {
    await _db.insert(
      'loans',
      l.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _changed();
  }

  Future<void> deleteLoan(int id) async {
    await _db.delete('loans', where: 'id = ?', whereArgs: [id]);
    await _changed();
  }

  Vehicle? vehicle(int id) => vehicles.where((v) => v.id == id).firstOrNull;

  /// Returns the vehicle's id.
  Future<int> saveVehicle(Vehicle v) async {
    final id = await _db.insert(
      'vehicles',
      v.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _changed();
    return id;
  }

  Future<void> deleteVehicle(int id) async {
    await _db.delete('vehicles', where: 'id = ?', whereArgs: [id]);
    await _changed();
  }

  Future<void> setOdometerDays(int days) async {
    odometerDays = days;
    await _prefs.setInt('odometerDays', days);
    notifyListeners();
    await reschedule();
  }

  Future<void> setReminderSettings({Set<int>? days, int? h, int? m}) async {
    daysBefore = days ?? daysBefore;
    hour = h ?? hour;
    minute = m ?? minute;
    await _prefs.setStringList('daysBefore', [
      for (final d in daysBefore) '$d',
    ]);
    await _prefs.setInt('hour', hour);
    await _prefs.setInt('minute', minute);
    notifyListeners();
    await reschedule();
  }

  Future<void> setAppLock(bool v) async {
    appLock = v;
    await _prefs.setBool('appLock', v);
    notifyListeners();
  }

  String exportJson() => jsonEncode({
    'version': 3,
    'vehicles': [for (final v in vehicles) v.toMap()],
    'loans': [for (final l in loans) l.toMap()],
    'accounts': [for (final a in accounts) a.toMap()],
    'emis': [for (final e in emis) e.toMap()],
  });

  /// Replaces all data. Throws before touching anything if the file is invalid.
  Future<void> importJson(String source) async {
    final data = jsonDecode(source) as Map<String, dynamic>;
    if (!const [1, 2, 3].contains(data['version'])) {
      throw const FormatException('Not an EMI backup');
    }
    final a = [
      for (final m in data['accounts'] as List)
        Account.fromMap(Map.from(m as Map)),
    ];
    final e = [
      for (final m in data['emis'] as List) Emi.fromMap(Map.from(m as Map)),
    ];
    // Version 1 backups have no loans.
    final l = [
      for (final m in (data['loans'] ?? const []) as List)
        Loan.fromMap(Map.from(m as Map)),
    ];
    // Versions before 3 have no vehicles.
    final v = [
      for (final m in (data['vehicles'] ?? const []) as List)
        Vehicle.fromMap(Map.from(m as Map)),
    ];
    await _db.transaction((t) async {
      await t.delete('vehicles');
      for (final x in v) {
        await t.insert('vehicles', x.toMap());
      }
      await t.delete('loans');
      for (final x in l) {
        await t.insert('loans', x.toMap());
      }
      await t.delete('accounts');
      await t.delete('emis');
      for (final x in a) {
        await t.insert('accounts', x.toMap());
      }
      for (final x in e) {
        await t.insert('emis', x.toMap());
      }
    });
    await _changed();
  }
}

final store = Store();
