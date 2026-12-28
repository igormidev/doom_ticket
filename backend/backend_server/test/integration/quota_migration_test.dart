import 'dart:io';

import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Habit quota data migration', (sessions, _) {
    test(
      'upgrades old counters without changing tickets or counting unresolved holds',
      () async {
        // Exercise the actual migration against a temporary copy of the
        // previous columns, leaving the test database's registry untouched.
        final script = await File(
          'migrations/20261228133254387-habit-quotas/migration.sql',
        ).readAsString();
        final upgrade = script.substring(
          script.indexOf('ALTER TABLE "'),
          script.indexOf('-- MIGRATION VERSION'),
        );
        final db = sessions.build().db;
        await db.transaction((tx) async {
          await db.unsafeSimpleExecute('''
          CREATE TEMP TABLE "dt_task" (
            owner bigint, uid text, "quotaPeriod" text, "quotaCount" bigint, "unitSeconds" bigint
          ) ON COMMIT DROP;
          CREATE TEMP TABLE "dt_day_total" (
            id bigint, owner bigint, "taskId" text, day text, done bigint
          ) ON COMMIT DROP;
          CREATE TEMP TABLE "dt_review" (
            owner bigint, "taskId" text, day text, reserved bigint, "completedAt" timestamp
          ) ON COMMIT DROP;
          INSERT INTO "dt_task" VALUES
            (1,'photo','week',4,0),(1,'timed','month',7,60),(1,'old',NULL,0,0);
          INSERT INTO "dt_day_total" VALUES
            (1,1,'photo','2026-12-28',3),(2,1,'timed','2026-12-28',480),
            (3,1,'timed','2026-12-27',60),(4,1,'old','2026-12-28',2);
          INSERT INTO "dt_review" VALUES
            (1,'photo','2026-12-28',1,NULL),(1,'photo','2026-12-28',1,now()),
            (1,'timed','2026-12-28',120,NULL),(1,'timed','2026-12-27',60,NULL);
          $upgrade
        ''', transaction: tx);
          final rows = await db.unsafeQuery('''
          SELECT t."dailyQuota", t."weeklyQuota", t."monthlyQuota", t."legacyDayQuota",
                 d.done, d.completions
          FROM "dt_day_total" d JOIN "dt_task" t ON d."taskId" = t.uid ORDER BY d.id
        ''', transaction: tx);
          expect(rows.map((r) => r.toList()), [
            [0, 4, 0, false, 3, 2],
            [0, 0, 7, true, 480, 1],
            [0, 0, 7, true, 60, 0],
            [0, 0, 0, false, 2, 2],
          ]);
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
