# Doom Ticket on iPhone

The Phone scheme targets iOS 18 and later. Build with an SDK that includes the iOS 26.5 shield response. The onboarding screens use real iOS 27 Simulator captures from an iPhone 17e in English and Brazilian Portuguese. The operating system chooses its own dialog language, which can differ from the language selected in Doom Ticket.

## Permissions and signing

The app requests individual Screen Time authorization. To restore revoked access, go to Settings → Screen Time and look for Doom Ticket under apps with Screen Time access. The app can open its own Settings page and retry the authorization prompt. After authorization, expand a category in the system picker and select individual apps. Skip this step to configure the block list later in Settings.

The app and Monitor, Shield, Action and Report extensions need the Family Controls entitlement. They share an App Group with TimerWidget. Register their distinct bundle identifiers on the same Apple Developer team and configure provisioning profiles for each target. Distribution, including TestFlight, requires Apple's [Family Controls distribution approval](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement). Use Xcode's archive validation to verify the signed targets.

## Page titles and scrolling

Each of the five tabs starts with its title and controls below the status bar and Dynamic Island. The title scrolls with the first row, passing behind the system indicators. It comes back into view as you return to the top. The tab bar floats over the content. Scroll to the end to bring the last item above the controls.

## Tearing a ticket

Tap a ticket in the wallet. The same row rotates a quarter turn counterclockwise and enlarges by up to 20% in the center of the screen. Follow the arrow from left to right along the perforation below the barcode. **Back** returns the ticket to its original position. Cancelling, stopping short and swiping away from the perforation leave the balance intact.

With Reduce Motion enabled, the ticket opens upright and the arrow stays still. VoiceOver exposes the tear action on the ticket. The [simulator recording](screens/rasgo-36.mp4) shows the gesture and return animation using sample data.

## Blocking and expiration

