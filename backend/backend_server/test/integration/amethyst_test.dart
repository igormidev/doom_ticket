import 'dart:convert';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart';
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:image/image.dart' as img;
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Amethyst and habit icons', (sessions, _) {
    late DateTime now;
    late String phone, mac, key;
    setUpAll(() => initializeAuth(sessions.build().serverpod));

    Future<Json> send(String action, Json body, [String? token]) async {
      final session = sessions.build();
      final identity = token == null
          ? null
          : await AuthServices.instance.authenticationHandler(session, token);
      return dispatch(session, action, body, identity, clock: () => now);
    }

    Future<Json> ios(String action, [Json fields = const {}]) =>
        send(action, {'platform': 'ios', ...fields}, phone);
    Future<Json> desktop(String action, [Json fields = const {}]) =>
        send(action, {'platform': 'mac', ...fields}, mac);
    Future<Json> agent(String action, [Json fields = const {}]) =>
        send(action, {'agentKey': key, 'requestId': uid(), ...fields});
    Future<String> create([Json fields = const {}]) async =>
        (await ios('create', {
          'kind': 'api',
          'title': 'Read',
          'rewardSeconds': 180,
          'dailyLimit': 1,
          ...fields,
        }))['tasks'].last['id'];
    Future<Json> log(String id, [int? seconds]) =>
        agent('habitLog', {'taskId': id, 'seconds': ?seconds});
    Matcher fails(String code) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', code));
    Json wallet(Json state) => (state['tickets'] as List).singleWhere(
      (t) => t['isAmethyst'] && t['usedAt'] == null,
    );
    void advance([int days = 1]) {
      now = now.add(Duration(days: days));
    }

    Future<void> expectHabit(
      String id, {
      required bool visible,
      required int streak,
      int shields = 0,
    }) async {
      final task = (await ios('state'))['tasks'].single;
      expect(task['id'], id);
      expect(task['availableToday'], visible);
      expect(task['quotaRest'], !visible);
      expect(task['streakPercent'], streak);
      expect(task['streakDays'], streak);
      expect(task['shields'], shields);
      final today = (await agent('habitsToday'))['habits'] as List;
      expect(today.map((h) => h['id']), visible ? [id] : isEmpty);
      if (visible) expect(today.single['streakPercent'], streak);
    }

    setUp(() async {
      now = DateTime.utc(2026, 12, 28, 12);
      final credentials = {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'America/Sao_Paulo',
      };
      phone = (await send('register', {
        ...credentials,
        'platform': 'ios',
      }))['token'];
      mac = (await send('login', {...credentials, 'platform': 'mac'}))['token'];
      key = (await ios('state'))['agentKey'];
    });
    tearDown(() => ios('delete', {'confirm': true}));

    test(
      'five weekly completions freeze the streak and shield until Monday',
      () async {
        final id = await create({'weeklyQuota': 5});
        await Task.db.updateWhere(
          sessions.build(),
          columnValues: (t) => [t.shields(1)],
          where: (t) => t.uid.equals(id),
        );
        // Mon Dec 28 through Fri Jan 1. The month changes before the week.
        for (var day = 0; day < 5; day++) {
          await log(id);
          advance();
        }
        await expectHabit(id, visible: false, streak: 5, shields: 1);
        await expectLater(log(id), fails('period_limit'));
        advance();
        await expectHabit(id, visible: false, streak: 5, shields: 1);
        advance();
        await expectHabit(id, visible: true, streak: 5, shields: 1);
        expect(wallet(await desktop('state'))['centiseconds'], 180 * 15);
        await log(id);
        advance();
        await expectHabit(id, visible: true, streak: 6, shields: 1);
        // Only the actual missed Tuesday consumes the shield.
        advance();
        await expectHabit(id, visible: true, streak: 6);
        advance();
        await expectHabit(id, visible: true, streak: 0);
      },
    );

    test(
      'both quotas must reopen before a missed day can break the streak',
      () async {
        final id = await create({'weeklyQuota': 2, 'monthlyQuota': 2});
        await log(id);
        advance();
        await log(id);
        advance(3); // Jan 1, still in the last week of December.
        await expectHabit(id, visible: false, streak: 2);
        advance(3); // Jan 4, first Monday of January.
        await expectHabit(id, visible: true, streak: 2);
        await log(id);
        advance();
        await log(id);
        advance(6); // Jan 11, new week but January is full.
        await expectHabit(id, visible: false, streak: 4);
        advance(21); // No sync until Feb 1.
        await expectHabit(id, visible: true, streak: 4);
        expect(wallet(await desktop('state'))['centiseconds'], 180 * 10);
        await log(id);
        advance();
        await expectHabit(id, visible: true, streak: 5);
      },
    );

    test('boosts and partial days do not replace earned streak days', () async {
      final id = await create({'dailyLimit': 2});
      await log(id);
      await log(id);
      advance();
      await log(id);
      advance();
      await expectHabit(id, visible: true, streak: 1);
      await Task.db.updateWhere(
        sessions.build(),
        columnValues: (t) => [t.streakPercent(6)],
        where: (t) => t.uid.equals(id),
      );
      final boosted = (await ios('habitState'))['tasks'].single;
      expect(boosted['streakPercent'], 6);
      expect(boosted['streakDays'], 1);
      advance();
      await expectHabit(id, visible: true, streak: 0);
      await log(id);
      await log(id);
      advance();
      await expectHabit(id, visible: true, streak: 1);
    });

    test(
      'passive usage after reaching the weekly quota cannot advance the streak',
      () async {
        final id = await create({
          'kind': 'usage',
          'unitSeconds': 60,
          'dailyTarget': 60,
          'dailyLimit': 600,
          'weeklyQuota': 1,
          'apps': {
            'ios': ['test'],
          },
        });
        await ios('usage', {'taskId': id, 'day': '2026-12-28', 'seconds': 60});
        final earned = (await ios('state'))['tasks'].single;
        expect(earned['quotaRest'], false);
        expect(earned['dailyTargetReached'], true);
        expect(earned['dailyTargetProgress'], 60);
        advance();
        await ios('usage', {'taskId': id, 'day': '2026-12-29', 'seconds': 60});
        final rest = (await desktop('state'))['tasks'].single;
        expect(rest['quotaRest'], true);
        expect(rest['availableToday'], false);
        expect(rest['progressSeconds'], 60);
        expect(rest['dailyTargetProgress'], 0);
        expect(rest['dailyTargetReached'], false);
        advance();
        final state = await ios('state');
        expect(state['tasks'].single['streakPercent'], 1);
        expect(state['bonus']['earnedCentiseconds'], 0);
        expect(wallet(state)['centiseconds'], 180);
      },
    );

    test(
      'icon choices are optional, shared and validated only for habits',
      () async {
        final id = await create({'icon': 'book.fill'});
        final args = {'taskId': id};
        await ios('editTask', {...args, 'title': 'Updated'});
        expect(
          (await agent('habitsList'))['habits'].single['icon'],
          'book.fill',
        );
        await agent('habitUpdate', {...args, 'icon': 'figure.run'});
        expect((await desktop('state'))['tasks'].single['icon'], 'figure.run');
        for (final invalid in ['unknown', 1, null]) {
          await expectLater(
            ios('editTask', {...args, 'icon': invalid}),
            fails('invalid_icon'),
          );
          await expectLater(
            agent('habitCreate', {'title': 'T', 'icon': invalid}),
            fails('invalid_icon'),
          );
        }
        await expectLater(
          agent('habitUpdate', {...args, 'icon': 'wrong'}),
          fails('invalid_icon'),
        );
        await expectLater(
          ios('plannerCreate', {'requestId': uid(), 'icon': 'book.fill'}),
          fails('invalid_fields'),
        );
        final reset = await ios('editTask', {...args, 'icon': ''});
        expect(reset['tasks'].single['icon'], isNull);
        final second = (await agent('habitCreate', {
          'title': 'T',
          'icon': 'figure.run',
        }))['habit'];
        expect(second['icon'], 'figure.run');
        expect(second['streakPercent'], 0);
        final cleared = await agent('habitUpdate', {
          'taskId': second['id'],
          'icon': '',
        });
        expect(cleared['habit']['icon'], isNull);
      },
    );

    test(
      'local midnight credits all gross habit earnings once across devices, excluding plans',
      () async {
        final fixed = await create({'dailyLimit': 3});
        final timed = await create({
          'dailyLimit': 900,
          'dailyTarget': 600,
          'unitSeconds': 60,
          'rewardSeconds': 30,
        });
        for (var i = 0; i < 3; i++) {
          await log(fixed);
        }
        await log(timed, 600);
        final plan = await ios('plannerCreate', {
          'title': 'Visit',
          'description': 'One off',
          'question': 'Done?',
          'requestId': uid(),
        });
        await agent('plannerSet', {
          'id': plan['item']['id'],
          'status': 'completed',
          'verified': true,
        });
        final before = await ios('state');
        await ios('use', {'ticketId': before['tickets'].last['id']});
        now = DateTime.utc(2026, 12, 29, 2, 59, 59);
        expect((await ios('state'))['bonus']['balanceCentiseconds'], 0);
        now = now.add(const Duration(seconds: 1));
        final devices = await Future.wait([
          ios('state'),
          desktop('state'),
          agent('habitsList'),
        ]);
        for (final state in devices) {
          expect(state['bonus'], {
            'day': '2026-12-29',
            'previousCentiseconds': 0,
            'earnedCentiseconds': 840,
            'balanceCentiseconds': 840,
          });
          expect(
            (state['tasks'] ?? state['habits']).map((t) => t['streakPercent']),
            [1, 1],
          );
        }
        final ticket = wallet(devices.first);
        expect(wallet(devices[1]), ticket);
        expect(ticket['seconds'], 8);
        expect(ticket['centiseconds'], 840);
        await expectLater(
          ios('use', {'ticketId': ticket['id']}),
          fails('bonus_minimum'),
        );
        await log(fixed);
        await log(timed, 600);
        advance();
        final partial = await ios('state');
        expect(partial['tasks'].map((t) => t['streakPercent']), [1, 2]);
        expect(partial['bonus']['previousCentiseconds'], 840);
        expect(partial['bonus']['earnedCentiseconds'], 780);
        expect(wallet(partial)['id'], ticket['id']);
        expect(wallet(partial)['centiseconds'], 1620);
        advance();
        final missed = await ios('state');
        expect(missed['tasks'].map((t) => t['streakPercent']), [0, 0]);
        expect(missed['bonus']['earnedCentiseconds'], 0);
        expect(wallet(missed), wallet(partial));
      },
    );

    test(
      'exact balances, stale amounts, minimum, retries and analytic deltas across redemption',
      () async {
        final habit = await create({
          'unitSeconds': 1,
          'rewardSeconds': 1,
          'dailyTarget': 1,
          'dailyLimit': 86400,
        });
        await log(habit, 5999);
        advance();
        final ticket = wallet(await ios('state'));
        expect(ticket['seconds'], 59);
        final pay = {'ticketId': ticket['id'], 'requestId': uid()};
        await expectLater(ios('use', pay), fails('bonus_minimum'));
        await log(habit, 1);
        advance();
        await expectLater(
          ios('use', {...pay, 'expectedSeconds': 59}),
          fails('bonus_changed'),
        );
        final before = await ios('state');
        expect(wallet(before)['centiseconds'], 6001);
        final confirm = {...pay, 'expectedSeconds': 60};
        final redeemed = await ios('use', confirm);
        expect(wallet(redeemed)['centiseconds'], 1);
        expect(wallet(redeemed)['seconds'], 0);
        expect(redeemed['bonus']['balanceCentiseconds'], 1);
        expect((await ios('use', confirm))['tickets'], redeemed['tickets']);
        await expectLater(
          desktop('use', {'ticketId': ticket['id']}),
          fails('already_used'),
        );
        await log(habit, 33);
        advance();
        final fresh = await ios('state');
        expect(wallet(fresh)['centiseconds'], 100);
        expect(wallet(fresh)['id'], isNot(ticket['id']));
        final bonusEvents = (fresh['events'] as List).where(
          (e) => e['taskId'] == 'amethyst',
        );
        expect(
          bonusEvents
              .where((e) => e['kind'] == 'earned')
              .map((e) => e['seconds']),
          unorderedEquals([59, 1, 1]),
        );
        expect(
          bonusEvents.where((e) => e['kind'] == 'used').single['seconds'],
          60,
        );
      },
    );

    test(
      '21% cap, independent targets and a single ticket beyond the usual 30-minute cap',
      () async {
        final habit = await create({'rewardSeconds': 540});
        for (var day = 1; day <= 22; day++) {
          await log(habit);
          advance();
          final state = await ios('state');
          expect(state['tasks'].single['streakPercent'], day < 21 ? day : 21);
          expect(state['tasks'].single['streakDays'], day);
          if (day >= 21) expect(state['bonus']['earnedCentiseconds'], 11340);
        }
        expect(wallet(await ios('state'))['centiseconds'], (231 + 21) * 540);
        final timed = await create({
          'unitSeconds': 1,
          'rewardSeconds': 1,
          'dailyLimit': 50000,
        });
        await log(timed, 50000);
        advance();
        final state = await ios('state');
        expect(wallet(state)['seconds'], 1860);
        expect(state['bonus']['earnedCentiseconds'], 50000);
        expect(state['tasks'].last['streakPercent'], 1);
        expect(state['tasks'].first['streakPercent'], 0);
      },
    );

    test(
      'a first post-upgrade sync backfills Dec 28, skips rest days and catches up long gaps',
      () async {
        final id = await create({
          'weekdays': [1],
        });
        await log(id);
        final session = sessions.build();
        // Simulate an account with activity predating the new columns.
        await Account.db.updateWhere(
          session,
          columnValues: (a) => [a.bonusDay(null)],
          where: (a) => a.agentKey.equals(key),
        );
        advance(6);
        final first = await ios('state');
        expect(wallet(first)['centiseconds'], 180);
        expect(first['tasks'].single['streakPercent'], 1);
        advance();
        await log(id);
        advance(40);
        final missed = await ios('state');
        expect(missed['tasks'].single['streakPercent'], 0);
        expect(missed['bonus']['earnedCentiseconds'], 360);
        expect(wallet(missed)['centiseconds'], 540);
        await ios('deleteTask', {'taskId': id, 'confirm': true});
        advance();
        expect(wallet(await ios('state')), wallet(missed));
      },
    );

    test(
      'late activity uses the frozen target, reconciles growth and ignores duplicate reports',
      () async {
        final id = await create({
          'kind': 'usage',
          'unitSeconds': 60,
          'rewardSeconds': 30,
          'dailyLimit': 600,
          'dailyTarget': 60,
          'apps': {
            'ios': ['test'],
          },
        });
        final report = {'taskId': id, 'day': '2026-12-28'};
        await ios('usage', {...report, 'seconds': 30});
        advance();
        final edited = await ios('editTask', {
          'taskId': id,
          'dailyTarget': 120,
        });
        expect(edited['bonus']['earnedCentiseconds'], 0);
        final earned = await ios('usage', {...report, 'seconds': 60});
        expect(wallet(earned)['centiseconds'], 30);
        expect(earned['tasks'].single['streakPercent'], 1);
        final extra = await ios('usage', {...report, 'seconds': 90});
        expect(wallet(extra)['centiseconds'], 45);
        expect(
          (await ios('usage', {...report, 'seconds': 90}))['bonus'],
          extra['bonus'],
        );
        advance();
        expect(wallet(await ios('state'))['centiseconds'], 45);
      },
    );

    test(
      'out-of-order approvals replay later percentages without paying unverified work',
      () async {
        final id = await create({'kind': 'photo', 'question': 'Read?'});
        Future<String> submit() async {
          final state = await ios('photo', {
            'taskId': id,
            'image': base64Encode(
              img.encodeJpg(img.Image(width: 2, height: 2)),
            ),
          });
          return state['reviews'].last['id'];
        }

        Future<Json> approve(String reviewId) async {
          final lease = await desktop('claim', {
            'selected': true,
            'reviewId': reviewId,
          });
          return desktop('result', {
            'reviewId': reviewId,
            'lease': lease['lease'],
            'status': 'approved',
          });
        }

        final first = await submit();
        advance();
        await desktop('state');
        final second = await submit();
        expect((await ios('state'))['tickets'], isEmpty);
        await approve(second);
        advance();
        expect(wallet(await ios('state'))['centiseconds'], 180);
        final both = await approve(first);
        expect(wallet(both)['centiseconds'], 540);
        expect(both['tasks'].single['streakPercent'], 2);
        expect(wallet(await ios('state')), wallet(both));
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
