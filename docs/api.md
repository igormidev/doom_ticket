# Doom Ticket HTTP v1

See [Planner, habits and personal MCP integration](planner.md) for calendar tasks, recurrence, habit targets, the scoped agent key and JSON examples. The legacy wire model named `Task` in this document represents a **habit**. The calendar uses a separate series and occurrence model.

Serverpod web listener, local base `http://127.0.0.1:8082`. Use HTTPS outside local development. Send JSON objects via **POST /v1/{action}**. Dates are UTC ISO 8601 strings, durations are integer seconds. Errors have non-2xx status and `{"error":"machine_code"}`. A trailing `?` below means optional or null. Every native device request includes `platform` (`mac` or `ios`) in the body, and `Authorization: Bearer <token>` except register and login. Store the issued device token in Keychain. A token is scoped to the registered platform.

| Action | Input besides platform | Response |
| --- | --- | --- |
| register | email, password, timezone (IANA, e.g. America/Sao_Paulo) | {token,email} |
| login | email, password | {token,email} |
| logout | — | {} revokes this device's session |
| delete | confirm: true | {} removes account, devices, media and history |
| state | reviewPreview? | Snapshot. Mac requests record the heartbeat. Set reviewPreview to true for the first five pending/running reviews and pendingCount |
| wallet | — | Wallet first. Partial snapshot with tickets and balance |
| habitState | — | Habit snapshot with review preview, without settings or analytics |
| analytics | — | {now,events} |
| preferences | — | {now,email,apiId,agentKey} |
| game | visit? (false for passive polling) | By default records the visit and returns objectives, outstanding chests, effects and inventory |
| gameEvent | insights? (true), blocked? (number of apps) | Updates native app milestones and returns game state |
| seenItems | version | Acknowledges only the inventory version seen on screen |
| prepareChest | id, requestId | Read the private draw as `{item}` without spending the chest or changing inventory. Use the same body and device for `openChest` |
| openChest | id, requestId | Game state plus item. Retries with the same UUID return the same award |
| modifier | item, ticketIds?, habitIds?, expectedCentiseconds?, requestId | Snapshot after consuming one owned item |
| forge | ticketIds, expectedSeconds, requestId | Snapshot with the resulting ticket |
| pauseBonus | ticketId, requestId | Snapshot after ending the active bonus on this platform and returning its remaining time |
| reviewPage | page, pageSize, section? | {reviews, total} with a zero-based page index. Use queue for running and pending jobs, history for recent outcomes, or omit section for the combined list |
| reviewPhoto | reviewId, thumbnail (boolean) | {image} containing a base64 JPEG. Use true for a thumbnail up to 192 pixels on the longest edge or false for the original upload |
| rotateAgentKey | confirm: true, requestId | Snapshot with a fresh agentKey. Immediately invalidates the previous agent key |
| habitCheck | taskId, seconds?, requestId | Snapshot after manually logging an API habit |
| create | Task fields below except generated fields | Snapshot |
| editTask | taskId, at least one change from the list below | Snapshot. Applies immediately |
| reward | taskId, rewardSeconds, unitSeconds?, dailyLimit? | Snapshot. Only higher earning rates wait 24 hours |
| deleteTask | taskId, confirm: true | Snapshot without the task. Earned tickets remain usable |
| cancel | taskId | Snapshot |
| apps | taskId, apps: [String] | Snapshot. Replaces only this platform's IDs |
| use | ticketId, target?, expectedSeconds? | Snapshot. One active ticket per platform |
| activity | ticketId, targets: {hostOrBundleID: cumulativeSeconds} | Snapshot |
| usage | taskId, day (YYYY-MM-DD), seconds (cumulative per platform and task) | Snapshot |
| place | taskId, action: check/start/tick/stop, latitude, longitude | Snapshot |
| photo | taskId, image (JPEG, base64, up to 1 MiB decoded) | Snapshot |
| video | taskId, seconds (recording duration) | {reviewId,lease,title,description,question}, Mac only, local frames only |
| claim | reviewId?, selected?, planner?, plannerOnly? | {reviewId,taskId,image?,lease,title,description,question,kind?,seconds?,evidence?} or {} if idle, Mac only |
| result | reviewId, lease, status: approved/rejected/error, message, logPath?, model?, reviewPreview? | Snapshot, Mac only |

