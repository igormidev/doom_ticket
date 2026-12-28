# Doom Ticket HTTP v1

See [Planner, habits and personal MCP integration](planner.md) for calendar tasks, recurrence, habit targets, the scoped agent key and JSON examples. The legacy wire model named `Task` in this document represents a **habit**. The calendar uses a separate series and occurrence model.

Serverpod web listener, local base `http://127.0.0.1:8082`. Use HTTPS outside local development. Send JSON objects via **POST /v1/{action}**. Dates are UTC ISO 8601 strings, durations are integer seconds. Errors have non-2xx status and `{"error":"machine_code"}`. A trailing `?` below means optional or null. Every private request includes `platform` (`mac` or `ios`) in the body, and `Authorization: Bearer <token>` except register and login. Store the issued device token in Keychain. A token is scoped to the registered platform.

| Action | Input besides platform | Response |
| --- | --- | --- |
| register | email, password, timezone (IANA, e.g. America/Sao_Paulo) | {token,email} |
| login | email, password | {token,email} |
| logout | — | {} revokes this device's session |
| delete | confirm: true | {} removes account, devices, media and history |
| state | reviewPreview? | Snapshot. Mac requests record the heartbeat. Set reviewPreview to true for the first five pending/running reviews and pendingCount |
| reviewPage | page, pageSize | {reviews, total} with a zero-based page index. The app requests 20 reviews at a time |
| rotateAgentKey | confirm: true, requestId | Snapshot with a fresh agentKey. Immediately invalidates the previous agent key |
| habitCheck | taskId, seconds?, requestId | Snapshot after manually logging an API habit |
| create | Task fields below except generated fields | Snapshot |
| editTask | taskId, at least one change from the list below | Snapshot. Applies immediately |
| reward | taskId, rewardSeconds, unitSeconds?, dailyLimit? | Snapshot. Only higher earning rates wait 24 hours |
| deleteTask | taskId, confirm: true | Snapshot without the task. Earned tickets remain usable |
| cancel | taskId | Snapshot |
| apps | taskId, apps: [String] | Snapshot. Replaces only this platform's IDs |
| use | ticketId, target? | Snapshot. One active ticket per platform |
| activity | ticketId, targets: {hostOrBundleID: cumulativeSeconds} | Snapshot |
| usage | taskId, day (YYYY-MM-DD), seconds (cumulative per platform and task) | Snapshot |
| place | taskId, action: check/start/tick/stop, latitude, longitude | Snapshot |
| photo | taskId, image (JPEG, base64, up to 1 MiB decoded) | Snapshot |
| video | taskId, seconds (recording duration) | {reviewId,lease,title,description,question}, Mac only, local frames only |
| claim | reviewId? (explicit retry of error) | {reviewId,image,lease,title,description,question} or {} if idle, Mac only |
| result | reviewId, lease, status: approved/rejected/error, message, logPath?, model? | Snapshot, Mac only |

Sign up once with an email address and a password of 8–256 characters without leading or trailing whitespace. Use the same credentials on Mac and iPhone. The email is a case-insensitive login identifier. No message is sent and mailbox ownership is unverified. There is no email-based recovery. Serverpod EmailIdp manages password hashing and login throttling. Serverpod server-side sessions expire after 90 days of inactivity.

Include `requestId` (a fresh UUID for each logical mutation, reused for retries) on create, editTask, deleteTask, reward, cancel, apps, use, place and photo to protect against a lost response. Usage and activity reports are monotonic totals. Send both yesterday and today in the account time zone on refresh. Activity seconds are per target since ticket redemption. Usage credit is pooled across platforms. For place sessions send fresh fixes at least once a minute, including one at departure. Stop or an out-of-range tick settles the last verified interval. Stale gaps over two minutes get no credit.

## Response shapes

```text
Snapshot {
  userId, email, apiId, timezone, now, desktopAt?,
  agentKey: UUID, pendingCount: int, tasks: [Task], tickets: [Ticket], reviews: [Review], events: [Event]
}

Task {
  id, title, description, kind: "api"|"photo"|"video"|"place"|"usage",
  rewardSeconds, unitSeconds, dailyLimit, goalSeconds, question,
  latitude?, longitude?, radius?, apps: {mac: [String], ios: [String]},
  weekdays: [Int], quota, period: "week"|"month", periodDone, availableToday, carried,
  done, pending?: {rewardSeconds, unitSeconds, at}, startedAt?, progressSeconds
}

Ticket {
  id, taskId, seconds, earnedAt, platform: "mac"|"ios"|"api",
  usedAt?, expiresAt?, usedOn?: "mac"|"ios", target?, targets: {String:Int}
}

Review {
  id, taskId, kind: "photo"|"video", createdAt, platform, seconds,
  status: "pending"|"running"|"approved"|"rejected"|"error",
  message, logPath?, model?, completedAt?
}

Event {
  id, taskId, ticketId, at, platform, kind: "earned"|"used", seconds, target?
}
```

