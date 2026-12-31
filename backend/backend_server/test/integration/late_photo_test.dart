import 'dart:convert';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart'
    show Account, ChestGrant, Receipt;
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:image/image.dart' as img;
import 'package:serverpod/serverpod.dart' show QueryParameters;
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Delayed photo review', (sessions, _) {
    late DateTime now;
    late String phone, mac, key, id;
    final image = base64Encode(img.encodeJpg(img.Image(width: 2, height: 2)));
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

    setUp(() async {
      // Monday, 23:58 in São Paulo. Midnight local time is 03:00 UTC.
      now = DateTime.utc(2026, 12, 29, 2, 58);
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

    Future<void> create({
      Json fields = const {},
      Map<String, int> items = const {},
    }) async {
      final created = await ios('create', {
        'kind': 'photo',
        'title': 'Practice',
        'question': 'Completed?',
        'rewardSeconds': 180,
        'dailyLimit': 1,
        ...fields,
      });
      id = created['tasks'].single['id'];
      if (items.isEmpty) return;
      // Only the initial inventory is seeded. All changes and retries then
      // go through the same API as the phone and desktop review queue.
      final session = sessions.build();
      final account = (await Account.db.findFirstRow(
        session,
        where: (row) => row.agentKey.equals(key),
      ))!;
      final game = jsonDecode(account.game ?? '{}') as Json;
      game['inventory'] = items;
      account.game = jsonEncode(game);
      await Account.db.updateRow(session, account);
    }

    Future<List<Json>> modifiers() async {
      final session = sessions.build();
      final account = (await Account.db.findFirstRow(
        session,
        where: (row) => row.agentKey.equals(key),
      ))!;
      final rows = await Receipt.db.find(
        session,
        where: (row) =>
            row.owner.equals(account.id) & row.modifierDay.notEquals(null),
        orderBy: (row) => row.id,
      );
      return [
        for (final row in rows)
          {'day': row.modifierDay, ...jsonDecode(row.modifierUse!) as Json},
      ];
    }

    void advance([int days = 1]) {
      now = now.add(Duration(days: days));
    }

    Future<String> submit() async {
      await desktop('state');
      final state = await ios('photo', {
        'taskId': id,
        'image': image,
        'requestId': uid(),
      });
      return state['reviews'].last['id'];
    }

    Future<Json> decide(
      String review, {
      bool retry = false,
      bool accept = true,
    }) async {
      final job = await desktop('claim', {
        'reviewId': review,
        'selected': true,
      });
      expect(job['reviewId'], review);
      final fields = {
        'reviewId': review,
        'lease': job['lease'],
        'status': accept ? 'approved' : 'rejected',
        if (!accept) 'message': 'Incomplete',
        'requestId': uid(),
      };
      final result = await desktop('result', fields);
      if (retry) await desktop('result', fields);
      return result;
    }

    Future<Json> apply(String item, {int? balance, bool retry = false}) async {
      final fields = {
        'item': item,
        'requestId': uid(),
        if (item.startsWith('boost') || item == 'shieldBronze')
          'habitIds': [id],
        'expectedCentiseconds': ?balance,
      };
      final result = await ios('modifier', fields);
      if (retry) await ios('modifier', fields);
      return result;
    }

    void expectHabit(
      Json state, {
      required int percent,
      required int days,
      int shields = 0,
    }) {
      final task = state['tasks'].single;
      expect(task['id'], id);
      expect(task['streakPercent'], percent);
      expect(task['streakDays'], days);
      expect(task['shields'], shields);
    }

    List<Json> pending(Json game, String source) => (game['chests'] as List)
        .cast<Json>()
        .where((c) => c['habitId'] == id && c['source'] == source)
        .toList();

    test(
      'late approvals keep the original targets and replay a boost that crosses a chest',
      () async {
        await create(
          fields: {'dailyTarget': 1, 'dailyLimit': 2},
          items: {'boost2': 1, 'next2': 1},
        );
        await decide(await submit());
        advance();
        expectHabit(await ios('state'), percent: 1, days: 1);
        await apply('next2');
        final first = await submit();
        final second = await submit();
        now = now.add(const Duration(minutes: 4));
        expectHabit(await ios('state'), percent: 0, days: 0);
        await ios('editTask', {
          'taskId': id,
          'dailyQuota': 4,
          'dailyTarget': 3,
        });
        await apply('boost2', retry: true);
        expectHabit(await ios('state'), percent: 2, days: 0);
        expect(pending(await ios('game'), 'streak'), isEmpty);

        // The boost now applies to 2%, not 0%. It crosses 3% even though the
        // ordinary daily settlement (1% -> 2%) did not cross a chest.
        final partial = await decide(first, retry: true);
        expectHabit(partial, percent: 4, days: 2);
        expect(partial['bonus']['balanceCentiseconds'], 180 + 180 * 2 * 2);
        final firstGame = await ios('game');
        final milestone = pending(firstGame, 'streak').single;
        expect(milestone['day'], '2026-12-30');
        expect(milestone['target'], 3);
        expect(pending(firstGame, 'limit'), isEmpty);

        final complete = await decide(second, retry: true);
        expectHabit(complete, percent: 4, days: 2);
        expect(complete['bonus']['balanceCentiseconds'], 180 + 360 * 2 * 2);
        expect(complete['tasks'].single['dailyDone'], 0);
        expect(complete['tasks'].single['dailyTarget'], 3);
        expect(complete['tasks'].single['dailyQuota'], 4);
        expect(
          complete['tickets'].where(
            (t) => t['taskId'] == id && t['day'] == '2026-12-29',
          ),
          hasLength(2),
        );

        final settled = await ios('game');
        expect(pending(settled, 'streak'), [milestone]);
        expect(
          pending(
            settled,
            'goal',
          ).where((c) => c['day'] == '2026-12-29').single['target'],
          1,
        );
        final limit = pending(settled, 'limit').single;
        expect(limit['target'], 2);
        expect(limit['day'], '2026-12-29');
        expect(settled['inventory'], isEmpty);
        expect((await desktop('game'))['chests'], settled['chests']);
        final uses = await modifiers();
        expect(uses.map((u) => u['item']), ['next2', 'boost2']);
        expect(uses.map((u) => u['day']), ['2026-12-29', '2026-12-30']);
        expect(uses.last['habitIds'], [id]);
        expect(DateTime.parse(uses.last['usedAt']), now);
        expect((await ios('state'))['bonus'], complete['bonus']);
      },
    );

    test(
      'a returned shield survives quota days and covers the next real absence',
      () async {
        await create(fields: {'weeklyQuota': 2}, items: {'shieldBronze': 1});
        await decide(await submit());
        advance();
        await apply('shieldBronze');
        final pending = await submit();
        advance(6); // Next Monday. The last weekly slot was held until Sunday.
        expectHabit(await ios('state'), percent: 1, days: 1);
        final restored = await decide(pending, retry: true);
        expectHabit(restored, percent: 2, days: 2, shields: 1);
        expect(restored['bonus']['balanceCentiseconds'], 180 + 360);
        expect(restored['tasks'].single['weeklyDone'], 0);
        expect((await ios('game'))['inventory'], isEmpty);
        advance();
        expectHabit(await ios('state'), percent: 2, days: 2);
        advance();
        expectHabit(await ios('state'), percent: 0, days: 0);
      },
    );

    test(
      'a subsequent unprotected miss still resets a corrected boost',
      () async {
        await create(items: {'boost2': 1, 'shieldBronze': 1});
        await decide(await submit());
        advance();
        final pendingPhoto = await submit();
        advance();
        await apply('boost2');
        advance(); // Yesterday was genuinely missed. This shield comes too late.
        await apply('shieldBronze');
        final corrected = await decide(pendingPhoto);
        expectHabit(corrected, percent: 0, days: 0, shields: 1);
        final game = await ios('game');
        expect(pending(game, 'streak').single['target'], 3);
        expect(pending(game, 'streak').single['day'], '2026-12-30');
        expect(game['inventory'], isEmpty);
      },
    );

    for (final multiplier in ['none', 'before', 'between']) {
      test(
        'moving a shield to an earlier miss never pays a later correction twice (multiplier: $multiplier)',
        () async {
          await create(
            fields: {'dailyTarget': 1},
            items: {
              'shieldBronze': 1,
              'boost2': 1,
              if (multiplier != 'none') 'current150': 1,
            },
          );
          final first = await submit();
          advance();
          await apply('shieldBronze'); // Day 2 at 0% leaves the shield intact.
          advance();
          await apply('boost2');
          await decide(await submit());
          advance();
          final fourth = await submit();
          advance();
          await decide(await submit());
          advance();
          final provisional = await ios('state');
          expectHabit(provisional, percent: 4, days: 2);
          expect(provisional['bonus']['balanceCentiseconds'], 180 * (3 + 4));

          if (multiplier == 'before') await apply('current150', balance: 1260);
          // Day 2 now consumes the shield, so day 4 temporarily resets the
          // streak. The corrected history is worth 180 * (1 + 4 + 1), less
          // than the amount already credited when day 4 was protected.
          expectHabit(await decide(first, retry: true), percent: 1, days: 1);
          if (multiplier == 'between') await apply('current150', balance: 1260);
          final restored = await decide(fourth, retry: true);
          expectHabit(restored, percent: 6, days: 4);
          expect(
            restored['bonus']['balanceCentiseconds'],
            (multiplier == 'none' ? 180 : 270) * (1 + 4 + 5 + 6),
          );
          expect((await ios('state'))['bonus'], restored['bonus']);
          expect((await ios('game'))['inventory'], isEmpty);
        },
      );
    }

    test(
      'each balance multiplier applies only to credit earned before its activation',
      () async {
        await create(items: {'current200': 1, 'current150': 1});
        await decide(await submit());
        advance();
        final delayed = await submit();
        advance();
        await apply('current200', balance: 180, retry: true);
        await decide(await submit());
        advance();
        await apply('current150', balance: 540);
        expect((await ios('state'))['bonus']['balanceCentiseconds'], 810);

        final restored = await decide(delayed, retry: true);
        expectHabit(restored, percent: 3, days: 3);
        // Day 2 was already due when x2 was used. Day 3 only gets x1.5.
        expect(
          restored['bonus']['balanceCentiseconds'],
          ((180 + 360) * 2 + 540) * 3 ~/ 2,
        );
        final uses = await modifiers();
        expect(uses.map((u) => u['item']), ['current200', 'current150']);
        expect(uses.map((u) => u['balanceBefore']), [180, 540]);
        expect((await ios('state'))['bonus']['balanceCentiseconds'], 2430);
        expect((await ios('game'))['inventory'], isEmpty);
      },
    );

    test(
      'two approvals in reverse order round the corrected 150% balance only once',
      () async {
        await create(
          fields: {'dailyTarget': 1, 'dailyLimit': 2, 'rewardSeconds': 181},
          items: {'current150': 1},
        );
        for (var i = 0; i < 2; i++) {
          await decide(await submit());
          advance();
        }
        final first = await submit();
        final second = await submit();
        advance();
        // 181 + 362 = 543. The original 814.5cs was rounded up to 815.
        final initial = await apply('current150', balance: 543);
        expect(initial['bonus']['balanceCentiseconds'], 815);
        final once = await decide(second);
        // (543 + 543) * 1.5, not two separate roundings to 815.
        expect(once['bonus']['balanceCentiseconds'], 1629);
        final both = await decide(first, retry: true);
        expect(both['bonus']['balanceCentiseconds'], 2444);
        expectHabit(both, percent: 3, days: 3);
        expect((await ios('state'))['bonus'], both['bonus']);
        expect((await modifiers()).single['balanceBefore'], 543);
      },
    );

    for (final beforeNextSync in [true, false]) {
      test(
        'moving a claimed threshold later in the same streak keeps its grant (before next sync: $beforeNextSync)',
        () async {
          await create(items: {'shieldBronze': 1});
          final first = await submit();
          advance();
          await apply('shieldBronze');
          advance();
          await decide(await submit()); // Day 3 starts a streak.
          advance(2); // The shield provisionally covers day 4.
          for (var i = 0; i < (beforeNextSync ? 2 : 3); i++) {
            await decide(await submit());
            advance();
          }
          final original = beforeNextSync ? 3 : 4;
          expectHabit(await ios('state'), percent: original, days: original);
          final chest = pending(await ios('game'), 'streak').single;
          expect(chest['target'], 3);
          expect(chest['day'], '2027-01-03'); // Day 7.
          await ios('openChest', {'id': chest['id'], 'requestId': uid()});

          // The shield now covers day 2. Day 4 resets the streak and the
          // same 3% milestone moves to day 8, after its original grant.
          final repaired = await decide(first, retry: true);
          if (beforeNextSync) {
            expectHabit(repaired, percent: 2, days: 2);
            expect(pending(await ios('game'), 'streak'), isEmpty);
            await decide(await submit());
            advance();
          }
          expectHabit(await ios('state'), percent: 3, days: 3);
          expect(pending(await ios('game'), 'streak'), isEmpty);
          final grants = await ChestGrant.db.find(
            sessions.build(),
            where: (c) =>
                c.habitId.equals(id) &
                c.source.equals('streak') &
                c.target.equals(3),
          );
          expect(grants.single.key, chest['id']);
          expect(grants.single.openedAt, isNotNull);
        },
      );
    }

    test(
      'moving a claimed threshold earlier never pays it twice, but a new streak can',
      () async {
        await create();
        final first = await submit();
        for (var i = 0; i < 3; i++) {
          advance();
          await decide(await submit());
        }
        advance();
        final chest = pending(await ios('game'), 'streak').single;
        expect(chest['target'], 3);
        await ios('openChest', {'id': chest['id'], 'requestId': uid()});
        expectHabit(await decide(first, retry: true), percent: 4, days: 4);
        expect(pending(await ios('game'), 'streak'), isEmpty);
        Future<int> granted() => ChestGrant.db.count(
          sessions.build(),
          where: (c) =>
              c.habitId.equals(id) &
              c.source.equals('streak') &
              c.target.equals(3),
        );
        expect(await granted(), 1);
        advance(); // Missed day 5, beginning a separate streak.
        expectHabit(await ios('state'), percent: 0, days: 0);
        for (var i = 0; i < 3; i++) {
          await decide(await submit());
          advance();
        }
        expectHabit(await ios('state'), percent: 3, days: 3);
        final earned = pending(await ios('game'), 'streak').single;
        expect(earned['target'], 3);
        expect(earned['id'], isNot(chest['id']));
        expect(await granted(), 2);
      },
    );

    test(
      'upgrade repairs an already approved day and keeps pre-journal boosts',
      () async {
        await create();
        await decide(await submit());
        advance();
        await decide(await submit());
        advance();
        expectHabit(await ios('state'), percent: 2, days: 2);

        // Legacy state: the photo and both tickets were saved, but the last
        // settlement still says missed. A +2 was used after that reset.
        final session = sessions.build();
        final account = (await Account.db.findFirstRow(
          session,
          where: (a) => a.agentKey.equals(key),
        ))!;
        final game = jsonDecode(account.game!) as Json;
        game.remove('reviewHistory');
        account.game = jsonEncode(game);
        await Account.db.updateRow(session, account);
        await session.db.unsafeQuery('''
        UPDATE dt_amethyst_day SET outcome='missed', gross=0, "limitDone"=false
        WHERE task=(SELECT id FROM dt_task WHERE uid=@id) AND day='2026-12-29'
      ''', parameters: QueryParameters.named({'id': id}));
        await session.db.unsafeQuery('''
        UPDATE dt_ticket SET "bonusCentiseconds"=180, seconds=1
        WHERE owner=@owner AND "bonusCentiseconds" IS NOT NULL
      ''', parameters: QueryParameters.named({'owner': account.id!}));
        for (var i = 0; i < 2; i++) {
          final repaired = await ios('state');
          expectHabit(repaired, percent: 4, days: 2);
          expect(repaired['bonus']['balanceCentiseconds'], 540);
          expect(
            repaired['events'].where((t) => t['taskId'] == id),
            hasLength(2),
          );
          expect(pending(await ios('game'), 'streak').single['target'], 3);
        }
      },
    );

    test(
      'a rejected proof keeps the reset and cannot award a bonus or chest',
      () async {
        await create();
        await decide(await submit());
        advance();
        final denied = await submit();
        advance();
        final before = await ios('game');
        final result = await decide(denied, accept: false, retry: true);
        expectHabit(result, percent: 0, days: 0);
        expect(result['bonus']['balanceCentiseconds'], 180);
        expect((await ios('game'))['chests'], before['chests']);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
