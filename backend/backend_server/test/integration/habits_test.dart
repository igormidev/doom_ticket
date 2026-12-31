import 'dart:convert';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:image/image.dart' as img;
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod(
    'Habit calendars and completion limits',
    (sessions, _) {
      late DateTime now;
      late String phone;
      late String mac;
      late String key;
      late String apiID;
      late Json login;
      setUpAll(() => initializeAuth(sessions.build().serverpod));

      Future<Json> send(String action, Json fields, [String token = '']) async {
        final session = sessions.build();
        final identity = token.isEmpty
            ? null
            : await AuthServices.instance.authenticationHandler(session, token);
        return dispatch(session, action, fields, identity, clock: () => now);
      }

      Future<Json> app(String action, [Json fields = const {}]) =>
          send(action, {'platform': 'ios', ...fields}, phone);
      Future<Json> desktop(String action, [Json fields = const {}]) =>
          send(action, {'platform': 'mac', ...fields}, mac);
      Future<Json> agent(String action, [Json fields = const {}]) =>
          send(action, {
            'agentKey': key,
            if (action != 'habitsToday') 'requestId': uid(),
            ...fields,
          });
      Future<Json> create([Json fields = const {}]) async =>
          (await app('create', {
            'title': 'Example',
            'kind': 'api',
            'rewardSeconds': 20,
            'dailyLimit': 1,
            ...fields,
          }))['tasks'].last;
      Future<Json> read() async => (await app('state'))['tasks'].single;
      Matcher fails(String code) =>
          throwsA(isA<Failure>().having((f) => f.code, 'code', code));

      setUp(() async {
        now = DateTime.utc(2026, 12, 28, 12); // Monday, São Paulo.
        login = {
          'email': '${uid()}@example.com',
          'password': secret(),
          'timezone': 'America/Sao_Paulo',
        };
        phone = (await send('register', {
          ...login,
          'platform': 'ios',
        }))['token'];
        final state = await app('state');
        key = state['agentKey'];
        apiID = state['apiId'];
      });
      tearDown(() async {
        await app('delete', {'confirm': true});
      });

      test(
        'one edit changes milestones and quotas without repricing or resetting progress',
        () async {
          final id = (await create({'dailyLimit': 2}))['id'];
          await app('habitCheck', {'taskId': id, 'requestId': uid()});
          final rate = await app('reward', {'taskId': id, 'rewardSeconds': 30});
          final patch = {
            'taskId': id,
            'dailyLimit': 3,
            'dailyTarget': 1,
            'weeklyQuota': 5,
            'requestId': uid(),
          };
          await app('editTask', patch);
          final edited = (await app('editTask', patch))['tasks'].single;
          expect(edited['pending'], rate['tasks'].single['pending']);
          expect(edited['weeklyQuota'], 5);
          expect(edited['dailyDone'], 1);
          expect(edited['dailyLimit'], 3);
          expect(edited['dailyTargetReached'], true);
          expect(edited['remaining'], 2);
          await expectLater(
            app('editTask', {
              'taskId': id,
              'dailyLimit': 101,
              'weeklyQuota': 4,
            }),
            fails('invalid_dailyLimit'),
          );
          expect((await read())['weeklyQuota'], 5);
          expect((await read())['dailyLimit'], 3);
        },
      );

      test(
        'a display target never spends a slot, and progress survives edits until local midnight',
        () async {
          final habit = await create({'dailyTarget': 2, 'dailyLimit': 3});
          final payload = {'taskId': habit['id']};
          expect(habit['dailyTarget'], 2);
          expect(habit['dailyTargetProgress'], 0);
          expect(habit['dailyTargetReached'], false);
          await agent('habitLog', payload);
          final twice = await send('complete', payload);
          expect(twice['dailyTargetProgress'], 2);
          expect(twice['dailyTargetReached'], true);
          expect(twice['canRecord'], true);
          expect(twice['remaining'], 1);
          final today = (await agent('habitsToday'))['habits'].single;
          expect(today['dailyTargetProgress'], 2);
          expect(today['availableToday'], true);
          final oldClientEdit = await app('editTask', {
            ...payload,
            'title': 'Updated',
          });
          expect(oldClientEdit['tasks'].single['dailyTarget'], 2);
          final third = await agent('habitLog', payload);
          expect(third['dailyTargetProgress'], 3);
          expect(third['canRecord'], false);
          await expectLater(agent('habitLog', payload), fails('daily_limit'));
          await app('editTask', {...payload, 'dailyTarget': 0});
          final reset = await read();
          expect(reset['dailyTarget'], isNull);
          expect(reset['dailyTargetReached'], false);
          expect(reset['dailyTargetProgress'], 3);
          expect(reset['canRecord'], false);
          expect((await app('state'))['tickets'], hasLength(3));
          await agent('habitUpdate', {...payload, 'dailyTarget': 2});
          now = DateTime.utc(2026, 12, 29, 3);
          final tomorrow = await read();
          expect(tomorrow['dailyTarget'], 2);
          expect(tomorrow['dailyTargetProgress'], 0);
          expect(tomorrow['dailyTargetReached'], false);
          expect(tomorrow['canRecord'], true);
          expect(tomorrow['history'].single['completions'], 3);
        },
      );

      test(
        'time targets use work, independently of reward rate, budget and legacy quota mode',
        () async {
          final habit = (await agent('habitCreate', {
            'title': 'Practice',
            'unitSeconds': 60,
            'rewardSeconds': 30,
            'dailyLimit': 5400,
            'dailyTarget': 2700,
            'period': 'week',
            'quota': 4,
          }))['habit'];
          final id = {'taskId': habit['id']};
          final log = {...id, 'seconds': 2700, 'requestId': uid()};
          final logged = await agent('habitLog', log);
          expect(await agent('habitLog', log), logged);
          expect(logged['dailyTargetProgress'], 2700);
          expect(logged['dailyTargetReached'], true);
          expect(logged['done'], 1350);
          expect(logged['remaining'], 4050);
          expect(logged['canRecord'], true);
          final pending = (await agent('habitUpdate', {
            ...id,
            'rewardSeconds': 31,
          }))['habit']['pending'];
          final changed = (await agent('habitUpdate', {
            ...id,
            'dailyTarget': 3600,
          }))['habit'];
          expect(changed['pending'], pending);
          expect(changed['dailyTargetProgress'], 2700);
          expect(changed['dailyTargetReached'], false);
          expect(changed['quotaUnit'], 'day');
          expect(changed['weeklyQuota'], 4);
          final updated = (await app('habitCheck', {
            ...id,
            'seconds': 960,
            'requestId': uid(),
          }))['tasks'].single;
          expect(updated['dailyTargetReached'], true);
          expect(updated['dailyTargetProgress'], 3660);
          expect(updated['weeklyDone'], 1);
          expect(updated['done'], 1830);
          final cleared = (await agent('habitUpdate', {
            ...id,
            'dailyTarget': null,
          }))['habit'];
          expect(cleared['dailyTarget'], isNull);
          expect(cleared['dailyTargetReached'], false);
          expect(cleared['dailyTargetProgress'], 3660);
          expect(cleared['pending'], pending);
        },
      );

      test(
        'lowering the budget during a visit preserves time without issuing another ticket',
        () async {
          final coords = {'latitude': 0, 'longitude': 0};
          final habit = await create({
            'kind': 'place',
            ...coords,
            'radius': 25,
            'unitSeconds': 60,
            'rewardSeconds': 60,
            'dailyLimit': 90,
            'dailyTarget': 30,
          });
          final id = {'taskId': habit['id']};
          Future<Json> visit(String action) =>
              app('place', {...id, ...coords, 'action': action});
          await visit('start');
          now = now.add(const Duration(seconds: 20));
          final first = await visit('stop');
          expect(first['tickets'].single['seconds'], 20);

          await visit('start');
          now = now.add(const Duration(seconds: 15));
          final active = (await visit('tick'))['tasks'].single;
          expect(active['dailyTargetProgress'], 35);
          expect(active['dailyTargetReached'], true);
          final capped = (await agent('habitUpdate', {
            ...id,
            'dailyLimit': 20,
          }))['habit'];
          expect(capped['canRecord'], false);
          expect(capped['dailyTargetProgress'], 35);
          final result = await visit('stop');
          final settled = result['tasks'].single;
          expect(settled['dailyTargetProgress'], 35);
          expect(settled['dailyTargetReached'], true);
          expect(settled['history'].single['progressSeconds'], 35);
          expect(settled['startedAt'], isNull);
          expect(settled['dailyDone'], 1);
          expect(settled['done'], 20);
          expect(result['tickets'], first['tickets']);
          await expectLater(visit('start'), fails('daily_limit'));
          await expectLater(visit('stop'), fails('not_started'));
          final reopened = (await agent('habitUpdate', {
            ...id,
            'dailyLimit': 90,
          }))['habit'];
          expect(reopened['canRecord'], true);
          expect(reopened['dailyTargetProgress'], 35);
          expect(reopened['done'], 20);
        },
      );

      test('invalid targets cannot modify a habit or its quotas', () async {
        for (final value in [-1, 101, '1', 2.5, false]) {
          await expectLater(
            create({'dailyTarget': value}),
            fails('invalid_dailyTarget'),
          );
        }
        final legacy = await create();
        expect(legacy['dailyTarget'], isNull);
        await expectLater(
          agent('habitUpdate', {
            'taskId': legacy['id'],
            'dailyTarget': 101,
            'weeklyQuota': 4,
          }),
          fails('invalid_dailyTarget'),
        );
        expect((await read())['weeklyQuota'], 0);
        final timed = await create({'dailyTarget': 86400, 'unitSeconds': 60});
        await expectLater(
          app('editTask', {'taskId': timed['id'], 'dailyTarget': 86401}),
          fails('invalid_dailyTarget'),
        );
        expect(
          (await agent('habitsList'))['habits'].last['dailyTarget'],
          86400,
        );
      });

      test(
        'history uses 30 civil dates and remembers older unpaid logs',
        () async {
          now = DateTime.utc(2026, 12, 29, 2, 59);
          final habit = await create({'dailyLimit': 0, 'dailyQuota': 2});
          expect(habit['createdDay'], '2026-12-28');
          expect(habit['historyDay'], '2026-12-28');
          expect(habit['hasHistory'], false);
          expect(habit['history'], isEmpty);
          final input = {'taskId': habit['id']};
          await agent('habitLog', input);
          await agent('habitLog', input);
          final logged = await read();
          expect(logged['canRecord'], false);
          expect(logged['hasHistory'], true);
          expect(logged['history'].single, {
            'day': '2026-12-28',
            'completions': 2,
            'done': 0,
            'started': false,
            'progressSeconds': 0,
          });
          now = now.add(const Duration(minutes: 1));
          final next = await read();
          expect(next['historyDay'], '2026-12-29');
          expect(next['dailyDone'], 0);
          expect(next['canRecord'], true);
          await send('complete', input);
          final summary = (await agent('habitsToday'))['habits'].single as Json;
          expect(summary.containsKey('history'), false);
          expect(summary.containsKey('createdDay'), false);
          now = now.add(const Duration(days: 28));
          expect((await read())['history'].map((d) => d['day']), [
            '2026-12-28',
            '2026-12-29',
          ]);
          now = now.add(const Duration(days: 1));
          expect((await read())['history'].single['day'], '2026-12-29');
          now = now.add(const Duration(days: 15));
          final old = await read();
          expect(old['history'], isEmpty);
          expect(old['hasHistory'], true);
          expect((await app('state'))['tickets'], isEmpty);
          expect((await create())['hasHistory'], false);
        },
      );

      test(
        'logged time survives partial rewards, retries and a capped award',
        () async {
          final h = await create({
            'unitSeconds': 60,
            'rewardSeconds': 1,
            'dailyLimit': 2,
          });
          final entry = {'taskId': h['id'], 'seconds': 10, 'requestId': uid()};
          await app('habitCheck', entry);
          await app('habitCheck', entry);
          final partial = await read();
          expect(partial['hasHistory'], true);
          expect(partial['history'].single, {
            'day': '2026-12-28',
            'completions': 1,
            'done': 0,
            'started': true,
            'progressSeconds': 10,
          });
          await agent('habitLog', {'taskId': h['id'], 'seconds': 200});
          final full = await read();
          expect(full['history'].single['progressSeconds'], 210);
          expect(full['history'].single['completions'], 2);
          expect(full['history'].single['done'], 2);
          expect(full['canRecord'], false);
          now = now.add(const Duration(days: 45));
          final archived = await read();
          expect(archived['hasHistory'], true);
          expect(archived['history'], isEmpty);
        },
      );

      test(
        'simultaneous daily, weekly and monthly limits reset independently without extra tickets',
        () async {
          now = DateTime.utc(2027, 1, 4, 12);
          final h = await create({
            'dailyLimit': 1,
            'dailyQuota': 2,
            'weeklyQuota': 3,
            'monthlyQuota': 4,
          });
          final entry = {'taskId': h['id']};
          final one = await agent('habitLog', entry);
          expect(one['awardedSeconds'], 20);
          expect(one['canRecord'], true);
          expect(one['remaining'], 1);
          final two = await send('complete', entry);
          expect(two['done'], 1);
          expect(two['dailyDone'], 2);
          expect(two['awardedSeconds'], 0);
          expect(two['canRecord'], false);
          await expectLater(agent('habitLog', entry), fails('daily_limit'));
          expect((await agent('habitsToday'))['habits'], isEmpty);
          expect((await agent('habitsList'))['habits'].single['dailyDone'], 2);
          now = now.add(const Duration(days: 1));
          final state = await app('habitCheck', {...entry, 'requestId': uid()});
          expect(state['tasks'].single['weeklyDone'], 3);
          expect(state['tasks'].single['monthlyDone'], 3);
          expect(state['tasks'].single['dailyDone'], 1);
          await expectLater(send('complete', entry), fails('period_limit'));
          now = DateTime.utc(2027, 1, 11, 12);
          final fourth = await agent('habitLog', entry);
          expect(fourth['weeklyDone'], 1);
          expect(fourth['monthlyDone'], 4);
          now = DateTime.utc(2027, 2, 1, 2, 59);
          await expectLater(agent('habitLog', entry), fails('period_limit'));
          now = now.add(const Duration(minutes: 1));
          final february = await agent('habitLog', entry);
          expect(february['monthlyDone'], 1);
          final februaryState = await app('state');
          final tickets = februaryState['tickets'] as List;
          // Three January tickets have expired. Their earnings are still
          // counted and the February allowance has issued one new ticket.
          expect(tickets.where((t) => t['taskId'] == h['id']), hasLength(1));
          expect(
            februaryState['events'].where((e) => e['taskId'] == h['id']),
            hasLength(4),
          );
          // The three settled earning days reached 1%, 2% and 3%. The
          // intervening quota-blocked days never broke the streak.
          expect(
            tickets.singleWhere((t) => t['isAmethyst'])['centiseconds'],
            120,
          );
        },
      );

      test(
        'zero ticket budgets stay bounded and usage backfills obey the earlier day and shared month',
        () async {
          final h = await create({
            'dailyLimit': 0,
            'kind': 'usage',
            'goalSeconds': 1,
            'apps': {
              'ios': ['a'],
            },
          });
          final entry = {'taskId': h['id']};
          await app('usage', {...entry, 'day': '2026-12-28', 'seconds': 90000});
          final bounded = await read();
          expect(bounded['done'], 0);
          expect(bounded['dailyDone'], 100);
          expect(bounded['canRecord'], false);
          now = DateTime.utc(
            2027,
            1,
            11,
            12,
          ); // Monday after a full week in January.
          await app('editTask', {
            ...entry,
            'dailyQuota': 4,
            'weeklyQuota': 2,
            'monthlyQuota': 3,
          });
          await app('usage', {...entry, 'day': '2027-01-11', 'seconds': 4});
          final report = {...entry, 'day': '2027-01-10', 'seconds': 100};
          await app('usage', report);
          await app('usage', report);
          final rebuilt = await read();
          expect(rebuilt['dailyDone'], 2);
          expect(rebuilt['weeklyDone'], 2);
          expect(rebuilt['monthlyDone'], 3);
          expect((await app('state'))['tickets'], isEmpty);
        },
      );

      test(
        'agent updates hidden habits atomically, preserves pending deadlines and rejects unauthorized fields',
        () async {
          final h = (await agent('habitCreate', {
            'title': 'Study',
            'unitSeconds': 60,
            'dailyLimit': 300,
            'weekdays': [3],
            'dailyQuota': 2,
            'monthlyQuota': 7,
          }))['habit'];
          expect(h['rewardSeconds'], 20);
          expect((await agent('habitsToday'))['habits'], isEmpty);
          final entry = {'taskId': h['id']};
          final edit = {
            ...entry,
            'unitSeconds': 30,
            'weeklyQuota': 4,
            'requestId': uid(),
          };
          final proposal = await agent('habitUpdate', edit);
          expect(proposal['habit']['pending']['unitSeconds'], 30);
          expect(proposal['habit']['unitSeconds'], 60);
          expect(proposal['habit']['monthlyQuota'], 7);
          expect(proposal['habit']['dailyQuota'], 2);
          expect(proposal['habit']['weeklyQuota'], 4);
          now = now.add(const Duration(hours: 2));
          final changed = (await agent('habitUpdate', {
            ...entry,
            'dailyLimit': 120,
            'weekdays': [1],
          }))['habit'];
          expect(changed['pending'], proposal['habit']['pending']);
          expect(changed['dailyLimit'], 120);
          expect(changed['availableToday'], true);
          expect(await agent('habitUpdate', edit), proposal);
          expect(
            (await agent('habitsList'))['habits'].single['pending'],
            changed['pending'],
          );
          await expectLater(
            agent('habitUpdate', {...edit, 'weeklyQuota': 2}),
            fails('request_id_conflict'),
          );
          await expectLater(
            send('habitUpdate', {'agentKey': key, ...entry, 'dailyLimit': 1}),
            fails('invalid_requestId'),
          );
          await expectLater(
            send('habitUpdate', {'agentKey': apiID, ...edit}),
            fails('invalid_agentKey'),
          );
          final other = (await send('register', {
            ...login,
            'email': '${uid()}@example.com',
            'platform': 'ios',
          }))['token'];
          final otherKey = (await send('state', {
            'platform': 'ios',
          }, other))['agentKey'];
          await expectLater(
            send('habitUpdate', {'agentKey': otherKey, ...edit}),
            fails('unknown_task'),
          );
          await send('delete', {'platform': 'ios', 'confirm': true}, other);
          for (final field in [
            'title',
            'question',
            'kind',
            'pending',
            'delete',
            'quota',
            'period',
            'agentId',
          ]) {
            await expectLater(
              agent('habitUpdate', {...entry, field: 'reject'}),
              fails('invalid_fields'),
            );
          }
          for (final pair in {
            'unitSeconds': 0,
            'dailyLimit': 0,
            'dailyQuota': 101,
            'weeklyQuota': 701,
            'monthlyQuota': 3101,
            'rewardSeconds': 1801,
          }.entries) {
            await expectLater(
              agent('habitUpdate', {
                ...entry,
                'weekdays': [7],
                pair.key: pair.value,
              }),
              fails('invalid_${pair.key}'),
            );
          }
          await expectLater(
            app('editTask', {...entry, 'period': 'month', 'dailyQuota': 3}),
            fails('invalid_fields'),
          );
          expect((await read())['weekdays'], [1]);
          now = now.add(const Duration(hours: 22));
          expect((await read())['unitSeconds'], 30);
          expect((await read())['pending'], isNull);
        },
      );

      test(
        'legacy edits preserve concurrent quotas even after one is disabled',
        () async {
          final h = await create({
            'dailyQuota': 2,
            'weeklyQuota': 4,
            'monthlyQuota': 9,
          });
          final edit = {'taskId': h['id'], 'period': 'week'};
          await app('editTask', {...edit, 'quota': 3});
          expect((await read())['weeklyQuota'], 3);
          await app('editTask', {...edit, 'quota': 0});
          await app('editTask', {...edit, 'quota': 0});
          final state = await read();
          expect(state['dailyQuota'], 2);
          expect(state['weeklyQuota'], 0);
          expect(state['monthlyQuota'], 9);
        },
      );

      test(
        'explicit timed sessions count once per report and concurrent retries cannot double-pay',
        () async {
          final h = await create({
            'unitSeconds': 60,
            'dailyLimit': 300,
            'dailyQuota': 2,
            'weeklyQuota': 4,
          });
          final entry = {'taskId': h['id'], 'seconds': 60};
          final retry = {...entry, 'requestId': uid()};
          await Future.wait([
            agent('habitLog', retry),
            agent('habitLog', retry),
          ]);
          expect((await read())['dailyDone'], 1);
          final last = await send('duration', entry);
          expect(last['done'], 40);
          expect(last['dailyDone'], 2);
          expect(last['quotaUnit'], 'completion');
          expect(last['remaining'], 0);
          await expectLater(
            app('habitCheck', {...entry, 'requestId': uid()}),
            fails('daily_limit'),
          );
          expect((await app('state'))['tickets'], hasLength(2));
        },
      );

      test(
        'continuous timed usage counts one day across devices until the daily time budget',
        () async {
          final h = await create({
            'kind': 'usage',
            'unitSeconds': 10,
            'dailyLimit': 120,
            'dailyQuota': 1,
            'weeklyQuota': 1,
            'apps': {
              'ios': ['a'],
            },
          });
          for (final pair in {
            'dailyQuota': 2,
            'weeklyQuota': 8,
            'monthlyQuota': 32,
          }.entries) {
            await expectLater(
              agent('habitUpdate', {'taskId': h['id'], pair.key: pair.value}),
              fails('invalid_${pair.key}'),
            );
          }
          mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
          await desktop('apps', {
            'taskId': h['id'],
            'apps': ['b'],
          });
          final report = {
            'taskId': h['id'],
            'day': '2026-12-28',
            'seconds': 20,
          };
          await app('usage', report);
          expect((await read())['canRecord'], isTrue);
          await desktop('usage', report);
          await app('usage', {...report, 'seconds': 50});
          final completed = await read();
          expect(completed['quotaUnit'], 'day');
          expect(completed['dailyDone'], 1);
          expect(completed['done'], 120);
          expect(completed['canRecord'], false);
          expect(completed['history'].single, {
            'day': '2026-12-28',
            'completions': 1,
            'done': 120,
            'started': true,
            'progressSeconds': 70,
          });
          now = now.add(const Duration(days: 1));
          await app('usage', {...report, 'day': '2026-12-29'});
          expect((await read())['done'], 0);
          expect((await read())['weeklyDone'], 1);
        },
      );

      test(
        'unpaid photo proofs reserve completion capacity and only approvals count',
        () async {
          mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
          final h = await create({
            'kind': 'photo',
            'question': 'Ready?',
            'dailyLimit': 0,
            'dailyTarget': 1,
            'dailyQuota': 2,
            'weeklyQuota': 3,
            'monthlyQuota': 2,
          });
          final submission = {
            'taskId': h['id'],
            'image': base64Encode(
              img.encodeJpg(img.Image(width: 2, height: 2)),
            ),
          };
          await app('photo', submission);
          await app('photo', submission);
          final waiting = await read();
          expect(waiting['dailyDone'], 0);
          expect(waiting['dailyTargetProgress'], 0);
          expect(waiting['dailyTargetReached'], false);
          expect(waiting['history'], isEmpty);
          expect(waiting['hasHistory'], false);
          expect(waiting['canRecord'], false);
          expect(waiting['remaining'], 0);
          await expectLater(app('photo', submission), fails('review_pending'));
          Future<void> decide(String status) async {
            final lease = await desktop('claim');
            await desktop('result', {
              ...lease,
              'status': status,
              'message': 'Test',
            });
          }

          await decide('rejected');
          expect((await read())['remaining'], 1);
          expect((await read())['history'], isEmpty);
          await app('photo', submission);
          await decide('approved');
          expect((await read())['dailyTargetProgress'], 1);
          expect((await read())['dailyTargetReached'], true);
          now = now.add(const Duration(hours: 22));
          await expectLater(app('photo', submission), fails('review_pending'));
          await decide('approved');
          expect((await read())['dailyDone'], 0);
          expect((await read())['monthlyDone'], 2);
          expect((await read())['history'].single['completions'], 2);
          expect((await app('state'))['tickets'], isEmpty);
          await expectLater(app('photo', submission), fails('period_limit'));
        },
      );

      test(
        'timed video and place completions count sessions and preserve active visits',
        () async {
          mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
          final video = (await desktop('create', {
            'kind': 'video',
            'title': 'Read',
            'question': 'Reading?',
            'unitSeconds': 10,
            'rewardSeconds': 5,
            'dailyTarget': 30,
            'dailyLimit': 100,
            'monthlyQuota': 2,
          }))['tasks'].single;
          final request = {'taskId': video['id'], 'seconds': 20};
          for (var i = 0; i < 2; i++) {
            final job = await desktop('video', request);
            if (i == 1) {
              final compact = (await app('state', {
                'reviewPreview': true,
              }))['tasks'].single;
              expect(compact['done'], 20);
              expect(compact['dailyTargetProgress'], 20);
              expect(compact['dailyTargetReached'], false);
              expect(
                (await agent(
                  'habitsList',
                ))['habits'].single['dailyTargetProgress'],
                20,
              );
              expect(compact['history'].single, {
                'day': '2026-12-28',
                'completions': 1,
                'done': 10,
                'started': true,
                'progressSeconds': 20,
              });
            }
            await desktop('result', {...job, 'status': 'approved'});
          }
          expect((await read())['monthlyDone'], 2);
          expect((await read())['dailyTargetProgress'], 40);
          expect((await read())['dailyTargetReached'], true);
          await expectLater(desktop('video', request), fails('period_limit'));
          final coords = {'latitude': 0, 'longitude': 0};
          final h = await create({
            'kind': 'place',
            ...coords,
            'radius': 25,
            'unitSeconds': 10,
            'dailyLimit': 100,
            'dailyQuota': 2,
          });
          final fix = {'taskId': h['id'], ...coords};
          for (var i = 0; i < 2; i++) {
            final start = await app('place', {...fix, 'action': 'start'});
            final today = start['tasks'].last['history'].single;
            expect(today['started'], true);
            expect(today['completions'], i);
            expect(today['progressSeconds'], 10 * i);
            await expectLater(
              agent('habitUpdate', {'taskId': h['id'], 'dailyQuota': 5}),
              fails('visit_active'),
            );
            now = now.add(const Duration(seconds: 3));
            final tick = await app('place', {...fix, 'action': 'tick'});
            expect(tick['tasks'].last['dailyTargetProgress'], 10 * i + 3);
            final change = (await agent('habitUpdate', {
              'taskId': h['id'],
              'dailyTarget': 12,
            }))['habit'];
            expect(change['dailyTargetProgress'], 10 * i + 3);
            expect(change['dailyTargetReached'], i == 1);
            expect(change['canRecord'], true);
            expect(
              tick['tasks'].last['history'].single['progressSeconds'],
              10 * i + 3,
            );
            now = now.add(const Duration(seconds: 7));
            await app('place', {...fix, 'action': 'stop'});
          }
          final snapshot = await app('state');
          expect(snapshot['tasks'].last['dailyDone'], 2);
          expect(snapshot['tasks'].last['dailyTargetProgress'], 20);
          expect(
            snapshot['tasks'].last['history'].single['progressSeconds'],
            20,
          );
          expect(
            snapshot['tasks'].first['history'].single['progressSeconds'],
            40,
          );
          expect(snapshot['tickets'], hasLength(4));
          await expectLater(
            app('place', {...fix, 'action': 'start'}),
            fails('daily_limit'),
          );
        },
      );

      test(
        'Carry stays singular, respects creation date, calendar midnight and schedule edits',
        () async {
          final h = await create({
            'weekdays': [3, 5],
          });
          final id = h['id'];
          expect(h['availableToday'], false);
          expect(h['period'], 'week');
          expect(h['quota'], 0);
          expect((await send('list', {'apiId': apiID}))['tasks'], isEmpty);
          await expectLater(
            send('complete', {'taskId': id}),
            fails('not_scheduled'),
          );
          now = DateTime.utc(2026, 12, 30, 2, 59);
          expect((await read())['availableToday'], false);
          now = now.add(const Duration(minutes: 1));
          expect((await read())['availableToday'], true);
          expect((await read())['carried'], false);
          now = now.add(const Duration(days: 1));
          expect((await read())['carried'], true);
          expect((await agent('habitsToday'))['habits'].single['id'], id);
          now = now.add(const Duration(days: 1));
          expect((await read())['carried'], false);
          now = now.add(const Duration(days: 1));
          final input = {'taskId': id, 'requestId': uid()};
          await app('habitCheck', input);
          final state = await app('habitCheck', input);
          expect(state['tickets'], hasLength(1));
          expect(state['tickets'].single['platform'], 'ios');
          now = now.add(const Duration(days: 1));
          expect((await read())['availableToday'], false);
          expect((await agent('habitsToday'))['habits'], isEmpty);
          await app('editTask', {
            'taskId': id,
            'weekdays': [7],
          });
          expect((await read())['availableToday'], true);
          await app('editTask', {
            'taskId': id,
            'weekdays': [1],
          });
          expect((await read())['availableToday'], false);
          now = now.add(const Duration(days: 1));
          expect((await read())['availableToday'], true);
        },
      );

      test(
        'Week starts Monday and month starts on day one, independent of usage limits',
        () async {
          final h = await create({'dailyLimit': 8, 'quota': 4});
          final entry = {'taskId': h['id']};
          await send('complete', entry);
          await app('habitCheck', {...entry, 'requestId': uid()});
          await agent('habitLog', entry);
          await agent('habitLog', entry);
          expect((await read())['periodDone'], 4);
          expect((await read())['availableToday'], false);
          expect((await agent('habitsToday'))['habits'], isEmpty);
          await expectLater(send('complete', entry), fails('period_limit'));
          await expectLater(agent('habitLog', entry), fails('period_limit'));
          now = DateTime.utc(2027, 1, 1, 3);
          expect((await read())['availableToday'], false);
          await app('editTask', {...entry, 'period': 'month', 'quota': 1});
          expect((await read())['periodDone'], 0);
          await send('complete', entry);
          now = DateTime.utc(2027, 1, 4, 3);
          expect((await read())['availableToday'], false);
          await app('editTask', {...entry, 'period': 'week'});
          expect((await read())['availableToday'], true);
          expect((await read())['periodDone'], 0);
          final afterReset = await app('state');
          expect(afterReset['events'], hasLength(5));
          expect(afterReset['tickets'], isEmpty);
        },
      );

      test(
        'Agent creates only API habits, reports idempotently and cannot read private fields',
        () async {
          await expectLater(
            agent('habitCreate', {'kind': 'photo', 'title': 'Invalid'}),
            fails('wrong_kind'),
          );
          final args = {'title': 'Read', 'requestId': uid()};
          final h = (await agent('habitCreate', args))['habit'];
          expect((await agent('habitCreate', args))['habit']['id'], h['id']);
          expect(h['kind'], 'api');
          expect(h['rewardSeconds'], 180);
          expect(h['unitSeconds'], 0);
          expect(h['dailyLimit'], 1);
          final event = {'taskId': h['id'], 'requestId': uid()};
          await expectLater(
            agent('habitLog', {...event, 'seconds': 3}),
            fails('invalid_seconds'),
          );
          expect((await agent('habitLog', event))['awardedSeconds'], 180);
          expect((await agent('habitLog', event))['awardedSeconds'], 180);
          expect((await app('state'))['tickets'].single['platform'], 'api');
          final place = await create({
            'kind': 'place',
            'latitude': 10,
            'longitude': 2,
            'radius': 25,
          });
          await expectLater(
            agent('habitLog', {'taskId': place['id']}),
            fails('wrong_kind'),
          );
          await expectLater(
            app('habitCheck', {'taskId': place['id'], 'requestId': uid()}),
            fails('wrong_kind'),
          );
          final visible = await agent('habitsToday');
          expect(visible['today'], '2026-12-28');
          expect(visible['habits'].last['id'], place['id']);
          for (final row in visible['habits']) {
            for (final field in [
              'latitude',
              'longitude',
              'radius',
              'question',
              'apps',
              'agentKey',
              'apiId',
            ]) {
              expect(row.containsKey(field), isFalse);
            }
          }
          await expectLater(
            send('habitsToday', {'apiId': apiID}),
            fails('invalid_agentKey'),
          );
          await expectLater(
            agent('deleteTask', {'taskId': place['id'], 'confirm': true}),
            fails('unauthorized'),
          );
        },
      );

      test(
        'Timed reports count one earned day even across ticks and split tickets',
        () async {
          final h = await create({
            'unitSeconds': 1,
            'rewardSeconds': 900,
            'dailyLimit': 7200,
            'quota': 1,
          });
          final entry = {'taskId': h['id']};
          await expectLater(agent('habitLog', entry), fails('invalid_seconds'));
          await agent('habitLog', {...entry, 'seconds': 5});
          await app('habitCheck', {...entry, 'seconds': 1, 'requestId': uid()});
          expect((await app('state'))['tickets'], hasLength(4));
          expect((await read())['periodDone'], 1);
          expect((await read())['availableToday'], false);
          now = now.add(const Duration(days: 1));
          await expectLater(
            send('duration', {...entry, 'seconds': 1}),
            fails('period_limit'),
          );
        },
      );

      test(
        'Usage batches are capped even when yesterday arrives after today',
        () async {
          final h = await create({
            'kind': 'usage',
            'goalSeconds': 10,
            'dailyLimit': 10,
            'quota': 3,
            'apps': {
              'ios': ['iPhone #1'],
            },
          });
          now = now.add(const Duration(days: 1));
          final today = {'taskId': h['id'], 'seconds': 20, 'day': '2026-12-29'};
          await app('usage', today);
          await app('usage', {...today, 'day': '2026-12-28', 'seconds': 200});
          await app('usage', {...today, 'seconds': 300});
          expect((await read())['periodDone'], 3);
          expect((await app('state'))['tickets'], hasLength(3));
          now = now.add(const Duration(days: 7));
          await app('usage', {...today, 'day': '2027-01-05', 'seconds': 10});
          expect((await read())['periodDone'], 1);
        },
      );

      test(
        'AI reviews hold a slot until approved or rejected, never counted just for submission',
        () async {
          mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
          final h = await create({
            'kind': 'photo',
            'question': 'Desk clear?',
            'dailyLimit': 3,
            'quota': 1,
          });
          final proof = base64Encode(
            img.encodeJpg(img.Image(width: 2, height: 2)),
          );
          final submission = {'taskId': h['id'], 'image': proof};
          await app('photo', submission);
          expect((await read())['periodDone'], 0);
          await expectLater(app('photo', submission), fails('review_pending'));
          Future<void> decide(String status) async {
            final job = await desktop('claim');
            await desktop('result', {
              'reviewId': job['reviewId'],
              'lease': job['lease'],
              'status': status,
              'message': 'Test',
            });
          }

          await decide('rejected');
          await app('photo', submission);
          await decide('approved');
          expect((await read())['periodDone'], 1);
          await expectLater(app('photo', submission), fails('period_limit'));
        },
      );

      test(
        'A carried usage goal cannot also earn from a delayed report for the missed day',
        () async {
          final h = await create({
            'kind': 'usage',
            'weekdays': [1, 5],
            'goalSeconds': 10,
            'apps': {
              'ios': ['iPhone #1'],
            },
          });
          now = now.add(const Duration(days: 1));
          final event = {'taskId': h['id'], 'seconds': 20};
          await app('usage', {...event, 'day': '2026-12-29'});
          expect((await read())['availableToday'], isFalse);
          await app('usage', {...event, 'day': '2026-12-28'});
          expect((await app('state'))['tickets'], hasLength(1));
        },
      );

      test(
        'Timed reviews reserve just one day, release on expiry and settle at the original date',
        () async {
          now = DateTime.utc(2026, 12, 29, 2, 58);
          mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
          final state = await desktop('create', {
            'kind': 'video',
            'title': 'Practice',
            'question': 'Reading?',
            'unitSeconds': 60,
            'rewardSeconds': 30,
            'dailyLimit': 600,
            'quota': 1,
          });
          final event = {'taskId': state['tasks'].single['id'], 'seconds': 300};
          await desktop('video', event);
          expect((await read())['periodDone'], 0);
          await expectLater(desktop('video', event), fails('review_pending'));
          now = now.add(const Duration(minutes: 3));
          await expectLater(desktop('video', event), fails('review_pending'));
          now = now.add(const Duration(minutes: 13));
          expect((await read())['periodDone'], 0);
          final job = await desktop('video', event);
          expect((await read())['periodDone'], 0);
          await desktop('result', {
            'reviewId': job['reviewId'],
            'lease': job['lease'],
            'status': 'approved',
          });
          expect((await read())['periodDone'], 1);
          expect((await read())['availableToday'], isFalse);
          final extra = await desktop('video', event);
          await desktop('result', {
            'reviewId': extra['reviewId'],
            'lease': extra['lease'],
            'status': 'approved',
          });
          expect((await read())['periodDone'], 1);
          expect((await read())['done'], 300);
          now = now.add(const Duration(days: 1));
          await expectLater(desktop('video', event), fails('period_limit'));
        },
      );

      test(
        'Reject invalid calendars and avoid triggering provisional rewards',
        () async {
          for (final value in [
            [],
            [1, 1],
            [0],
            [8],
            ['2'],
          ]) {
            await expectLater(
              create({'weekdays': value}),
              fails('invalid_weekdays'),
            );
          }
          await expectLater(create({'quota': -1}), fails('invalid_quota'));
          await expectLater(
            create({'quota': 8, 'unitSeconds': 1}),
            fails('invalid_quota'),
          );
          await expectLater(
            create({'period': 'year'}),
            fails('invalid_period'),
          );
          final h = await create({
            'kind': 'place',
            'weekdays': [2],
            'latitude': 10,
            'longitude': 20,
            'radius': 50,
          });
          final fix = {
            'taskId': h['id'],
            'latitude': 10,
            'longitude': 20,
            'action': 'check',
          };
          await expectLater(app('place', fix), fails('not_scheduled'));
          expect((await app('state'))['tickets'], isEmpty);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