- Regular tickets expire after 48 hours unless extended or forged. A session that started on time runs for its full interval. Switching apps does not pause or refund the ticket.
- The Amethyst bonus never expires. Confirm **Pause timer** to block apps again and return the unused balance to the wallet. The button is unavailable with less than 20 seconds left. A paused bonus can resume with one whole second remaining.
- On iOS 26.5 or later the shield's primary action uses [openParentalControlsApp](https://developer.apple.com/documentation/managedsettings/shieldactionresponse/openparentalcontrolsapp) to open Doom Ticket. Earlier versions explain how to open it manually. After redemption, return to the previously blocked app using the app switcher. Screen Time's opaque tokens do not provide a launch URL.
- The system requires a [minimum monitoring interval of 15 minutes](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter/monitoringerror/intervaltooshort). A recurring UTC interval ends at the ticket deadline and its next occurrence starts one second later. Both callbacks check the stored deadline before restoring shields. This also covers returning to the phone after a long absence. The app schedules this before removing shields, verifies the deadline again on returning to the foreground and also runs a foreground timer.
- The system delivers [interval callbacks when the device is in use](https://developer.apple.com/documentation/deviceactivity/deviceactivityschedule/nextinterval). A powered-off, locked or busy device can receive a delayed callback. The shield does not silently launch the app at expiration. For the next ticket, tap the shield action.
- Live Activities show the countdown on the Lock Screen and on supported Dynamic Islands. Disabling Live Activities only hides the indicator. The compact and minimal rings show whole minutes (`3m` for 3 min 20 s), then seconds alone (`40`, `9`). Ring color follows the [same thresholds as the Mac](mac.md#tempo-na-barra-de-menus). The expanded view still shows the full clock. Swipe along the perforation to redeem on iPhone.
- Individual Screen Time authorization remains under the device owner's control. Revoking access or uninstalling the app can remove the restriction.

## Tasks and habits

Open **Tasks** to plan an obligation. New tasks default to **Today**. Choose **Specific dates** to open the calendar. Pinch inside the timeline to zoom. The header stays the same height. An open bar continues to the edge or the first applicable cutoff. Swipe the 13-day timeline horizontally, tap a bar for details and use **Today** to return. Recurring tasks can stack, expire at midnight or expire when the next one starts. A deadline can shorten the available time. Removing an occurrence leaves its yellow mark.

Enter a description and a verification criterion. Choose a fixed reward (five minutes by default), a custom duration or a per-minute rate. To finish an occurrence, submit text, an image or both. Timed tasks also require the minutes worked. Provide evidence of the duration in the text or image. Entering a number alone is insufficient. Use the signed-in AI provider on your Mac or have a connected agent inspect the queue. A queue check by the agent also enables habit photos for 24 hours. Check the review in **Settings**. Approval adds the reward to the wallet. If rejected, read the reason and submit new evidence before the deadline.

In **Habits**, choose a method and enter the details. Step 3, **Reward**, lets you pick copper (3 minutes), bronze (5), silver (10), gold (15), diamond (30) or **Custom**. Picking a metal opens step 4 immediately. Going back keeps your selection. Custom durations keep their exact value and use the closest color, breaking ties upward. For timed rewards, set the interval and reward using the wheels, then tap **Continue**.

Step 4, **Frequency**, groups weekdays, the daily budget and weekly and monthly limits. For fixed rewards, a positive ticket budget also caps daily check-ins by default. Use the 0–10 slider or tap the number to enter up to 100. A zero budget still counts completions. **Daily check-in limit** appears for unpaid habits and timed sessions, where the budget measures earned screen time. Continuous app usage already counts once per day.

Use **Edit habit** to change weekdays and check-in limits, including any separate daily limit already set through the API or an earlier version. **Edit reward** updates the ticket, interval or budget. Set an optional **Daily target** in **Frequency** or **Edit habit**. A fixed habit counts confirmed completions. A timed one counts activity time. Reaching the target moves the habit to **Targets met**. Expand this section to log more until the hard limit. Without a target, habits still move there after the last permitted check-in. The section resets at midnight in the account timezone. Habits still outside their schedule or blocked by a previous period total appear under **Other habits**.

Tap a glowing chest on a habit card to open it directly in full screen. This is the same reward listed under **Pending rewards**. A locked or collected chest shows its requirement and your progress in one gray popover pointing at the chest. Tap the daily track away from a chest to see today's progress, target and limit.

Tap the flame to see the 21% base maximum, your streak day and your current bonus. Only percentage boosters can take you above 21%. The icon and text explain the color. Red means no activity yet, blue means in progress, yellow means you hit the target with room left before the limit, and green means you reached the last daily milestone. A day off after meeting a weekly or monthly quota appears in gray.

Tap the habit title to see up to 30 days of activity, starting with its creation date. Tap a circle to see the check-ins or time for that day. Swipe down on the sheet to close it.

**Settings** shows the first five pending reviews and a link to all pages. See the [agenda and agent reference](planner.md) for date and reward rules.

## Photos and review

Open a photo habit and tap **Take a photo**. The camera starts with the front lens when available. The button beside the shutter switches lenses. The app remembers the last successful switch on this device. Tap the question or the info button to see the full criterion and privacy notice. The full-screen preview can crop the edges for display. **Send** uploads the complete compressed frame. **Retake** returns to the camera.

Tap a thumbnail in **Settings → Review queue** or **Show all** to see the full photo. The queue requests small thumbnails only as needed. Previews stay in memory, and the expanded photo is loaded on demand. A recoverable error keeps the evidence available for another attempt. Approval or rejection deletes the stored photo. The history retains the decision and the reason for a rejection.

## Earning and privacy

Use **Edit habit** on iPhone or Mac to update the title, description, AI question or place. To change a location, finish any active visit, search for an address or move the pin and tap **Save changes**. Previous visits and new check-ins appear under the same habit in Analytics. Editing details has no effect on a scheduled rate increase. Previously submitted evidence keeps the original review criteria.

Apple Maps powers place search and pin placement. A tap on the map moves the pin, and the radius slider determines the check-in area. Allow Precise Location while using the app. A timed visit starts location updates in the foreground and keeps [background updates](https://developer.apple.com/documentation/corelocation/cllocationmanager/allowsbackgroundlocationupdates) active with the system indicator until a manual stop or detected exit. Doom Ticket sends the server coordinates at check-in, during the visit and at departure. Location checks require connectivity. Only consecutive, sufficiently recent fixes count. If tracking is interrupted, reopen the habit to resume or close it. Force quitting interrupts continuous updates.

Screen Time app tokens and labels stay on the phone. The account receives numbered aliases, habit identifiers and daily threshold totals. Up to 19 usage habits can run concurrently. One of Apple's [20 activity slots](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter/monitoringerror/excessiveactivities) is reserved for expiration.

The monitor records the greatest reported threshold for each habit and day in the account's time zone. It observes whole minutes for the first two hours, five-minute steps through eight hours and fifteen-minute steps after that. The system can delay thresholds. Refresh synchronizes today's and yesterday's recorded totals, including periods when the app was closed. It cannot reconstruct a prior day for which the monitor was never installed or authorized. The [includesPastActivity option](https://developer.apple.com/documentation/deviceactivity/deviceactivityevent/includespastactivity) requests earlier activity within the current monitoring interval.

The Shared chart includes API rewards. Device tabs classify earnings by source and redemptions by the device that used each ticket. The daily average includes days with no rewards in the selected range. In the iPhone history, expand a redeemed ticket to display a [system activity report](https://developer.apple.com/documentation/deviceactivity/deviceactivityreport). Apple renders the data in an isolated extension. Reports may aggregate into hourly segments, and website totals can overlap app use. Exact per-app attribution is unavailable to the server and Mac.

## Device verification

Run `Tests/iOS/run.sh` on a Mac with Xcode. It exercises calendar boundaries, reward and redemption attribution, usage charts, and duration buckets, then typechecks each extension and validates all six privacy property lists.

Set `SIMULATOR_UDID` to the ID of an already booted iPhone simulator to also check `DeviceActivitySchedule.nextInterval` against short and long deadlines. This checks Apple's schedule calculation. It does not authorize Screen Time or assert that an extension callback was delivered.

### Simulator wallet and location

Run `Tests/Wallet/run.sh "$SIMULATOR_UDID"` on a dedicated simulator. These UI tests use a separate app identifier and temporary accounts on the configured server. The wallet tests check the return position after scrolling, rejected gestures and a single redemption when two replies are lost. They also exercise placing pins in Apple Maps, a check-in with simulated coordinates, both manual and automatic ends of timed visits, the compact duration picker, staged habit creation, rate edits, cancellation and confirmed deletion. The editing checks cover photo and video questions, moving a pin, changing its radius and retaining progress across sessions. The timed test waits for a real sampling interval before simulating departure. It runs in the foreground. Background delivery and GPS accuracy still require a field test.

### Signed device tests

Run `Tests/iOS/Hosted/run.sh` to compile the XCTest host for a generic simulator. Run it with `--help` for the device and signing variables. Device mode uses a temporary copy of the project, an isolated Keychain item, a read-only check of Screen Time authorization and substitutes for operations that change restrictions.

Use a dedicated test phone with a signed, reinstallable copy of the normal app. **The device test host temporarily replaces the normal app.** Save the normal build first and reinstall it over the test host when done, including after failures.

- `Tests/iOS/Hosted/run.sh --replace-app` verifies the shared container, clock, schedule and Keychain without contacting the service.
- `Tests/iOS/Hosted/run.sh --replace-app --cloud` also creates a temporary account on the configured server, tests independent sessions, immediate and scheduled rate changes, concurrent quotas, unpaid completions, ticket colors, redemption and deletion with ticket retention, then deletes that account and checks revocation. It sends synthetic check-ins before and after a location edit, verifies that the old point stops working and checks the combined analytics and existing deadline in a second session.

### Interactive checks

Complete Screen Time authorization on the iPhone itself. During mirroring, macOS can require local authentication and iOS may return to the guide with access still off.

1. Check both languages. Replay and mute narration and compare the permission, category and confirmation arrows to the system controls. Deny authorization once, restore access and check that the app returns to selection.
2. Block an app, open it, use the shield button and tear a short ticket. Return to the blocked app, switch apps and lock the phone. Compare the deadline with the Dynamic Island and verify that shields return on expiry. Repeat across midnight and with Live Activities off.
3. Add a usage goal, select two individual iPhone apps and add a Mac app from the Mac. Accumulate usage across both devices. Refresh twice to check that rewards are not duplicated. Repeat after midnight.
4. Check a place inside and outside the chosen radius. Start a timed visit, put Doom Ticket in the background, leave and confirm one award. Repeat with a manual stop and with Location Services disabled.
5. Inspect each analytics tab. Expand an iPhone history item on-device and compare the locally displayed activity with Screen Time. Review the Mac tab for recorded apps and sites.

Simulator tests exercise layout and location flows. Real-device verification is necessary for enforcement, timing, signed extensions and integration with the user's Screen Time account.
