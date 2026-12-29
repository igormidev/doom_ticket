import 'dart:io';

import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Amethyst migration', (sessions, _) {
    test('upgrades populated ledgers without rewriting rewards', () async {
      final sql = await File(
        'migrations/20261229030537733-amethyst-habit-icons/migration.sql',
      ).readAsString();
      // Isolate both the new table and the existing rows on this connection.
      final upgrade = sql
          .substring(
            sql.indexOf('ALTER TABLE "'),
            sql.indexOf('-- MIGRATION VERSION'),
          )
          .replaceFirst(
            'CREATE TABLE "dt_amethyst_day"',
            'CREATE TEMP TABLE "dt_amethyst_day"',
          )
          .replaceFirst(');\n\n-- Indexes', ') ON COMMIT DROP;\n\n-- Indexes');
      final db = sessions.build().db;
      await db.transaction((tx) async {
        await db.unsafeSimpleExecute('''
          CREATE TEMP TABLE dt_account (id bigint PRIMARY KEY) ON COMMIT DROP;
          CREATE TEMP TABLE dt_task (id bigint PRIMARY KEY, "dailyTarget" bigint) ON COMMIT DROP;
          CREATE TEMP TABLE dt_ticket (id bigint PRIMARY KEY, seconds bigint, "usedAt" timestamp) ON COMMIT DROP;
          INSERT INTO dt_account VALUES (1);
          INSERT INTO dt_task VALUES (2, 3);
          INSERT INTO dt_ticket VALUES (3, 180, now()), (4, 300, NULL);
          $upgrade
        ''', transaction: tx);
        final result = await db.unsafeQuery('''
          SELECT "bonusDay", "bonusPrevious", "bonusEarned", "dailyTarget", "streakPercent", icon,
                 seconds, "usedAt" IS NOT NULL, "bonusCentiseconds", "bonusCredits"
          FROM dt_account, dt_task, dt_ticket ORDER BY dt_ticket.id
        ''', transaction: tx);
        expect(result.map((row) => row.toList()), [
          [null, 0, 0, 3, 0, null, 180, true, null, null],
          [null, 0, 0, 3, 0, null, 300, false, null, null],
        ]);
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
