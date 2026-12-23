import 'dart:convert';

import 'package:sqflite/sqflite.dart';

typedef Row = Map<String, dynamic>;

class LocalStore {
  late final Database db;
  Future<void> open(String path) async {
    db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE items (kind TEXT, id TEXT, value TEXT NOT NULL, PRIMARY KEY(kind,id))',
        );
      },
    );
  }

  Future<Map<String, Row>> read(String kind) async => {
    for (final row in await db.query(
      'items',
      where: 'kind=?',
      whereArgs: [kind],
    ))
      row['id'] as String: jsonDecode(row['value'] as String) as Row,
  };
  Future<void> put(String kind, String id, Row value) async {
    await db.insert('items', {
      'kind': kind,
      'id': id,
      'value': jsonEncode(value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String kind, [String? id]) async {
    await db.delete(
      'items',
      where: id == null ? 'kind=?' : 'kind=? AND id=?',
      whereArgs: [kind, ?id],
    );
  }
}
