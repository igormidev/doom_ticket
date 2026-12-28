BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_account" ADD COLUMN "agentKey" text;
CREATE UNIQUE INDEX "dt_account__agentKey__unique_idx" ON "dt_account" USING btree ("agentKey");
--
-- ACTION CREATE TABLE
--
CREATE TABLE "dt_plan_outcome" (
    "id" bigserial PRIMARY KEY,
    "owner" bigint NOT NULL,
    "series" bigint NOT NULL,
    "day" text NOT NULL,
    "status" text NOT NULL,
    "endedAt" timestamp without time zone NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "dt_plan_occurrence_uidx" ON "dt_plan_outcome" USING btree ("series", "day");
CREATE INDEX "dt_plan_outcome_owner_idx" ON "dt_plan_outcome" USING btree ("owner", "day");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "dt_plan_series" (
    "id" bigserial PRIMARY KEY,
    "owner" bigint NOT NULL,
    "uid" text NOT NULL,
    "title" text NOT NULL,
    "description" text NOT NULL,
    "createdAt" timestamp without time zone NOT NULL,
    "firstDay" text NOT NULL,
    "mode" text NOT NULL,
    "weekdays" json NOT NULL,
    "monthDays" json NOT NULL,
    "dates" json NOT NULL,
    "carry" text NOT NULL,
    "dueDays" bigint,
    "dueTime" text,
    "stoppedAt" timestamp without time zone
);

-- Indexes
CREATE UNIQUE INDEX "dt_plan_series__uid__unique_idx" ON "dt_plan_series" USING btree ("uid");
CREATE INDEX "dt_plan_owner_day_idx" ON "dt_plan_series" USING btree ("owner", "firstDay");

--
-- ACTION ALTER TABLE
--
CREATE INDEX "dt_review_page_idx" ON "dt_review" USING btree ("owner", "status", "id");
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_task" ADD COLUMN "weekdayMask" bigint NOT NULL DEFAULT 127;
ALTER TABLE "dt_task" ADD COLUMN "quotaPeriod" text;
ALTER TABLE "dt_task" ADD COLUMN "quotaCount" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_task" ADD COLUMN "scheduleFrom" timestamp without time zone;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "dt_plan_outcome"
    ADD CONSTRAINT "dt_plan_outcome_fk_0"
    FOREIGN KEY("owner")
    REFERENCES "dt_account"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "dt_plan_outcome"
    ADD CONSTRAINT "dt_plan_outcome_fk_1"
    FOREIGN KEY("series")
    REFERENCES "dt_plan_series"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "dt_plan_series"
    ADD CONSTRAINT "dt_plan_series_fk_0"
    FOREIGN KEY("owner")
    REFERENCES "dt_account"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261228041759156-planner-habits', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261228041759156-planner-habits', "timestamp" = now();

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
