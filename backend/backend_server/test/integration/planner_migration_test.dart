import 'dart:io';

import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Planner reward migration', (sessions, _) {
    test(
      'preserves old IDs and outcomes, assigning 5 min without a retroactive payout',
      () async {
        final sql = await File(
          'migrations/20261228180958153-planner-rewards/migration.sql',
        ).readAsString();
        final upgrade = sql.substring(
          sql.indexOf('ALTER TABLE "'),
          sql.indexOf('-- MIGRATION VERSION'),
        );
        final db = sessions.build().db;
        await db.transaction((tx) async {
          await db.unsafeSimpleExecute('''
          CREATE TEMP TABLE dt_plan_series (id bigint, title text) ON COMMIT DROP;
          CREATE TEMP TABLE dt_plan_outcome (series bigint, status text) ON COMMIT DROP;
          CREATE TEMP TABLE dt_review (kind text) ON COMMIT DROP;
          CREATE TEMP TABLE dt_ticket ("taskId" text) ON COMMIT DROP;
          INSERT INTO dt_plan_series VALUES (13,'Pending'), (17,'Done');
          INSERT INTO dt_plan_outcome VALUES (17,'completed');
          $upgrade
        ''', transaction: tx);
          final rows = await db.unsafeQuery('''
          SELECT id, title, "rewardSeconds", "unitSeconds", status, "awardedSeconds"
          FROM dt_plan_series LEFT JOIN dt_plan_outcome ON series = id ORDER BY id
        ''', transaction: tx);
          expect(rows.map((r) => r.toList()), [
            [13, 'Pending', 300, 0, null, null],
            [17, 'Done', 300, 0, 'completed', 0],
          ]);
          expect(
            await db.unsafeQuery('SELECT * FROM dt_ticket', transaction: tx),
            isEmpty,
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
