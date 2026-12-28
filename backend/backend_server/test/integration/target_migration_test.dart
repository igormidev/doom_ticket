import 'dart:io';

import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod(
    'Target and review history migration',
    (sessions, _) {
      test(
        'keeps limits, active visits and past review decisions intact',
        () async {
          final sql = await File(
            'migrations/20261228234943738-habit-target-review-history/migration.sql',
          ).readAsString();
          final upgrade = sql.substring(
            sql.indexOf('ALTER TABLE "'),
            sql.indexOf('-- MIGRATION VERSION'),
          );
          final db = sessions.build().db;
          await db.transaction((tx) async {
            await db.unsafeSimpleExecute('''
          CREATE TEMP TABLE dt_task (
            id bigint, "dailyLimit" bigint, "weeklyQuota" bigint, "verifiedMs" bigint
          ) ON COMMIT DROP;
          CREATE TEMP TABLE dt_review (
            id bigint, owner bigint, status text, "completedAt" timestamp
          ) ON COMMIT DROP;
          INSERT INTO dt_task VALUES (1, 3, 7, 0), (2, 5400, 1, 2700000);
          INSERT INTO dt_review VALUES (3, 1, 'approved', now()), (4, 1, 'error', NULL);
          $upgrade
        ''', transaction: tx);
            final tasks = await db.unsafeQuery('''
          SELECT id, "dailyLimit", "weeklyQuota", "verifiedMs", "dailyTarget"
          FROM dt_task ORDER BY id
        ''', transaction: tx);
            expect(tasks.map((r) => r.toList()), [
              [1, 3, 7, 0, null],
              [2, 5400, 1, 2700000, null],
            ]);
            final reviews = await db.unsafeQuery('''
          SELECT id, status, "completedAt" IS NOT NULL, "lastRunAt"
          FROM dt_review ORDER BY id
        ''', transaction: tx);
            expect(reviews.map((r) => r.toList()), [
              [3, 'approved', true, null],
              [4, 'error', false, null],
            ]);
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
