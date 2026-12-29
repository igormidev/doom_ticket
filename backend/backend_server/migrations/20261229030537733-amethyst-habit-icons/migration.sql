BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_account" ADD COLUMN "bonusDay" text;
ALTER TABLE "dt_account" ADD COLUMN "bonusPrevious" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_account" ADD COLUMN "bonusEarned" bigint NOT NULL DEFAULT 0;
--
-- ACTION CREATE TABLE
--
CREATE TABLE "dt_amethyst_day" (
    "id" bigserial PRIMARY KEY,
    "task" bigint NOT NULL,
    "day" text NOT NULL,
    "dailyTarget" bigint,
    "dailyLimit" bigint NOT NULL,
    "prior" bigint NOT NULL,
    "outcome" text NOT NULL,
    "gross" bigint NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "dt_amethyst_day_unique" ON "dt_amethyst_day" USING btree ("task", "day");

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_task" ADD COLUMN "icon" text;
ALTER TABLE "dt_task" ADD COLUMN "streakPercent" bigint NOT NULL DEFAULT 0;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_ticket" ADD COLUMN "bonusCentiseconds" bigint;
ALTER TABLE "dt_ticket" ADD COLUMN "bonusCredits" json;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "dt_amethyst_day"
    ADD CONSTRAINT "dt_amethyst_day_fk_0"
    FOREIGN KEY("task")
    REFERENCES "dt_task"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261229030537733-amethyst-habit-icons', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261229030537733-amethyst-habit-icons', "timestamp" = now();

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
