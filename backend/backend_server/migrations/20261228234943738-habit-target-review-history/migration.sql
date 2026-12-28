BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_review" ADD COLUMN "lastRunAt" timestamp without time zone;
CREATE INDEX "dt_review_history_idx" ON "dt_review" USING btree ("owner", "lastRunAt", "id");
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_task" ADD COLUMN "dailyTarget" bigint;

--
-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261228234943738-habit-target-review-history', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261228234943738-habit-target-review-history', "timestamp" = now();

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
