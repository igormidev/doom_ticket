BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_day_total" ADD COLUMN "completions" bigint NOT NULL DEFAULT 0;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_task" ADD COLUMN "dailyQuota" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_task" ADD COLUMN "weeklyQuota" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_task" ADD COLUMN "monthlyQuota" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_task" ADD COLUMN "legacyDayQuota" boolean NOT NULL DEFAULT false;

-- Preserve the selected legacy quota and its original day-based counting.
-- The ledger has no historical per-session breakdown for timed activities.
UPDATE "dt_task"
SET "weeklyQuota" = CASE WHEN "quotaPeriod" = 'month' THEN 0 ELSE "quotaCount" END,
    "monthlyQuota" = CASE WHEN "quotaPeriod" = 'month' THEN "quotaCount" ELSE 0 END,
    "legacyDayQuota" = "unitSeconds" > 0;

-- The old daily counter includes unapproved reviews. Those are still held
-- separately, so only the confirmed part belongs in the new progress field.
WITH held AS (
    SELECT "owner", "taskId", "day", SUM("reserved") AS reserved
    FROM "dt_review"
    WHERE "completedAt" IS NULL
    GROUP BY "owner", "taskId", "day"
), progress AS (
    SELECT d."id", t."unitSeconds", GREATEST(0, d."done" - COALESCE(h.reserved, 0)) AS earned
    FROM "dt_day_total" d
    JOIN "dt_task" t ON t."owner" = d."owner" AND t."uid" = d."taskId"
    LEFT JOIN held h ON h."owner" = d."owner" AND h."taskId" = d."taskId" AND h."day" = d."day"
    WHERE d."done" > 0
)
UPDATE "dt_day_total" d
SET "completions" = CASE WHEN p."unitSeconds" > 0 THEN LEAST(p.earned, 1) ELSE p.earned END
FROM progress p
WHERE p."id" = d."id";

--
-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261228133254387-habit-quotas', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261228133254387-habit-quotas', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20260924105232991', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260924105232991', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20260924105404509', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260924105404509', "timestamp" = now();


COMMIT;