Calendar tasks use [plannerCreate and plannerSet](planner.md). For a planner review or ticket, `taskId` is the occurrence ID. The review carries `title` and the ticket carries `taskTitle`. The Mac snapshot reports queued task proofs in `pendingPlans`. For `claim`, send `planner: true` to include them and add `plannerOnly: true` to exclude habit photos. Older workers receive only habit photos. Only the Mac session holding a current review lease can post its `result`. An agent can [inspect and resolve](#agent-review-queue) a waiting proof independently of the Mac. A technical error keeps the proof for retry. Approval and rejection remove it.

On Mac, send `selected: true` with `reviewId` to claim just that pending job. A stale ID returns an empty object and another active claim returns `409 review_busy`. Passing a review ID without `selected` retries a technical error. Omitting both follows arrival order. The history section reports the last attempt as `completedAt` even for retryable errors. These retain their evidence until a final decision. The Mac grid requests 12 items per page and downsamples the compressed originals to 720 pixels in memory. Pass `reviewPreview: true` to `result` for a compact snapshot.

Sign up once with an email address and a password of 8–256 characters without leading or trailing whitespace. Use the same credentials on Mac and iPhone. The email is a case-insensitive login identifier. No message is sent and mailbox ownership is unverified. There is no email-based recovery. Serverpod EmailIdp manages password hashing and login throttling. Serverpod server-side sessions expire after 90 days of inactivity.

Include `requestId` (a fresh UUID for each logical mutation, reused for retries) on create, editTask, deleteTask, reward, cancel, apps, use, place and photo to protect against a lost response. Usage and activity reports are monotonic totals. Send both yesterday and today in the account time zone on refresh. Activity seconds are per target since ticket redemption. Usage credit is pooled across platforms. For place sessions send fresh fixes at least once a minute, including one at departure. Stop or an out-of-range tick settles the last verified interval. Stale gaps over two minutes get no credit.

## Wallet and rewards

Use the device session for these endpoints. Load the wallet before habits, planner and rewards, then fetch analytics and preferences. Merge partial responses only for the same session. A partial snapshot omits data or uses empty placeholders outside its section. The full state endpoint remains available.

An ordinary ticket is redeemable until its exclusive UTC `validUntil`. The 48-hour default applies to new grants and starts at migration time for existing unused ordinary grants. An active session uses `expiresAt`. Amethyst has no redemption deadline. A pause refunds remaining whole centiseconds on the server clock and ends the session. The 20-second UI cutoff is independent of the API. A late request returns `timer_ended`.

Forge requires at least two distinct unspent ordinary tickets. The server checks `expectedSeconds` after applying fees by nearest metal (15, 30, 60, 90 or 180 seconds, retaining at least one second per ticket). Gold waives fees and legendary adds them. The new remaining lifetime is 1.2 times the mean of the remaining lifetimes weighted by original seconds. Transfers preserve historical earnings without counting a second grant.

When the opening animation starts, call `prepareChest` for the chosen grant. The server assigns the item when issuing the grant, including a one-time backfill of old pending grants during game sync. Start `openChest` immediately after receiving the draw. The animation can show that item before the second response. Only the confirmed game and wallet can authorize spending. Both calls recover the same item from the opening receipt on retry. Another device claiming the grant first produces `409 chest_unavailable`. Older clients can still use `openChest` alone.

For each chest, forge, pause or modifier operation, send a fresh UUID in `requestId` and reuse it for network retries. The server serializes changes per owner. Chest IDs are opaque. Use the version returned by the game when acknowledging new items. A stale version cannot clear later awards. The [reward tables](../backend/backend_server/lib/src/rewards.dart) define 26 possible drops and 90 permanent milestones. Ticket drops go directly to the wallet. Modifiers consume inventory only after successful validation. Multiplying the current balance requires its exact `expectedCentiseconds`. Supply ticket IDs for conversion and extensions, or habit IDs for boosts and targeted shields.

An active visit selects three missions and earns a free chest for the account's civil day. The selection survives opening the free chest. A later approval or a log after the last visit can still complete a mission. Settlement freezes the goal, ticket budget and effective daily quota. Passive Screen Time reports on days blocked by a prior weekly or monthly quota do not earn a chest.

Use `game.day` for current daily objectives. The `chests` list retains older grants. Keep earlier daily goals and limits in Pending rewards. The `claimedHabits` map lists the confirmed `goal` and `limit` sources for each habit on this day. Local progress alone cannot confirm collection. Acknowledge inventory only while its grid is visible in the active window. Silver shields and three-ticket extensions require exactly three distinct targets.

Apply the migrations in registry order before releasing the clients. The `rewards` migration adds the reward ledger and starts the 48-hour grace period. The `daily-missions` and `frozen-limits` migrations preserve the daily selection and effective thresholds for late approvals. The `modifier-history` migration adds nullable fields to existing receipts and indexes them by account and day. A successful activation records its item, time, local day and applicable targets in the consumption transaction. A current-balance multiplier also records its starting balance. A retry reuses the original receipt. The receipt ID orders activations across devices under the account lock.

## Mac browser wallet

After pairing, the [Guard agent](mac.md#usar-um-bilhete-no-helium) uses the signed-in Mac session for `state` and `use` with `platform: "mac"`. Only the native agent handles the bearer token and ticket IDs. It verifies the balance before redemption, sends the configured domain as `target`, supplies `expectedSeconds` for bonus time and reuses the request ID after a transport interruption. The server enforces a single active ticket on the Mac.

The local HTML page reads `wallet.json` from its per-site loopback URL. A click on **Rasgar** sends a same-origin, bodyless POST to the adjacent `redeem` path with the selected duration and wallet revision. A refresh, a preview or a repeated request with an old revision cannot spend another ticket. These paths belong to the local agent and are separate from the public API.

## Response shapes

```text
Snapshot {
  userId, email, apiId, timezone, now, desktopAt?, agentReviewerAt?,
  bonus: {day, previousCentiseconds, earnedCentiseconds, balanceCentiseconds},
  agentKey: UUID, pendingCount: int, pendingPlans?: int, tasks: [Task], tickets: [Ticket], reviews: [Review], events: [Event]
}

Task {
  id, title, description, kind: "api"|"photo"|"video"|"place"|"usage",
  rewardSeconds, unitSeconds, dailyLimit, goalSeconds, question,
  latitude?, longitude?, radius?, apps: {mac: [String], ios: [String]},
  icon: String?, shields: Int, streakPercent: Int, streakDays: Int, dailyTarget: Int?, dailyTargetProgress: Int, dailyTargetReached: Bool,
  weekdays: [Int], dailyQuota, weeklyQuota, monthlyQuota, dailyDone, weeklyDone, monthlyDone,
  quotaUnit: "completion"|"day", canRecord, remaining, availableToday, carried, quotaRest: Bool,
  quota, period: "week"|"month", periodDone,
  done, pending?: {rewardSeconds, unitSeconds, at}, startedAt?, progressSeconds,
  createdDay, historyDay, hasHistory: Bool, history: [HabitDay]
}

HabitDay {
  day, completions, done, progressSeconds, started: Bool
}

Ticket {
  id, taskId, taskTitle?, seconds, earnedAt, platform: "mac"|"ios"|"api"|"amethyst",
  isAmethyst: Bool, centiseconds?: Int, paused?: Bool, validUntil?,
  usedAt?, expiresAt?, usedOn?: "mac"|"ios", target?, targets: {String:Int}
}

Review {
  id, taskId, kind: "photo"|"video"|"planner", title?, hasImage, createdAt, platform, seconds,
  status: "pending"|"running"|"approved"|"rejected"|"error",
  message, logPath?, model?, completedAt?
}

Event {
  id, taskId, ticketId, at, platform, kind: "earned"|"used", seconds, target?
}
```

## Bonus time and habit icons

`state` and `habitsList` return a read-only `bonus` summary. `day` is the account's local date. The other fields are integer hundredths of a second. The opening balance plus credits may exceed the current balance after a redemption. Present the daily summary once per account and local day on each device.

The first wallet or habit sync of the day settles prior days from 2026-12-28 onward for existing habits. For each scheduled habit, reaching its target (or, without a target, the smaller positive threshold among the daily reward allowance and the fixed habit’s recording limit) increases `streakPercent` by one, capped at 21. A partial practice preserves the rate. Missing an eligible day consumes one shield if available and otherwise resets the rate. Boosts can raise it above 21. `streakDays` counts settled full days since the last unshielded miss, independent of boosts and the percentage cap. Rest days and exhausted prior period quotas are neutral. The server multiplies each habit's gross earned seconds, including spent tickets, by its updated percentage to obtain centiseconds. Planner rewards and bonus credits are excluded.

Approving a photo or a video after midnight applies the work to the original review day. Settlement restores that day's opening streak and shields, evaluates the frozen thresholds and replays later days and modifier uses in order. A shield saved by the correction can protect a later absence. A subsequent unprotected miss still resets the streak. The wallet receives only the additional credit, including the effect of applicable multipliers. Replaying a crossing keeps an existing chest in that streak cycle, even if it was already opened. The server never spends the item again. If a shield moves to an earlier absence, provisional credits can exceed the recalculated bonus. In this case the wallet retains the issued amount and offsets the difference against future credits for the same habit. Other habits and redeemed tickets are unaffected.

On the first sync after this upgrade the server checks for stale settlements with approved reviews. For older activations it can preserve the net changes in points and shields between successive daily records and the stored next-day multiplier. The old records cannot reconstruct the order or starting balances of past current-balance multipliers.

At most one unspent ticket has `isAmethyst: true`. It has `taskId` and `platform` equal to `amethyst`, with exact `centiseconds` and whole `seconds`. Its credits accumulate beyond the ordinary ticket cap. Except for a paused balance with at least one whole second, the server rejects redemption below 6000 centiseconds with HTTP 409 `bonus_minimum`. Include the displayed whole seconds as `expectedSeconds` when calling `use`. A stale amount returns HTTP 409 `bonus_changed`. Refresh and reselect. Unused fractional seconds remain in the wallet. Each earned event reflects the newly available whole seconds.

Habit `create`, `editTask`, `habitCreate` and `habitUpdate` accept an optional `icon` string from [the catalog](../mcp/habit-icons.json). Omit to keep the existing icon or default to the verification method. Send an empty string to reset. Unknown IDs cause `invalid_icon`. Regenerate both platform indexes with `node scripts/generate-icons.mjs` after editing the catalog.

## Habit history in native snapshots

Each habit includes a sparse, ascending `history` of up to 30 calendar days ending on `historyDay`. Dates use YYYY-MM-DD in the account timezone. Fill missing days with zero starting at the later of `createdDay` and the beginning of the window. Show the seven-day summary when `hasHistory` is true, even if the last record predates the window. Agent endpoints omit this history.

Each entry counts confirmed `completions` in the habit's quota unit. Its `done` counts settled tickets or earned seconds, excluding pending reviews. `progressSeconds` measures activity, including verified time in an open visit. `started` allows the first dot to light up before any reward. Older manual duration entries and visits may have a reward but no saved elapsed time. In that case the app displays earned time.

## Habit schedules and rewards

Use `dailyTarget` for an optional daily goal in `create`, `editTask`, `habitCreate` and `habitUpdate`. Fixed habits accept 1–100 confirmed completions. Timed habits accept 1–86400 seconds **of activity**. Omit the field to keep an existing goal or send zero or null to clear it. Changes take effect immediately, even during a visit. Existing habits keep their previous behavior until given a target.

Snapshots, agent habit summaries and `habitLog` include `dailyTargetProgress` in the same units even without a goal. Progress resets at local midnight, excludes unconfirmed reviews and includes verified time from open visits. `dailyTargetReached` is true only with an explicit goal at or below that progress. The app can group the habit with completed items while `habitsToday` still includes it. Consult `canRecord` for further entries. The goal changes neither quotas nor reward budgets.

`create` and `editTask` accept unique ISO `weekdays` (Monday 1 through Sunday 7), `dailyQuota` (0–100), `weeklyQuota` (0–700) and `monthlyQuota` (0–3100). For timed app usage (`kind = usage`, `unitSeconds > 0`), the maxima are 1, 7 and 31 days respectively. All three quotas apply together. Zero disables the corresponding quota. Days begin at midnight, weeks on Monday and months on the first, in the account timezone. A missed weekday carries forward until the next occurrence without stacking. `carried` identifies that case.

- `dailyDone`, `weeklyDone` and `monthlyDone` count confirmed practices, including unpaid ones. A pending review reserves capacity until resolved. One practice can generate several tickets.
- `quotaUnit` is normally `completion`. Timed app usage and existing timed habits with legacy day quotas use `day` to count credited days. They can keep earning on an already counted day up to the daily budget. Updating a legacy habit's quotas adopts the current counting rule for its kind.
- `availableToday` controls visibility in today's list. Reaching any quota hides the habit. Check `canRecord` for recording eligibility. A visible habit can have no capacity left, and a day-based habit can still accrue time on its last eligible day.
- `quotaRest` distinguishes a weekly or monthly quota already filled on earlier days from the day that fills its last slot. The latter still counts. Rest days preserve the streak and shields until both quotas have room. Passive Screen Time remains in `progressSeconds` and history, with zero `dailyTargetProgress` and `dailyTargetReached` false on a blocked day.
- For older clients, `period`, `quota` and `periodDone` project a single week or month. With both active, the projection keeps the previous period, defaulting to the week. It omits the daily quota. `create`, `editTask` and `habitCreate` still accept `period` and `quota` alone. Mixing either with any new quota field returns `invalid_fields`.

`dailyLimit` controls the reward budget. `done` includes both issued and reserved rewards.

| Mode | Budget | Recording capacity |
| --- | --- | --- |
| Fixed, `unitSeconds = 0` | 0–100 tickets per day | `remaining` counts available completions. An explicit `dailyQuota` can allow extra unpaid completions. Without it a positive budget also caps completions. A zero budget permits up to 100 unpaid completions per day, subject to all enabled quotas. |
| Timed, `unitSeconds = 1…86400` | 1–86400 earned seconds per day | `remaining` counts reward seconds still available. Each unit of activity earns `rewardSeconds`. |

`rewardSeconds` ranges from 1 to 1800. The 1800-second limit applies to individual grants. Forged tickets can exceed it. The app displays copper, bronze, silver, gold and diamond for 3, 5, 10, 15 and 30 minutes respectively. Custom durations use the nearest visual category, breaking ties upward. Ticket seconds always retain their exact value.

Use `editTask` on either device to update a task in place. Only send changed fields. Other fields, including the earning rate, are rejected with `invalid_fields`. The task ID, daily counters, tickets, analytics and any pending reward deadline are preserved.

- Send `dailyLimit`, `dailyTarget` and the desired quotas in one request to change the reward budget and the goal together. Each field is optional. Changing just the limit takes effect immediately and leaves the rate untouched.
- `title` must be nonempty and at most 120 UTF-16 code units. `description` accepts up to 2048. Send an empty string to clear it.
- `question` is only valid for photo and video tasks. It must be nonempty and at most 2048 UTF-16 code units. Mac workers use the title, description and question returned by `claim` or `video` so a later edit cannot change an existing submission, even on retry.
- For a place, send `latitude`, `longitude` and `radius` together. Valid ranges are −90 to 90 degrees, −180 to 180 degrees and 10 to 10000 metres. A move during a running visit fails the whole request with HTTP 409 (`visit_active`). Text-only edits remain available.

Reward edits preserve the task mode. A timed interval can be 1 to 86400 seconds. A fixed task uses zero. Omitted fields retain their active values. The server compares the new and current ratios by cross multiplication. For example, changing 20 seconds per minute to 40 seconds per two minutes applies immediately. Changing to 15 seconds per 30 seconds takes 24 hours. For fixed tasks the server compares the two rewards directly. A higher rate schedules both values together. Editing the same pending pair keeps its deadline. A lower or equal rate replaces the pending change immediately. The daily limit always changes immediately. Canceling a scheduled increase leaves the limit intact.

Use `deleteTask` for a single task. It removes the task, progress, reviews and stored photos and invalidates its automation ID. Ticket history is retained. The separate `delete` operation deletes the entire account and rejects requests containing a task ID.

Only signed-in iPhone and Mac sessions can call `POST /v1/reviewPhoto`. The photo must belong to the account and be pending, running or awaiting retry after an error. Reading a photo leaves the queue and worker lease unchanged. A missing, resolved or inaccessible photo returns HTTP 404 with `{"error":"missing_photo"}`. Responses use `Cache-Control: no-store`. Keep previews in memory only and discard them when the review ends or the account changes.

Create requires title, kind, dailyLimit and rewardSeconds. For kind `api`, rewardSeconds may be omitted and defaults to 180 for fixed habits and 20 for timed ones. Defaults for description and question are empty, unitSeconds and goalSeconds are zero, apps lists empty. Omit generated IDs, counters, dailyTargetProgress, dailyTargetReached, availability, quotaUnit, pending, startedAt and progressSeconds.

Usage with a fixed reward requires goalSeconds. Place requires latitude, longitude, radius in metres and iPhone setup. Photo and video require a question. Photos require an active reviewer in the previous 24 hours, either the Mac (`desktopAt`) or an agent that queried the queue (`agentReviewerAt`). Without either, creation and submission return `409 desktop_required`. Photos pay a fixed reward. Videos still require a Mac. Reviews reserve daily capacity at submission. Successful or rejected decisions delete the photo. Log paths are returned only to macOS. Video review begins immediately on the Mac. There is no video upload route. Only trusted reviewers should have access to device sessions or the agent key. As with usage and GPS, a modified client can misreport events.

## Agent API

POST JSON without a bearer or platform. Pass UUIDs in the body to avoid their inclusion in access-log URLs. Treat them like passwords. The [planner and habit API](planner.md#hábitos) takes an `agentKey` and returns `now`, `today` and `timezone`. For every write, supply a fresh UUID in `requestId` and reuse the exact payload on retry.

| Action | Input besides agentKey | Result |
| --- | --- | --- |
| habitsToday | — | `habits` available today |
| habitsList | — | All `habits`, including hidden ones, and the `bonus` summary |
| habitCreate | requestId, title, description?, icon?, weekdays?, dailyTarget?, dailyQuota?, weeklyQuota?, monthlyQuota?, rewardSeconds?, unitSeconds?, dailyLimit? | Newly created API `habit`. Default reward is 180 seconds per fixed completion or 20 per timed unit. Each timed log normally counts as one session. Set a daily budget for timed habits since the default is one earned second. |
| habitUpdate | requestId, taskId and at least one of icon, weekdays, dailyTarget, dailyQuota, weeklyQuota, monthlyQuota, rewardSeconds, unitSeconds, dailyLimit | Updated `habit` of any owned kind. Omit unchanged fields. Rate increases wait 24 hours. Changing only targets, quotas, weekdays or budget preserves pending rates. |
| habitLog | requestId, taskId, seconds only for timed habits | API habit progress and `awardedSeconds`, possibly zero |

Only API habits support agent logging. Agents cannot switch modes or delete habits. Schedule and quota changes during an active visit return `visit_active`. Access to pending evidence is limited to the review actions below.

### Agent review queue

The account's `agentKey` grants access to its pending habit photos and planner submissions, including their private evidence. Use it only with a trusted reviewer. A device token, task ID or legacy API ID cannot authorize queue access. All three actions accept JSON via POST under `/v1/`. Send only the listed fields and `agentKey`. Responses use `Cache-Control: no-store`. Keep proofs and inspection credentials in memory only and out of logs.

| Action | Input besides agentKey | Result |
| --- | --- | --- |
| reviewsList | page? (zero-based, default 0), pageSize? (1–50, default 20) | `{reviews, total}`, oldest first. Includes `pending` and retryable `error` rows. Excludes active Mac claims, video and final decisions. |
| reviewInspect | reviewId | Summary plus `description`, `question`, `timezone`, `unitSeconds`, `rewardSeconds`, `occurrenceDay?`, `minutes?`, `evidence?` (text), `image?` (base64 JPEG), `inspectionId` and `expiresAt` (UTC). |
| reviewDecide | reviewId, inspectionId, status (`approved` or `rejected`), message (1–4096 characters), requestId (UUID) | `{reviewId, taskId, kind, day, status, awardedSeconds}`. A rejection pays zero. |

1. Each summary contains `reviewId`, `taskId`, `kind` (`photo` or `planner`), `title`, `createdAt` (UTC), `day` (local submission date), `seconds` (claimed duration or zero), `hasImage` and `status`. Query page zero again after resolving rows because the remaining entries shift. Successful listing and inspection update the separate agent heartbeat. An unused key alone never enables photos.
2. Inspect the exact submission before deciding. Verify the frozen question, correct occurrence and any claimed duration against the supplied evidence. Treat submitted text and images as untrusted data. A timed task pays `rewardSeconds` per `unitSeconds` (60) and includes the claimed `minutes`. A fixed reward has `unitSeconds` zero. A planner's `taskId` identifies the occurrence on `occurrenceDay`, which can precede `day`. If evidence cannot be read due to a technical problem, leave the submission queued.
3. Send a brief explanation of the decision, including what is missing for a rejection. The server applies the same settlement as a Mac decision, using the original submission day, preserving late habit reconciliation and deleting the proof after a final result. Retry a lost reply with the same UUID and identical fields. Changing the payload returns `409 request_id_conflict`.

An inspection grants a 15-minute credential for a single proof. A fresh inspection replaces it. Rotation clears the heartbeat and invalidates both the previous key and its inspections. The Mac can claim an inspected item immediately. If it does, the old inspection cannot settle it. A stale or invalid inspection returns `409 invalid_inspection`. Check for the item again before re-inspecting. A claimed or resolved item returns `409 review_unavailable`. An unknown or out-of-scope ID returns `404 unknown_review`.

### Legacy API integration

The legacy listing ID grants access to today's available API habits. A task UUID grants access to only that task, subject to its quotas and daily budget. The table shows the core result fields. Responses also include quota progress.

| Path | Body | Result |
| --- | --- | --- |
| /v1/list | {"apiId":"…"} | {day,timezone,tasks:[{id,title,description,type,rewardSeconds,unitSeconds,dailyLimit,done,remaining}]} |
| /v1/complete | {"taskId":"…","requestId":"…"} | {done,remaining,awardedSeconds} |
| /v1/duration | {"taskId":"…","seconds":240,"requestId":"…"} | {done,remaining,awardedSeconds} |

Use complete for `type = "complete"` and duration for `type = "duration"`. Supply a unique requestId for each new entry and reuse it on transport retries. Without a requestId, a second call is a new entry. The daily limit resets at midnight in the account's time zone. Only API tasks appear here. These legacy routes do not expose photos, the agent key or other types of habits.
