import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as ffi;
import 'package:treenipaivakirja/sql_db.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('sql_db_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('Tuodun tiedoston skeemaan ei luoteta: trusted_schema on pois, ja tavallinen luku toimii', () async {
    final path = '${dir.path}/tuonti.fitnotes';
    final raw = ffi.sqlite3.open(path);
    raw.execute(
      'CREATE TABLE t(x INTEGER); INSERT INTO t VALUES (1), (2); CREATE VIEW v AS SELECT x * 10 AS y FROM t;',
    );
    raw.close();

    for (final readOnly in [true, false]) {
      final db = await openSqlDb(path, readOnly: readOnly);
      expect((await db.select('PRAGMA trusted_schema')).single.values.single, 0, reason: 'readOnly=$readOnly');
      expect([for (final r in await db.select('SELECT y FROM v ORDER BY y')) r['y']], [10, 20]);
      await db.close();
    }
  });
}
