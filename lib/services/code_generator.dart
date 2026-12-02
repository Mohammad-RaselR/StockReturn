import 'package:sqflite/sqflite.dart';

class CodeGenerator {
  CodeGenerator._();

  static Future<String> nextCode(
    DatabaseExecutor db, {
    required String table,
    required String column,
    required String prefix,
  }) async {
    final res = await db.rawQuery(
      'SELECT COALESCE(MAX(id), 0) AS max_id FROM $table',
    );
    var seq = ((res.first['max_id'] as int?) ?? 0) + 1;
    while (true) {
      final candidate = '$prefix-${seq.toString().padLeft(4, '0')}';
      final existing = await db.query(
        table,
        columns: ['id'],
        where: '$column = ?',
        whereArgs: [candidate],
        limit: 1,
      );
      if (existing.isEmpty) return candidate;
      seq++;
    }
  }
}