Schedules use ISO `weekdays` (1–7), `quota` (0 disables the target) and `period` (week or month). These fields are accepted by create and editTask. Snapshots include `availableToday`, `periodDone` and `carried`.

Use `editTask` on either device to update a task in place. Only send changed fields. Other fields, including the earning rate, are rejected with `invalid_fields`. The task ID, daily counters, tickets, analytics and any pending reward deadline are preserved.

- `title` must be nonempty and at most 120 UTF-16 code units. `description` accepts up to 2048. Send an empty string to clear it.
- `question` is only valid for photo and video tasks. It must be nonempty and at most 2048 UTF-16 code units. Mac workers use the title, description and question returned by `claim` or `video` so a later edit cannot change an existing submission, even on retry.
- For a place, send `latitude`, `longitude` and `radius` together. Valid ranges are −90 to 90 degrees, −180 to 180 degrees and 10 to 10000 metres. A move during a running visit fails the whole request with HTTP 409 (`visit_active`). Text-only edits remain available.

Reward edits preserve the task mode. A timed interval can be 1 to 86400 seconds. A fixed task uses zero. Omitted fields retain their active values. The server compares the new and current ratios by cross multiplication. For example, changing 20 seconds per minute to 40 seconds per two minutes applies immediately. Changing to 15 seconds per 30 seconds takes 24 hours. For fixed tasks the server compares the two rewards directly. A higher rate schedules both values together. Editing the same pending pair keeps its deadline. A lower or equal rate replaces the pending change immediately. The daily limit always changes immediately. Canceling a scheduled increase leaves the limit intact.

Use `deleteTask` for a single task. It removes the task, progress, reviews and stored photos and invalidates its automation ID. Ticket history is retained. The separate `delete` operation deletes the entire account and rejects requests containing a task ID.

Create requires title, kind, rewardSeconds, dailyLimit. Defaults for description and question are empty, unitSeconds and goalSeconds are zero, apps lists empty. Omit generated id, done, pending, startedAt and progressSeconds. Use `unitSeconds = 0` for fixed rewards. A positive value pays `rewardSeconds` per `unitSeconds` of work. The dailyLimit and done counters are ticket counts for fixed tasks and **reward seconds** for rate tasks. A single ticket never exceeds 1800 seconds. Usage with a fixed reward requires goalSeconds. Place requires latitude, longitude, radius in metres and iPhone setup. Photo and video require question and a Mac seen in 24 hours. Photo rewards are fixed. Reviews reserve daily capacity at submission. Successful or rejected decisions delete the photo. Log paths are returned only to macOS. Video review begins immediately on the Mac. There is no video upload route. Machine decisions are trusted only from a signed-in Mac holding a valid review lease. As with usage and GPS, a modified client on the owner's own device can misreport events.

## Agent API

POST JSON without a bearer or platform. Pass UUIDs in the body to avoid their inclusion in access-log URLs. Treat them like passwords. The legacy listing ID grants access to today's available API habits. A task UUID grants access to only that task, up to its configured daily limit.

| Path | Body | Result |
| --- | --- | --- |
| /v1/list | {"apiId":"…"} | {day,timezone,tasks:[{id,title,description,type,rewardSeconds,unitSeconds,dailyLimit,done,remaining}]} |
| /v1/complete | {"taskId":"…","requestId":"…"} | {done,remaining,awardedSeconds} |
| /v1/duration | {"taskId":"…","seconds":240,"requestId":"…"} | {done,remaining,awardedSeconds} |

Use complete for `type = "complete"` and duration for `type = "duration"`. Supply a unique requestId for each new entry and reuse it on transport retries. Without a requestId, a second call is a new entry. The daily limit resets at midnight in the account's time zone. Only API tasks appear here. These legacy routes do not expose photos, the agent key or other types of habits.
