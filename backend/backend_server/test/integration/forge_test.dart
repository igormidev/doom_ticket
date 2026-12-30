import 'dart:convert';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart';
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Ticket lifecycle', (sessions, _) {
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
    Future<String> create([Json fields = const {}]) async =>
        (await ios('create', {
          'kind': 'api',
          'title': 'Practice',
          'rewardSeconds': 180,
          'dailyLimit': 1,
          ...fields,
        }))['tasks'].last['id'];
    Future<Json> log(String id) =>
        ios('habitCheck', {'taskId': id, 'requestId': uid()});
    Future<Json> earn([int seconds = 180]) async {
      final id = await create({'rewardSeconds': seconds});
      return (await log(id))['tickets'].first;
    }

    Matcher fails(String code) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', code));
    Json bonus(Json state) => (state['tickets'] as List).singleWhere(
      (t) => t['isAmethyst'] && t['usedAt'] == null,
    );
    Future<Json> useModifier(String item, [Json fields = const {}]) =>
        ios('modifier', {'requestId': uid(), 'item': item, ...fields});
    Future<Json> forge(List<Json> tickets, int expected, [String? request]) =>
        ios('forge', {
          'requestId': request ?? uid(),
          'expectedSeconds': expected,
          'ticketIds': tickets.map((t) => t['id']).toList(),
        });
    Future<void> seed(Map<String, int> items) async {
      // Seed earned inventory in this isolated test database only. Selection,
      // spending, account locking and retries still go through dispatch.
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

    setUp(() async {
      now = DateTime.utc(2027, 3, 13, 12);
      final credentials = {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'America/New_York',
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
      'a ticket expires at 48 real hours, without ending a session early',
      () async {
        final first = await earn();
        final second = await earn(300);
        final end = now.add(const Duration(hours: 48));
        expect(first['validUntil'], end.toIso8601String());
        expect(first['expiresAt'], isNull);
        now = end.subtract(const Duration(seconds: 1));
        await ios('use', {'ticketId': first['id']});
        now = end;
        final state = await ios('state');
        expect(state['tickets'].any((t) => t['id'] == second['id']), false);
        final active = state['tickets'].singleWhere(
          (t) => t['id'] == first['id'],
        );
        expect(
          active['expiresAt'],
          now.add(const Duration(seconds: 179)).toIso8601String(),
        );
        expect(
          state['events'].where((e) => e['ticketId'] == second['id']),
          hasLength(1),
        );
        await expectLater(
          desktop('use', {'ticketId': second['id']}),
          fails('expired_ticket'),
        );
        await seed({'extend1x48': 1});
        await expectLater(
          useModifier('extend1x48', {
            'ticketIds': [second['id']],
          }),
          fails('expired_ticket'),
        );
        final fresh = await earn();
        await useModifier('extend1x48', {
          'ticketIds': [fresh['id']],
        });
        expect(bonus(state)['validUntil'], isNull);
      },
    );

    test(
      'quick wallet omits history, agent credentials and review data',
      () async {
        final first = await earn();
        await ios('use', {'ticketId': first['id']});
        final second = await earn();
        final before = await ios('wallet');
        expect(before['tickets'], hasLength(2));
        expect(before['agentKey'], isNull);
        expect(before['apiId'], isEmpty);
        for (final name in ['tasks', 'events', 'reviews']) {
          expect(before[name], isEmpty);
        }
        expect(before['tickets'].first['taskTitle'], 'Practice');
        now = now.add(const Duration(minutes: 4));
        final later = await ios('wallet');
        expect(later['tickets'].single['id'], second['id']);
      },
    );

    test(
      'the forge weights original seconds, not the fees or the ticket count',
      () async {
        final a = await earn();
        now = now.add(const Duration(hours: 8));
        final b = await earn(300);
        await expectLater(forge([a], 165), fails('invalid_selection'));
        await expectLater(forge([a, a], 330), fails('invalid_selection'));
        await expectLater(
          forge([
            a,
            {'id': uid()},
          ], 330),
          fails('unknown_ticket'),
        );
        await expectLater(forge([a, b], 480), fails('forge_changed'));
        final request = uid();
        final results = await Future.wait([
          forge([a, b], 435, request),
          forge([a, b], 435, request),
        ]);
        final forged = results.first['tickets'].single;
        expect(results.last['tickets'].single, forged);
        expect(forged['taskId'], 'forge');
        expect(forged['seconds'], 435);
        // ((40 x 180 + 48 x 300) / 480) x 1.2 = 54h.
        expect(
          forged['validUntil'],
          now.add(const Duration(hours: 54)).toIso8601String(),
        );
        expect(results.first['events'].map((e) => e['seconds']), [300, 180]);
        await expectLater(
          desktop('use', {'ticketId': a['id']}),
          fails('already_used'),
        );
        await expectLater(forge([a, b], 435), fails('already_used'));
        await ios('use', {'ticketId': forged['id']});
        now = now.add(const Duration(days: 1));
        expect(bonus(await ios('state'))['centiseconds'], 480);
      },
    );

    test(
      'each metal uses its own fee, including ties and tiny rewards',
      () async {
        const fees = {
          1: 0,
          15: 14,
          180: 15,
          240: 30,
          300: 30,
          450: 60,
          600: 60,
          750: 90,
          900: 90,
          1350: 180,
          1800: 180,
        };
        final inputs = [for (final s in fees.keys) await earn(s)];
        final net = fees.entries.fold<int>(
          0,
          (sum, e) => sum + e.key - e.value,
        );
        final state = await forge(inputs, net);
        expect(state['tickets'].single['seconds'], net);
        final paid = await ios('use', {
          'ticketId': state['tickets'].single['id'],
        });
        expect(
          paid['tickets'].single['expiresAt'],
          now.add(Duration(seconds: net)).toIso8601String(),
        );
      },
    );

    test('gold and legendary upgrades last exactly 24 hours', () async {
      await seed({'forgeGold': 1, 'forgeLegend': 1});
      await useModifier('forgeGold');
      await expectLater(useModifier('forgeLegend'), fails('forge_active'));
      final first = await forge([await earn(), await earn()], 360);
      final a = first['tickets'].first;
      final b = await earn();
      now = now.add(const Duration(hours: 24));
      await expectLater(forge([a, b], 540), fails('forge_changed'));
      await useModifier('forgeLegend');
      final second = await forge([a, b], 585);
      final c = second['tickets'].first;
      expect(c['seconds'], 585);
      now = now.add(const Duration(hours: 24));
      final normal = await forge([c, await earn()], 690);
      expect(normal['tickets'].first['seconds'], 690);
    });

    test('concurrent use and forge can spend a source only once', () async {
      final a = await earn();
      final b = await earn();
      Future<String> observed(Future<Json> action) async {
        try {
          await action;
          return 'ok';
        } on Failure catch (f) {
          return f.code;
        }
      }

      expect(
        await Future.wait([
          observed(forge([a, b], 330)),
          observed(desktop('use', {'ticketId': a['id']})),
        ]),
        unorderedEquals(['ok', 'already_used']),
      );
      final state = await ios('state');
      expect(state['events'].where((e) => e['kind'] == 'earned'), hasLength(2));
    });

    test(
      'a transferred planner award cannot be undone or earned twice',
      () async {
        final item = (await ios('plannerCreate', {
          'title': 'Book a visit',
          'description': 'One-off',
          'question': 'Confirmation?',
          'requestId': uid(),
        }))['item'];
        Future<Json> mark(String status) => send('plannerSet', {
          'agentKey': key,
          'requestId': uid(),
          'id': item['id'],
          'status': status,
          if (status == 'completed') 'verified': true,
        });
        await mark('completed');
        final source = (await ios('state'))['tickets'].single;
        await forge([source, await earn()], 435);
        await expectLater(mark('open'), fails('reward_used'));
      },
    );

    test(
      'a pause refunds actual centiseconds once and allows a short resume',
      () async {
        await seed({'convert': 1});
        final a = await earn();
        final b = await earn();
        final deposit = await useModifier('convert', {
          'ticketIds': [a['id']],
        });
        final saved = bonus(deposit);
        await expectLater(forge([saved, b], 330), fails('bonus_not_allowed'));
        await expectLater(
          ios('pauseBonus', {'ticketId': b['id'], 'requestId': uid()}),
          fails('bonus_required'),
        );
        await ios('use', {'ticketId': saved['id']});
        final request = {'requestId': uid(), 'ticketId': saved['id']};
        await expectLater(
          desktop('pauseBonus', request),
          fails('wrong_platform'),
        );
        now = now.add(const Duration(milliseconds: 162345));
        final paused = await ios('pauseBonus', request);
        final remaining = bonus(paused);
        expect(remaining['centiseconds'], 1765);
        expect(remaining['paused'], true);
        expect(remaining['validUntil'], isNull);
        expect(bonus(await ios('pauseBonus', request)), remaining);
        await expectLater(
          ios('pauseBonus', {...request, 'requestId': uid()}),
          fails('timer_ended'),
        );
        expect(
          paused['events'].where((e) => e['kind'] == 'earned'),
          hasLength(2),
        );
        expect(
          paused['events'].firstWhere((e) => e['kind'] == 'used')['seconds'],
          163,
        );
        final resumed = await desktop('use', {'ticketId': remaining['id']});
        expect(bonus(resumed)['centiseconds'], 65);
        now = now.add(const Duration(seconds: 17));
        await expectLater(
          desktop('pauseBonus', {
            'ticketId': remaining['id'],
            'requestId': uid(),
          }),
          fails('timer_ended'),
        );
        expect(bonus(await ios('state'))['centiseconds'], 65);
      },
    );

    test(
      'conversion and current multipliers respect the displayed balance',
      () async {
        await seed({
          'convert': 1,
          'current150': 1,
          'current200': 1,
          'current300': 1,
        });
        final a = await earn(300);
        final ids = {
          'ticketIds': [a['id']],
        };
        await expectLater(
          useModifier('current150', {'expectedCentiseconds': 0}),
          fails('bonus_empty'),
        );
        await expectLater(
          useModifier('convert', {...ids, 'expectedCentiseconds': 1}),
          fails('bonus_changed'),
        );
        final first = await useModifier('convert', {
          ...ids,
          'expectedCentiseconds': 0,
        });
        expect(bonus(first)['centiseconds'], 30000);
        await expectLater(
          ios('use', {'ticketId': a['id']}),
          fails('already_used'),
        );
        await expectLater(
          useModifier('current200', {'expectedCentiseconds': 1}),
          fails('bonus_changed'),
        );
        var balance = 30000;
        for (final pct in [150, 200, 300]) {
          final result = await useModifier('current$pct', {
            'expectedCentiseconds': balance,
          });
          balance = balance * pct ~/ 100;
          expect(bonus(result)['centiseconds'], balance);
        }
        now = now.add(const Duration(days: 7));
        expect(bonus(await ios('state'))['centiseconds'], balance + 300);
      },
    );

    test(
      'extensions add to the deadline and never revive or duplicate tickets',
      () async {
        await seed({
          'extend1x48': 1,
          'extend3x48': 1,
          'extend1x168': 1,
          'extend3x168': 1,
        });
        final ids = [for (var i = 0; i < 4; i++) (await earn())['id']];
        await expectLater(
          useModifier('extend3x48', {'ticketIds': ids}),
          fails('invalid_selection'),
        );
        await expectLater(
          useModifier('extend3x48', {'ticketIds': ids.take(2).toList()}),
          fails('invalid_selection'),
        );
        await expectLater(
          useModifier('extend3x48', {
            'ticketIds': [ids.first, ids.first, ids.last],
          }),
          fails('invalid_selection'),
        );
        now = now.add(const Duration(hours: 5));
        for (final hours in [48, 168]) {
          await useModifier('extend1x$hours', {
            'ticketIds': [ids.first],
          });
          final state = await useModifier('extend3x$hours', {
            'ticketIds': ids.skip(1).toList(),
          });
          for (final t in state['tickets']) {
            final expected = DateTime.parse(
              t['earnedAt'],
            ).add(Duration(hours: hours == 48 ? 96 : 264));
            expect(t['validUntil'], expected.toIso8601String());
          }
        }
      },
    );

    test(
      'a queued multiplier applies to one local day, not the whole catch-up',
      () async {
        await seed({'next5': 1, 'next2': 1, 'next3': 1});
        final habit = await create();
        await log(habit);
        await useModifier('next5');
        expect((await desktop('game'))['nextBonus'], 5);
        await expectLater(useModifier('next2'), fails('bonus_pending'));
        // DST starts on the following day. The old offset is still in force at midnight.
        now = DateTime.utc(2027, 3, 14, 4, 59, 59);
        expect((await ios('state'))['bonus']['balanceCentiseconds'], 0);
        now = now.add(const Duration(seconds: 1));
        final first = await ios('state');
        expect(bonus(first)['centiseconds'], 900);
        expect(first['tasks'].single['streakPercent'], 1);
        expect((await desktop('game'))['nextBonus'], isNull);
        await log(habit);
        await useModifier('next2');
        now = now.add(const Duration(days: 3));
        expect(bonus(await ios('state'))['centiseconds'], 900 + 180 * 2 * 2);
        expect((await desktop('game'))['nextBonus'], isNull);
        await useModifier('next3');
        now = now.add(const Duration(days: 1));
        expect((await desktop('game'))['nextBonus'], isNull);
        await log(habit);
        now = now.add(const Duration(days: 1));
        expect(
          bonus(await ios('state'))['centiseconds'],
          900 + 180 * 2 * 2 + 180,
        );
      },
    );

    test(
      'boosts stop when the gap exceeds five and natural progress never lowers 22%',
      () async {
        await seed({'boost5': 5, 'boost1': 1, 'boost2': 1, 'boost3': 1});
        final primary = await create({'dailyLimit': 2});
        final targets = {
          'habitIds': [primary],
        };
        for (var i = 0; i < 4; i++) {
          await useModifier('boost5', targets);
        }
        final boosted = await useModifier('boost2', targets);
        expect(boosted['tasks'].single['streakPercent'], 22);
        await log(primary);
        await log(primary);
        now = now.add(const Duration(days: 1));
        final state = await ios('state');
        expect(state['tasks'].single['streakPercent'], 22);
        expect(bonus(state)['centiseconds'], 22 * 360);
        final second = await create();
        final third = await create();
        await expectLater(
          useModifier('boost3', targets),
          fails('streak_too_high'),
        );
        final target2 = {
          'habitIds': [second],
        };
        await useModifier('boost5', target2);
        final boundary = await useModifier('boost1', target2);
        expect(boundary['tasks'][1]['streakPercent'], 6);
        await expectLater(
          useModifier('boost3', target2),
          fails('streak_too_high'),
        );
        final thirdState = await useModifier('boost3', {
          'habitIds': [third],
        });
        expect(thirdState['tasks'].last['streakPercent'], 3);
        await log(primary);
        now = now.add(const Duration(days: 1));
        expect((await ios('state'))['tasks'].first['streakPercent'], 22);
        now = now.add(const Duration(days: 1));
        expect((await ios('state'))['tasks'].first['streakPercent'], 0);
      },
    );

    test(
      'shields stack, spare neutral and partial days and only prevent actual resets',
      () async {
        await seed({
          'shieldBronze': 1,
          'shieldSilver': 1,
          'shieldGold': 1,
          'shieldDiamond': 1,
        });
        final a = await create({'dailyLimit': 2});
        final b = await create({
          'weekdays': [6],
        });
        final c = await create();
        final d = await create();
        await log(a);
        await log(a);
        await log(b);
        await expectLater(
          useModifier('shieldBronze', {
            'habitIds': [a, b],
          }),
          fails('invalid_selection'),
        );
        await expectLater(
          useModifier('shieldSilver', {
            'habitIds': [a, b, c, d],
          }),
          fails('invalid_selection'),
        );
        await expectLater(
          useModifier('shieldSilver', {
            'habitIds': [a, b],
          }),
          fails('invalid_selection'),
        );
        await expectLater(
          useModifier('shieldSilver', {
            'habitIds': [a, a, b],
          }),
          fails('invalid_selection'),
        );
        await useModifier('shieldBronze', {
          'habitIds': [a],
        });
        await useModifier('shieldSilver', {
          'habitIds': [a, b, c],
        });
        await useModifier('shieldGold');
        final total = await useModifier('shieldDiamond');
        expect(total['tasks'].map((t) => t['shields']), [5, 4, 4, 3]);
        now = now.add(const Duration(days: 1));
        await log(a);
        now = now.add(const Duration(days: 1));
        final partial = await ios('state');
        expect(partial['tasks'].map((t) => t['shields']), [5, 4, 4, 3]);
        expect(partial['tasks'].map((t) => t['streakPercent']), [1, 1, 0, 0]);
        now = now.add(const Duration(days: 5));
        final shielded = await ios('state');
        expect(shielded['tasks'].map((t) => t['shields']), [0, 4, 4, 3]);
        expect(shielded['tasks'].first['streakPercent'], 1);
        now = now.add(const Duration(days: 1));
        final reset = await ios('state');
        expect(reset['tasks'].map((t) => t['streakPercent']), [0, 1, 0, 0]);
        expect(reset['tasks'][1]['shields'], 3);
      },
    );

    test(
      'late usage refunds a shield and replays the right multiplier and boosts once',
      () async {
        final id = await create({
          'kind': 'usage',
          'unitSeconds': 60,
          'rewardSeconds': 30,
          'dailyLimit': 60,
          'dailyTarget': 60,
          'apps': {
            'ios': ['test'],
          },
        });
        await seed({'boost2': 1, 'boost3': 1, 'shieldBronze': 1, 'next5': 1});
        final selected = {
          'habitIds': [id],
        };
        await useModifier('boost2', selected);
        await useModifier('shieldBronze', selected);
        await useModifier('next5');
        now = now.add(const Duration(days: 1));
        final missed = await ios('state');
        expect(missed['tasks'].single['streakPercent'], 2);
        expect(missed['tasks'].single['shields'], 0);
        await useModifier('boost3', selected);
        await ios('game');
        final report = {'taskId': id, 'day': '2027-03-13', 'seconds': 60};
        final late = await ios('usage', report);
        expect(late['tasks'].single['streakPercent'], 6);
        expect(late['tasks'].single['shields'], 1);
        expect(bonus(late)['centiseconds'], 30 * 3 * 5);
        final first = await ios('game');
        final goal = first['chests'].where(
          (g) =>
              g['habitId'] == id &&
              g['day'] == '2027-03-13' &&
              g['source'] == 'goal',
        );
        expect(goal, hasLength(1));
        final repeat = await ios('usage', report);
        expect(repeat['tasks'].single['shields'], 1);
        expect(repeat['tasks'].single['streakPercent'], 6);
        expect(bonus(repeat), bonus(late));
        expect((await ios('game'))['chests'], first['chests']);
        now = now.add(const Duration(days: 1));
        final next = await ios('state');
        expect(next['tasks'].single['shields'], 0);
        expect(next['tasks'].single['streakPercent'], 6);
      },
    );

    test(
      'duplicate modifiers are idempotent and other accounts cannot supply targets',
      () async {
        final foreign = (await send('register', {
          'email': '${uid()}@example.com',
          'password': secret(),
          'timezone': 'UTC',
          'platform': 'ios',
        }))['token'];
        Future<Json> other(String action, Json fields) =>
            send(action, {'platform': 'ios', ...fields}, foreign);
        try {
          final id = (await other('create', {
            'kind': 'api',
            'title': 'Other',
            'dailyLimit': 1,
            'rewardSeconds': 180,
          }))['tasks'].single['id'];
          final theirs = (await other('habitCheck', {
            'taskId': id,
            'requestId': uid(),
          }))['tickets'].single;
          final a = await earn();
          await seed({'shieldBronze': 1, 'extend1x48': 1});
          await expectLater(forge([a, theirs], 330), fails('unknown_ticket'));
          await expectLater(
            useModifier('shieldBronze', {
              'habitIds': [id],
            }),
            fails('unknown_task'),
          );
          await expectLater(
            useModifier('extend1x48', {
              'ticketIds': [theirs['id']],
            }),
            fails('unknown_ticket'),
          );
          final request = {
            'requestId': uid(),
            'ticketIds': [a['id']],
          };
          final results = await Future.wait([
            useModifier('extend1x48', request),
            useModifier('extend1x48', request),
          ]);
          for (final state in results) {
            expect(
              state['tickets'].single['validUntil'],
              now.add(const Duration(hours: 96)).toIso8601String(),
            );
          }
          await expectLater(
            useModifier('extend1x48', {
              'ticketIds': [a['id']],
            }),
            fails('item_unavailable'),
          );
          expect((await other('state', {}))['tickets'].single, theirs);
        } finally {
          await other('delete', {'confirm': true});
        }
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
