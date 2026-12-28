BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_plan_outcome" ADD COLUMN "reviewId" text;
ALTER TABLE "dt_plan_outcome" ADD COLUMN "minutes" bigint;
ALTER TABLE "dt_plan_outcome" ADD COLUMN "awardedSeconds" bigint NOT NULL DEFAULT 0;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_plan_series" ADD COLUMN "question" text;
ALTER TABLE "dt_plan_series" ADD COLUMN "rewardSeconds" bigint NOT NULL DEFAULT 300;
ALTER TABLE "dt_plan_series" ADD COLUMN "unitSeconds" bigint NOT NULL DEFAULT 0;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_review" ADD COLUMN "evidence" text;
ALTER TABLE "dt_review" ADD COLUMN "hasImage" boolean NOT NULL DEFAULT false;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_ticket" ADD COLUMN "taskTitle" text;

--
-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261228180958153-planner-rewards', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261228180958153-planner-rewards', "timestamp" = now();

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
