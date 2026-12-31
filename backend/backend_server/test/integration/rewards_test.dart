import 'dart:io';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart'
    show Account, ChestGrant, Receipt;
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';

import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Rewards', (sessions, _) {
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
        (await (fields['kind'] == 'video' ? desktop : ios)('create', {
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

    void advance([int days = 1]) {
      now = now.add(Duration(days: days));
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

    List<Json> pending(Json game, String source) => (game['chests'] as List)
        .cast<Json>()
        .where((c) => c['source'] == source)
        .toList();
    Json objective(Json game, String id) =>
        (game['objectives'] as List).singleWhere((o) => o['id'] == id);

    test(
      'staged cold load matches the full snapshot and never exposes keys early',
      () async {
        final id = await create();
        await log(id);
        final wallet = await ios('wallet');
        final habits = await ios('habitState');
        final analytics = await ios('analytics');
        final settings = await ios('preferences');
        final full = await ios('state', {'reviewPreview': true});
        expect(wallet['tasks'], isEmpty);
        expect(habits['tasks'], full['tasks']);
        expect(habits['events'], isEmpty);
        expect(habits['agentKey'], isNull);
        expect(analytics['events'], full['events']);
        for (final key in ['apiId', 'email', 'agentKey']) {
          expect(settings[key], full[key]);
        }
        for (final route in [
          'wallet',
          'habitState',
          'analytics',
          'preferences',
          'game',
        ]) {
          await expectLater(
            send(route, {'platform': 'ios'}),
            fails('unauthorized'),
          );
        }
      },
    );

    test(
      'passive Mac refreshes cannot earn login days or daily chests',
      () async {
        Future<Json> poll() => desktop('game', {'visit': false});
        for (var i = 0; i < 3; i++) {
          final idle = await poll();
          expect(pending(idle, 'free'), isEmpty);
          expect(objective(idle, 'login')['value'], 0);
          advance();
        }
        final opened = await ios('game', {'visit': true});
        expect(pending(opened, 'free'), hasLength(1));
        expect(objective(await poll(), 'login')['value'], 1);
        advance();
        expect(pending(await poll(), 'free'), hasLength(1));
        advance();
        final back = await desktop('game', {'visit': true});
        expect(pending(back, 'free'), hasLength(2));
        expect(objective(back, 'login')['value'], 1);
      },
    );

    test(
      'all weighted intervals, including both endpoints, match the catalog',
      () {
        final count = <String, int>{};
        for (var i = 0; i < 83200; i++) {
          count.update(itemAt(i), (n) => n + 1, ifAbsent: () => 1);
        }
        expect(count, rewardWeights);
        expect(count.length, 26);
        expect(() => itemAt(83200), throwsRangeError);
        expect(() => itemAt(-1), throwsRangeError);
        expect(badgeTracks.values.expand((e) => e.keys).length, 90);
      },
    );

    test(
      'fast path omits secrets, events, reviews and task bodies, preserving tickets',
      () async {
        final id = await create();
        await log(id);
        final result = await ios('wallet');
        expect(result['tickets'].single['taskTitle'], 'Read');
        for (final key in ['tasks', 'reviews', 'events', 'apiId', 'email']) {
          expect(result[key], isEmpty);
        }
        expect(result.containsKey('agentKey'), isFalse);
        expect((await ios('state'))['events'], hasLength(1));
      },
    );

    test(
      'preparing a legacy chest is read-only and shares the opening receipt',
      () async {
        final db = sessions.build();
        final game = await ios('game');
        final free = pending(game, 'free').single;
        expect(free.containsKey('item'), isFalse);
        final id = free['id'] as String;
        final fields = {'id': id, 'requestId': uid()};
        Future<Account> user() async => (await Account.db.findFirstRow(
          db,
          where: (a) => a.agentKey.equals(key),
        ))!;
        final owner = (await user()).id!;
        Future<ChestGrant> grant() async => (await ChestGrant.db.findFirstRow(
          db,
          where: (g) => g.owner.equals(owner) & g.key.equals(id),
        ))!;
        Future<int> receipts() =>
            Receipt.db.count(db, where: (r) => r.owner.equals(owner));
        final original = await grant();
        expect(original.item, isIn(rewardWeights.keys));
        // Old pending grants had no item until a game sync updated them.
        original.item = null;
        await ChestGrant.db.updateRow(db, original);
        expect(await ios('game'), game);
        final assigned = (await grant()).item;
        expect(assigned, isIn(rewardWeights.keys));
        final before = await user();
        final previousReceipts = await receipts();
        advance();
        // No desktop heartbeat, midnight settlement, inventory or receipt.
        final preview = await desktop('prepareChest', fields);
        expect(preview, {'item': assigned});
        expect(await ios('prepareChest', fields), preview);
        expect(
          await ios('prepareChest', {'id': id, 'requestId': uid()}),
          preview,
        );
        final after = await user();
        expect(after.desktopAt, before.desktopAt);
        expect(after.bonusDay, before.bonusDay);
        expect(after.game, before.game);
        expect(await receipts(), previousReceipts);
        expect((await grant()).openedAt, isNull);
        final confirmed = await ios('openChest', fields);
        expect(confirmed['item'], assigned);
        expect(await ios('prepareChest', fields), preview);
        expect((await ios('openChest', fields))['item'], assigned);
        expect(await receipts(), previousReceipts + 1);
        expect((await grant()).openedAt, now);
        await expectLater(
          desktop('prepareChest', fields),
          fails('chest_unavailable'),
        );
        await expectLater(
          ios('prepareChest', {...fields, 'id': 'another'}),
          fails('request_id_conflict'),
        );
      },
    );

    test('preparing a chest requires its owner and a request ID', () async {
      final id = pending(await ios('game'), 'free').single['id'];
      final fields = {'platform': 'ios', 'id': id, 'requestId': uid()};
      await expectLater(send('prepareChest', fields), fails('unauthorized'));
      await expectLater(
        agent('prepareChest', {'id': id}),
        fails('unauthorized'),
      );
      await expectLater(
        ios('prepareChest', {'id': id, 'requestId': 'bad'}),
        fails('invalid_requestId'),
      );
      final other = (await send('register', {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'Etc/UTC',
        'platform': 'ios',
      }))['token'];
      try {
        await expectLater(
          send('prepareChest', fields, other),
          fails('chest_unavailable'),
        );
      } finally {
        await send('delete', {'platform': 'ios', 'confirm': true}, other);
      }
    });

    test(
      'daily selection is stable across devices and each grant pays only once',
      () async {
        final first = await ios('game');
        final same = await desktop('game');
        expect(first['objectives'], same['objectives']);
        expect(
          (first['objectives'] as List).where((o) => o['daily']),
          hasLength(4),
        );
        final id = pending(first, 'free').single['id'];
        final fields = {'id': id, 'requestId': uid()};
        final item = await ios('openChest', fields);
        expect(rewardWeights.containsKey(item['item']), isTrue);
        expect((await ios('openChest', fields))['item'], item['item']);
        expect(objective(item, 'opened')['value'], 1);
        expect(pending(item, 'opened'), hasLength(1));
        expect(pending(item, 'free'), isEmpty);
        await expectLater(
          desktop('openChest', {'id': id, 'requestId': uid()}),
          fails('chest_unavailable'),
        );
        await expectLater(
          ios('openChest', {'id': 'unknown', 'requestId': uid()}),
          fails('chest_unavailable'),
        );
        final next = await desktop('game');
        expect(next['inventory'], item['inventory']);
        if ((item['item'] as String).startsWith('ticket')) {
          expect((await ios('wallet'))['tickets'].single['taskId'], 'drop');
          expect(next['unseen'], isEmpty);
        } else {
          expect(next['unseen'][item['item']], 1);
          final stale = await desktop('seenItems', {'version': 0});
          expect(stale['unseen'], isNotEmpty);
          final seen = await ios('seenItems', {
            'version': item['unseenVersion'],
          });
          expect(seen['unseen'], isEmpty);
          expect((await desktop('game'))['unseen'], isEmpty);
        }
        advance();
        expect(pending(await ios('game'), 'free').single['id'], isNot(id));
        advance();
        expect(pending(await ios('game'), 'login'), hasLength(1));
        advance(2);
        expect(pending(await ios('game'), 'login'), hasLength(1));
      },
    );

    test(
      'concurrent draws on the same chest and copied keys cannot double pay',
      () async {
        await create();
        final game = await desktop('game');
        final id = pending(game, 'habits').single['id'];
        Future<String> take(String platform) async {
          try {
            final response = await send('openChest', {
              'requestId': uid(),
              'platform': platform,
              'id': id,
            }, platform == 'mac' ? mac : phone);
            return response['item'];
          } on Failure catch (e) {
            return e.code;
          }
        }

        final previews = await Future.wait([
          ios('prepareChest', {'id': id, 'requestId': uid()}),
          desktop('prepareChest', {'id': id, 'requestId': uid()}),
        ]);
        expect(previews.first, previews.last);
        final results = await Future.wait([take('ios'), take('mac')]);
        expect(results.where(rewardWeights.containsKey), [
          previews.first['item'],
        ]);
        expect(results, contains('chest_unavailable'));
        expect(objective(await ios('game'), 'opened')['value'], 1);
        await expectLater(
          send('game', {'platform': 'ios'}),
          fails('unauthorized'),
        );
        await expectLater(
          agent('openChest', {'id': id}),
          fails('unauthorized'),
        );
      },
    );

    test(
      'MCP completions after the last visit earn the original daily missions',
      () async {
        final id = await create();
        final day = (await ios('game'))['day'];
        await log(id);
        advance(3);
        final next = await desktop('game');
        for (final source in [
          'free',
          'habitDone',
          'habitLimit',
          'habitRepeat',
        ]) {
          expect(
            pending(next, source).where((c) => c['day'] == day),
            hasLength(1),
          );
        }
        expect(pending(next, 'free'), hasLength(2));
        expect((await ios('game'))['chests'], next['chests']);
      },
    );

    test(
      'a late approval earns archived missions after opening the free chest',
      () async {
        now = DateTime.utc(2026, 12, 29, 2, 58);
        await desktop('state');
        final id = await create({'kind': 'video', 'question': 'Practice?'});
        final first = await ios('game');
        await ios('openChest', {
          'id': pending(first, 'free').single['id'],
          'requestId': uid(),
        });
        final job = await desktop('video', {'taskId': id, 'seconds': 75});
        now = now.add(const Duration(minutes: 3));
        final next = await ios('game');
        expect(pending(next, 'habitLimit'), isEmpty);
        await ios('reward', {
          'taskId': id,
          'rewardSeconds': 180,
          'dailyLimit': 2,
        });
        await ios('editTask', {
          'taskId': id,
          'dailyQuota': 3,
          'dailyTarget': 1,
        });
        await desktop('result', {
          'reviewId': job['reviewId'],
          'lease': job['lease'],
          'status': 'approved',
        });
        final paid = await ios('game');
        for (final source in ['habitDone', 'habitLimit', 'habitRepeat']) {
          expect(pending(paid, source).single['day'], first['day']);
        }
        expect(pending(paid, 'free').single['day'], next['day']);
        expect(pending(paid, 'limit').single['target'], 1);
        expect(pending(paid, 'goal'), isEmpty);
        expect((await desktop('game'))['chests'], paid['chests']);
      },
    );

    test('lowering a quota cannot award a past limit on late review', () async {
      now = DateTime.utc(2026, 12, 29, 2, 58);
      await desktop('state');
      final id = await create({
        'kind': 'video',
        'question': 'Practice?',
        'dailyQuota': 2,
      });
      final first = await ios('game');
      final job = await desktop('video', {'taskId': id, 'seconds': 75});
      now = now.add(const Duration(minutes: 3));
      await ios('editTask', {'taskId': id, 'dailyQuota': 1});
      await desktop('result', {
        'reviewId': job['reviewId'],
        'lease': job['lease'],
        'status': 'approved',
      });
      final paid = await ios('game');
      expect(pending(paid, 'habitDone').single['day'], first['day']);
      expect(pending(paid, 'habitLimit'), isEmpty);
      expect(pending(paid, 'limit'), isEmpty);
    });

    test(
      'pre-Amethyst videos count approvals beyond 37 days and ignore reservations',
      () async {
        now = DateTime.utc(2026, 10, 4, 12);
        await desktop('state');
        final id = await create({
          'kind': 'video',
          'question': 'Practice?',
          'unitSeconds': 60,
          'rewardSeconds': 30,
          'dailyLimit': 150,
          'dailyTarget': 120,
        });
        final event = {'taskId': id, 'seconds': 300};
        final job = await desktop('video', event);
        await desktop('result', {
          'reviewId': job['reviewId'],
          'lease': job['lease'],
          'status': 'approved',
        });
        now = DateTime.utc(2026, 12, 5, 2, 58);
        await desktop('video', event);
        // The second video is still in review at first sync after midnight.
        now = now.add(const Duration(minutes: 3));
        final after = await ios('game');
        expect(pending(after, 'goal').single['day'], '2026-10-04');
        expect(pending(after, 'limit').single['day'], '2026-10-04');
      },
    );

    for (final sameDay in [true, false]) {
      test(
        'quota-blocked usage earns no chest, same day sync = $sameDay',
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
          await ios('usage', {
            'taskId': id,
            'day': '2026-12-28',
            'seconds': 60,
          });
          advance();
          await ios('usage', {
            'taskId': id,
            'day': '2026-12-29',
            'seconds': 300,
          });
          if (sameDay) {
            final game = await ios('game');
            expect(pending(game, 'goal').single['day'], '2026-12-28');
            expect(pending(game, 'habitTime'), isEmpty);
            expect(pending(game, 'habitGoal'), isEmpty);
          }
          advance();
          final game = await ios('game');
          expect(pending(game, 'goal').single['day'], '2026-12-28');
          expect(pending(game, 'habitTime'), isEmpty);
          expect(pending(game, 'habitGoal'), isEmpty);
        },
      );
    }

    test(
      'only a confirmed claim marks the current habit stop as collected',
      () async {
        final id = await create({'dailyTarget': 1, 'dailyLimit': 2});
        await log(id);
        final game = await ios('game');
        expect(game['claimedHabits'], isEmpty);
        final confirmed = await desktop('openChest', {
          'id': pending(game, 'goal').single['id'],
          'requestId': uid(),
        });
        expect(confirmed['claimedHabits'][id], ['goal']);
        expect((await ios('game'))['claimedHabits'][id], ['goal']);
        advance();
        expect((await ios('game'))['claimedHabits'], isEmpty);
      },
    );

    test(
      'retroactive goals, limit, historic streak, synchronous records and daily trails',
      () async {
        final ids = [
          for (var i = 0; i < 3; i++)
            await create({'dailyTarget': 1, 'dailyLimit': 2}),
        ];
        for (var day = 0; day < 22; day++) {
          for (final id in ids) {
            await log(id);
            await log(id);
          }
          advance();
        }
        final g = await ios('game');
        expect(pending(g, 'goal'), hasLength(66));
        expect(pending(g, 'limit'), hasLength(66));
        expect(
          pending(g, 'streak').where((c) => c['habitId'] != null),
          hasLength(21),
        );
        expect(pending(g, 'habits'), hasLength(6));
        expect(pending(g, 'streak3'), hasLength(10));
        expect((await desktop('game'))['chests'], g['chests']);
        final oldest = pending(g, 'goal').first;
        final claimed = await desktop('openChest', {
          'id': oldest['id'],
          'requestId': uid(),
        });
        expect(pending(claimed, 'goal'), hasLength(65));
        advance();
        expect(pending(await ios('game'), 'goal'), hasLength(65));
      },
    );

    test(
      'equal goal and cap give one grant and edits cannot mint duplicates',
      () async {
        final id = await create({'dailyTarget': 1, 'dailyLimit': 1});
        await log(id);
        final g = await ios('game');
        expect(pending(g, 'goal'), hasLength(1));
        expect(pending(g, 'limit'), isEmpty);
        advance();
        final result = await desktop('game');
        expect(pending(result, 'goal'), hasLength(1));
        expect(pending(result, 'limit'), isEmpty);
        await ios('deleteTask', {'taskId': id, 'confirm': true});
        await create();
        final recreated = await ios('game');
        expect(pending(recreated, 'goal'), hasLength(1));
        expect(objective(recreated, 'habits')['value'], 2);
      },
    );

    test(
      'plan dates use the account civil day, stats and blocked events record best counts',
      () async {
        for (var i = 0; i < 3; i++) {
          await agent('plannerCreate', {
            'title': 'Plan',
            'description': 'Read a book',
            'question': 'Did you read a book?',
            'rewardSeconds': 180,
          });
          final g = await ios('game');
          expect(objective(g, 'plans')['value'], i + 1);
          advance();
        }
        final g = await desktop('gameEvent', {'insights': true, 'blocked': 8});
        expect(pending(g, 'planDays'), hasLength(1));
        expect(pending(g, 'insights'), hasLength(1));
        expect(pending(g, 'blocked'), hasLength(3));
        expect(
          pending(await ios('gameEvent', {'blocked': 0}), 'blocked'),
          hasLength(3),
        );
        expect(pending(await ios('game'), 'plans'), hasLength(5));
      },
    );

    test(
      'existing unspent tickets get a full grace period, spent and bonus stay intact',
      () async {
        // Rebuild the last released schema under a unique search path. Run
        // each real migration, including constraints and version writes, in
        // the same test transaction without touching the app tables.
        const prior = '20261229030537733-amethyst-habit-icons';
        const last = '20261231210203728-modifier-history';
        final registry = await File(
          'migrations/migration_registry.txt',
        ).readAsLines();
        final upgrades = registry.sublist(
          registry.indexOf(prior) + 1,
          registry.indexOf(last) + 1,
        );
        expect(upgrades, hasLength(4));
        Future<String> statements(String path) async {
          final sql = (await File('migrations/$path').readAsString()).trim();
          expect(sql, startsWith('BEGIN;'));
          expect(sql, endsWith('COMMIT;'));
          return sql.substring('BEGIN;'.length, sql.length - 'COMMIT;'.length);
        }

        final original = await statements('$prior/definition.sql');
        final sql = (await Future.wait(
          upgrades.map((v) => statements('$v/migration.sql')),
        )).join('\n');
        final schema = 'upgrade_${uid().replaceAll('-', '')}';
        final db = sessions.build().db;
        await db.transaction((tx) async {
          await db.unsafeSimpleExecute('''
            CREATE SCHEMA "$schema";
            SET LOCAL search_path TO "$schema";
            $original
            INSERT INTO serverpod_auth_core_user ("createdAt","scopeNames",blocked)
              VALUES (now(), '[]', false);
            INSERT INTO dt_account ("authUserId",email,"apiId",timezone,"bonusDay","bonusEarned")
              SELECT id,'migration@example.com','fixture','UTC','2026-12-28',6100 FROM serverpod_auth_core_user;
            INSERT INTO dt_receipt (owner, "requestKey", signature, response)
              VALUES (1,'old-key','old-signature','{}');
            INSERT INTO dt_task (owner,uid,title,"streakPercent",description,kind,"rewardSeconds",
              "unitSeconds","goalSeconds","dailyLimit",question,"macApps","iosApps","createdAt")
              VALUES (1,'habit','Reading',12,'','api',180,0,0,1,'','[]','[]',now());
            INSERT INTO dt_amethyst_day (task,day,"dailyLimit",prior,outcome,gross)
              VALUES (1,'2026-12-28',1,11,'full',180);
            INSERT INTO dt_ticket (owner,uid,"taskId",seconds,"bonusCentiseconds","earnedAt",day,platform,"usedAt",targets)
              VALUES (1,'saved','habit',180,NULL,now()-interval '10 days','2026-12-18','ios',NULL,'{}'),
                     (1,'bonus','amethyst',61,6100,now(),'2026-12-29','amethyst',NULL,'{}'),
                     (1,'used','habit',300,NULL,now(),'2026-12-29','mac',now(),'{}');
            $sql
          ''', transaction: tx);
          final rows = await db.unsafeQuery('''
            SELECT seconds, "bonusCentiseconds", "usedAt" IS NOT NULL,
              "validUntil" - (now() AT TIME ZONE 'UTC') = interval '48 hours', paused, "consumedAt"
              FROM dt_ticket ORDER BY id
          ''', transaction: tx);
          expect(rows.map((r) => r.toList()), [
            [180, null, false, true, false, null],
            [61, 6100, false, null, false, null],
            [300, null, true, null, false, null],
          ]);
          final oldReceipt = await db.unsafeQuery('''
            SELECT "requestKey", signature, response, "modifierDay", "modifierUse"
            FROM dt_receipt WHERE owner=1
          ''', transaction: tx);
          expect(oldReceipt.single.toList(), [
            'old-key',
            'old-signature',
            '{}',
            null,
            null,
          ]);
          final history = await db.unsafeQuery('''
            SELECT "bonusEarned", "streakPercent", shields, prior, gross, multiplier, "chestLimit",
              (SELECT count(*) FROM dt_chest_grant), (SELECT version FROM serverpod_migrations WHERE module='backend')
              FROM dt_task t JOIN dt_account a ON a.id=t.owner JOIN dt_amethyst_day d ON d.task=t.id
          ''', transaction: tx);
          expect(history.single.toList(), [
            6100,
            12,
            0,
            11,
            180,
            1,
            null,
            0,
            last,
          ]);
          await db.unsafeSimpleExecute(
            'DROP SCHEMA "$schema" CASCADE;',
            transaction: tx,
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
