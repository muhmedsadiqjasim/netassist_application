import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:netassist_application/models.dart';
import 'package:netassist_application/services/ssh_service.dart';

// SQLite helper for devices, command_rules, and history.
class DbHelper {
  static Database? _db;

  Future<Database> open({bool inMemory = false}) async {
    if (_db != null && _db!.isOpen) return _db!;
    sqfliteFfiInit();
    String dbPath = inMemoryDatabasePath;
    if (!inMemory) {
      String folder = join(Directory.current.path, '..', 'database');
      if (!Directory(folder).existsSync()) {
        folder = await databaseFactoryFfi.getDatabasesPath();
        await Directory(folder).create(recursive: true);
      }
      dbPath = join(folder, 'netassist_database.db');
    }
    _db = await databaseFactoryFfi.openDatabase(dbPath, options: OpenDatabaseOptions(version: 1, onCreate: _createTables));
    return _db!;
  }

  static Future<void> close() async {
    if (_db != null && _db!.isOpen) await _db!.close();
    _db = null;
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('CREATE TABLE IF NOT EXISTS devices (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, ip TEXT NOT NULL, role TEXT, username TEXT, password TEXT, status TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS command_rules (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, rule TEXT NOT NULL, UNIQUE(type, rule))');
    await db.execute('CREATE TABLE IF NOT EXISTS history (id INTEGER PRIMARY KEY AUTOINCREMENT, question TEXT, answer TEXT, commands TEXT, created_at TEXT)');

    await db.insert('devices', Device(name: 'ISP-R1', ip: '10.255.255.3', role: 'Main router').toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    for (String r in ['show', 'ping', 'traceroute', 'dir']) {
      await db.insert('command_rules', {'type': 'allowed', 'rule': r}, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (String r in ['conf', 'configure', 'reload', 'erase', 'write', 'copy', 'delete', 'debug', 'clear', 'shutdown', 'redirect', 'tee']) {
      await db.insert('command_rules', {'type': 'blocked', 'rule': r}, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<List<Device>> getDevices() async {
    Database db = await open();
    List<Map<String, dynamic>> rows = await db.query('devices', orderBy: 'name');
    List<Device> list = [];
    for (Map<String, dynamic> row in rows) { list.add(Device.fromMap(row)); }
    return list;
  }

  Future<void> saveDevice(Device d) async {
    Database db = await open();
    if (d.id == null) { d.id = await db.insert('devices', d.toMap()); } else { await db.update('devices', d.toMap(), where: 'id = ?', whereArgs: [d.id]); }
  }

  Future<void> deleteDevice(int id) async { Database db = await open(); await db.delete('devices', where: 'id = ?', whereArgs: [id]); }

  Future<List<Map<String, dynamic>>> getRules() async { Database db = await open(); return db.query('command_rules', orderBy: 'rule'); }

  Future<void> addRule(String type, String rule) async {
    Database db = await open();
    await db.insert('command_rules', {'type': type, 'rule': rule.trim().toLowerCase()}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> deleteRule(int id) async { Database db = await open(); await db.delete('command_rules', where: 'id = ?', whereArgs: [id]); }

  Future<CommandPolicy> loadPolicy() async { List<Map<String, dynamic>> rows = await getRules(); return CommandPolicy.fromRules(rows); }

  Future<void> addHistory(ChatItem item) async { Database db = await open(); item.id = await db.insert('history', item.toMap()); }

  Future<List<ChatItem>> getHistory() async {
    Database db = await open();
    List<Map<String, dynamic>> rows = await db.query('history', orderBy: 'id DESC');
    List<ChatItem> list = [];
    for (Map<String, dynamic> row in rows) { list.add(ChatItem.fromMap(row)); }
    return list;
  }

  Future<void> deleteHistory(int id) async { Database db = await open(); await db.delete('history', where: 'id = ?', whereArgs: [id]); }
}
