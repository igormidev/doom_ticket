BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_account" ADD COLUMN "game" text;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_amethyst_day" ADD COLUMN "priorShields" bigint NOT NULL DEFAULT 0;
ALTER TABLE "dt_amethyst_day" ADD COLUMN "multiplier" bigint NOT NULL DEFAULT 1;
ALTER TABLE "dt_amethyst_day" ADD COLUMN "targetDone" boolean;
ALTER TABLE "dt_amethyst_day" ADD COLUMN "limitDone" boolean;
--
-- ACTION CREATE TABLE
--
CREATE TABLE "dt_chest_grant" (
    "id" bigserial PRIMARY KEY,
    "owner" bigint NOT NULL,
    "key" text NOT NULL,
    "source" text NOT NULL,
    "target" bigint NOT NULL,
    "habitId" text,
    "day" text,
    "openedAt" timestamp without time zone,
    "item" text
);

-- Indexes
CREATE UNIQUE INDEX "dt_grant_owner_key" ON "dt_chest_grant" USING btree ("owner", "key");
CREATE INDEX "dt_grant_pending" ON "dt_chest_grant" USING btree ("owner", "openedAt");

--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_task" ADD COLUMN "shields" bigint NOT NULL DEFAULT 0;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "dt_ticket" ADD COLUMN "validUntil" timestamp without time zone;
ALTER TABLE "dt_ticket" ADD COLUMN "consumedAt" timestamp without time zone;
ALTER TABLE "dt_ticket" ADD COLUMN "paused" boolean NOT NULL DEFAULT false;
--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "dt_chest_grant"
    ADD CONSTRAINT "dt_chest_grant_fk_0"
    FOREIGN KEY("owner")
    REFERENCES "dt_account"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- Existing balances get the full window, including old unspent rewards.
UPDATE "dt_ticket" SET "validUntil" = (CURRENT_TIMESTAMP AT TIME ZONE 'UTC') + INTERVAL '48 hours'
WHERE "usedAt" IS NULL AND "bonusCentiseconds" IS NULL;

-- MIGRATION VERSION FOR backend
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('backend', '20261230003100443-rewards', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261230003100443-rewards', "timestamp" = now();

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
