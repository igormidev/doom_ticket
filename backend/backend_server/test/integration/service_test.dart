import 'dart:convert';

import 'package:image/image.dart' as img;
import 'package:backend_server/src/auth.dart';
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:backend_server/src/generated/protocol.dart';
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Ticket ledger', (sessions, _) {
    late DateTime now;
    late String phone;
    late String mac;

    late Json login;
    setUpAll(() => initializeAuth(sessions.build().serverpod));
    Future<Json> send(String action, Json data, [String token = '']) async {
      final session = sessions.build();
      final identity = token.isEmpty
          ? null
          : await AuthServices.instance.authenticationHandler(session, token);
      return dispatch(session, action, data, identity, clock: () => now);
    }

    Future<Json> ios(String action, [Json data = const {}]) =>
        send(action, {'platform': 'ios', ...data}, phone);
    Future<Json> desktop(String action, [Json data = const {}]) =>
        send(action, {'platform': 'mac', ...data}, mac);
    Future<String> create(String kind, [Json options = const {}]) async {
      final data = {
        'kind': kind,
        'title': 'Test',
        'rewardSeconds': 300,
        'dailyLimit': 2,
        ...options,
      };
      final state = kind == 'video'
          ? await desktop('create', data)
          : await ios('create', data);
      return state['tasks'].last['id'] as String;
    }

    Matcher fails(String error) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', error));
    setUp(() async {
      now = DateTime.utc(2026, 12, 24, 12);
      login = {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'America/Sao_Paulo',
      };
      phone = (await send('register', {...login, 'platform': 'ios'}))['token'];
      mac = '';
    });
    Future<void> loginMac() async {
      mac = (await send('login', {...login, 'platform': 'mac'}))['token'];
    }

    test(
      'Serverpod email auth, unique normalized emails, session scoping and revocation',
      () async {
        final input = {...login, 'platform': 'mac'};
        await expectLater(
          send('register', {
            ...input,
            'email': login['email'].toString().toUpperCase(),
          }),
          fails('email_in_use'),
        );
        await expectLater(
          send('register', {...input, 'password': 'short'}),
          fails('invalid_password'),
        );
        await expectLater(
          send('register', {...input, 'email': 'bad'}),
          fails('invalid_email'),
        );
        await expectLater(
          send('register', {...input, 'timezone': 'Mars'}),
          fails('invalid_timezone'),
        );
        await expectLater(
          send('login', {...input, 'password': secret()}),
          fails('invalid_credentials'),
        );
        await loginMac();
        final state = await desktop('state');
        expect(state['userId'], (await ios('state'))['userId']);
        expect(state['email'], login['email']);
        await expectLater(
          send('state', {'platform': 'mac'}, phone),
          fails('unauthorized'),
        );
        await desktop('logout');
        await expectLater(desktop('state'), fails('unauthorized'));
        expect((await ios('state'))['email'], login['email']);
        await loginMac();
        expect((await desktop('state'))['userId'], state['userId']);
      },
    );
    test(
      'rewards stay unchanged for 24h and an edit may be cancelled',
      () async {
        final id = await create('api');
        final input = {'taskId': id, 'rewardSeconds': 1800};
        await ios('reward', input);
        now = now.add(const Duration(hours: 23, minutes: 59));
        expect((await send('complete', {'taskId': id}))['awardedSeconds'], 300);
        await ios('cancel', {'taskId': id});
        now = now.add(const Duration(minutes: 1));
        expect((await ios('state'))['tasks'].single['rewardSeconds'], 300);
        await ios('reward', input);
        now = now.add(const Duration(hours: 24));
        expect(
          (await send('complete', {'taskId': id}))['awardedSeconds'],
          1800,
        );
        final state = await ios('state');
        expect(state['tasks'].single['pending'], isNull);
        expect(state['events'], hasLength(2));
        await expectLater(
          ios('reward', {'taskId': id, 'rewardSeconds': 1801}),
          fails('invalid_rewardSeconds'),
        );
      },
    );

    test(
      'edits compare exact active rates, protect modes and only delay increases',
      () async {
        final id = await create('api', {
          'unitSeconds': 60,
          'rewardSeconds': 120,
          'dailyLimit': 600,
        });
        Future<Json> edit(int reward, int unit, int limit) async =>
            (await ios('reward', {
                  'taskId': id,
                  'rewardSeconds': reward,
                  'unitSeconds': unit,
                  'dailyLimit': limit,
                }))['tasks'].single
                as Json;
        await expectLater(edit(120, 0, 30), fails('invalid_unitSeconds'));
        await expectLater(edit(120, 86401, 30), fails('invalid_unitSeconds'));
        await expectLater(edit(120, 60, 0), fails('invalid_dailyLimit'));
        await expectLater(edit(120, 60, 86401), fails('invalid_dailyLimit'));
        final proposed = await edit(60, 20, 200);
        expect(proposed['rewardSeconds'], 120);
        expect(proposed['unitSeconds'], 60);
        expect(proposed['dailyLimit'], 200);
        expect(proposed['pending'], {
          'rewardSeconds': 60,
          'unitSeconds': 20,
          'at': now.add(const Duration(hours: 24)).toIso8601String(),
        });
        now = now.add(const Duration(hours: 1));
        final limited = await edit(60, 20, 300);
        expect(limited['pending'], proposed['pending']);
        expect(limited['dailyLimit'], 300);
        // Lower than the proposal, but still higher than the active rate.
        final replaced = await edit(60, 25, 300);
        expect(
          replaced['pending']['at'],
          now.add(const Duration(hours: 24)).toIso8601String(),
        );
        expect(replaced['unitSeconds'], 60);
        final equal = await edit(180, 90, 300);
        expect(equal['pending'], isNull);
        expect(equal['unitSeconds'], 90);
        expect(equal['rewardSeconds'], 180);
        final lower = await edit(300, 300, 86400);
        expect(lower['pending'], isNull);
        expect(lower['rewardSeconds'], 300);
        expect(lower['unitSeconds'], 300);
        final reference = {'taskId': id, 'seconds': 10};
        expect((await send('duration', reference))['awardedSeconds'], 10);
        await edit(100, 50, 100);
        await ios('cancel', {'taskId': id});
        now = now.add(const Duration(hours: 24));
        expect((await send('duration', reference))['awardedSeconds'], 10);
        await edit(100, 50, 100);
        now = now.add(const Duration(hours: 23, minutes: 59, seconds: 59));
        expect((await send('duration', reference))['awardedSeconds'], 10);
        now = now.add(const Duration(seconds: 1));
        expect((await send('duration', reference))['awardedSeconds'], 20);
        final active = (await ios('state'))['tasks'].single;
        expect(active['rewardSeconds'], 100);
        expect(active['unitSeconds'], 50);
        expect(active['pending'], isNull);
      },
    );
    test(
      'legacy pending edits, fixed mode and limits retain earned progress',
      () async {
        final id = await create('api', {
          'unitSeconds': 60,
          'rewardSeconds': 30,
          'dailyLimit': 600,
        });
        final stored = (await Task.db.findFirstRow(
          sessions.build(),
          where: (t) => t.uid.equals(id),
        ))!;
        stored.nextReward = 90;
        stored.effectiveAt = now.add(const Duration(hours: 1));
        await Task.db.updateRow(sessions.build(), stored);
        expect(
          (await ios('state'))['tasks'].single['pending']['unitSeconds'],
          60,
        );
        now = now.add(const Duration(hours: 1));
        expect(
          (await send('duration', {
            'taskId': id,
            'seconds': 60,
          }))['awardedSeconds'],
          90,
        );
        final oldClient = await ios('reward', {
          'taskId': id,
          'rewardSeconds': 10,
        });
        expect(oldClient['tasks'].single['unitSeconds'], 60);
        expect(oldClient['tasks'].single['dailyLimit'], 600);
        expect(oldClient['tasks'].single['pending'], isNull);
        final fixed = await create('api');
        final edit = {'taskId': fixed, 'rewardSeconds': 120};
        await expectLater(
          ios('reward', {...edit, 'unitSeconds': 1}),
          fails('invalid_unitSeconds'),
        );
        await expectLater(
          ios('reward', {...edit, 'dailyLimit': 101}),
          fails('invalid_dailyLimit'),
        );
        await ios('reward', {...edit, 'unitSeconds': 0});
        final entry = {'taskId': fixed};
        expect((await send('complete', entry))['awardedSeconds'], 120);
        await send('complete', entry);
        final reduced = await ios('reward', {...edit, 'dailyLimit': 1});
        expect(reduced['tasks'].last['done'], 2);
        final list = await send('list', {'apiId': reduced['apiId']});
        expect(list['tasks'].last['remaining'], 0);
        await expectLater(send('complete', entry), fails('daily_limit'));
        await ios('reward', {...edit, 'dailyLimit': 3, 'rewardSeconds': 150});
        expect((await send('complete', entry))['awardedSeconds'], 120);
        await expectLater(send('complete', entry), fails('daily_limit'));
      },
    );
    test(
      'usage rescales fractional carry across both days and never credits negative progress',
      () async {
        final apps = {
          'ios': ['a'],
        };
        final id = await create('usage', {
          'apps': apps,
          'unitSeconds': 10,
          'rewardSeconds': 9,
          'dailyLimit': 100,
        });
        final today = {'taskId': id, 'day': '2026-12-24'};
        final previous = {...today, 'day': '2026-12-23'};
        for (final day in [today, previous]) {
          await ios('usage', {...day, 'seconds': 1});
        }
        final edit = {'taskId': id, 'unitSeconds': 2, 'rewardSeconds': 1};
        await ios('reward', edit);
        for (final day in [today, previous]) {
          await ios('usage', {...day, 'seconds': 2});
        }
        final credited = await ios('state');
        expect(credited['tickets'].map((t) => t['seconds']), [1, 1]);
        await ios('usage', {...today, 'seconds': 10});
        await ios('reward', {...edit, 'dailyLimit': 1});
        final capped = await ios('usage', {...today, 'seconds': 20});
        expect(capped['tasks'].single['done'], 5);
        expect(capped['tasks'].single['progressSeconds'], 20);
        await ios('reward', {...edit, 'dailyLimit': 8});
        final resumed = await ios('usage', {...today, 'seconds': 22});
        expect(resumed['tasks'].single['done'], 6);
        final fixed = await create('usage', {'apps': apps, 'goalSeconds': 2});
        final report = {...today, 'taskId': fixed};
        await ios('usage', {...report, 'seconds': 4});
        await ios('reward', {
          'taskId': fixed,
          'rewardSeconds': 200,
          'dailyLimit': 1,
        });
        final limited = await ios('usage', {...report, 'seconds': 6});
        expect(limited['tasks'].last['done'], 2);
        expect(limited['tasks'].last['progressSeconds'], 6);
      },
    );
    test(
      'a running GPS visit preserves previous pricing and settles just once',
      () async {
        final coords = {'latitude': 0, 'longitude': 0};
        final id = await create('place', {
          ...coords,
          'radius': 100,
          'unitSeconds': 1,
          'rewardSeconds': 1,
          'dailyLimit': 100,
        });
        final visit = {'taskId': id, ...coords};
        await ios('place', {...visit, 'action': 'start'});
        now = now.add(const Duration(seconds: 10));
        await ios('place', {...visit, 'action': 'tick'});
        final edited = await ios('reward', {
          'taskId': id,
          'rewardSeconds': 1,
          'unitSeconds': 2,
        });
        expect(edited['tasks'].single['progressSeconds'], 10);
        expect(edited['tickets'], isEmpty);
        now = now.add(const Duration(seconds: 10));
        final settled = await ios('place', {...visit, 'action': 'stop'});
        expect(settled['tickets'].single['seconds'], 15);
        expect(settled['tasks'].single['startedAt'], isNull);
        await ios('place', {...visit, 'action': 'start'});
        now = now.add(const Duration(seconds: 6));
        final next = await ios('place', {...visit, 'action': 'stop'});
        expect(next['tickets'].first['seconds'], 3);
        expect(next['tasks'].single['done'], 18);
      },
    );
    test(
      'public UUID scope, fractional carry, ticket split and local midnight',
      () async {
        final id = await create('api', {
          'rewardSeconds': 1,
          'unitSeconds': 3,
          'dailyLimit': 2400,
        });
        final other = await create('place', {
          'latitude': 0,
          'longitude': 0,
          'radius': 100,
        });
        final apiId = (await ios('state'))['apiId'];
        final tasks = (await send('list', {'apiId': apiId}))['tasks'] as List;
        expect(tasks.single['id'], id);
        expect(tasks.single['type'], 'duration');
        await expectLater(
          send('complete', {'taskId': id}),
          fails('wrong_kind'),
        );
        await expectLater(
          send('complete', {'taskId': other}),
          fails('unknown_task'),
        );
        for (final expected in [0, 0, 1]) {
          expect(
            (await send('duration', {
              'taskId': id,
              'seconds': 1,
            }))['awardedSeconds'],
            expected,
          );
        }
        final result = await send('duration', {'taskId': id, 'seconds': 9000});
        expect(result['awardedSeconds'], 2399);
        final tickets = (await ios('state'))['tickets'] as List;
        expect(
          tickets.map((t) => t['seconds']),
          unorderedEquals([1, 1800, 599]),
        );
        now = DateTime.utc(2026, 12, 25, 2, 59);
        await expectLater(
          send('duration', {'taskId': id, 'seconds': 6}),
          fails('daily_limit'),
        );
        now = now.add(const Duration(minutes: 1));
        expect(
          (await send('duration', {'taskId': id, 'seconds': 6}))['done'],
          2,
        );
      },
    );

    test(
      'parallel retries never multiply awards or permit double spending',
      () async {
        await loginMac();
        final task = await create('api');
        final fields = {'taskId': task, 'requestId': uid()};
        final results = await Future.wait(
          List.generate(5, (_) => send('complete', fields)),
        );
        expect(results.map((r) => r['done']), everyElement(1));
        await expectLater(
          send('complete', {...fields, 'seconds': 88}),
          fails('request_id_conflict'),
        );
        final id = (await ios('state'))['tickets'].single['id'];
        final use = {'ticketId': id, 'requestId': uid()};
        await ios('use', use);
        await ios('use', use);
        await expectLater(desktop('use', use), fails('already_used'));
        await send('complete', {'taskId': task});
        final next = (await ios('state'))['tickets'].first['id'];
        await expectLater(
          ios('use', {'ticketId': next}),
          fails('active_ticket'),
        );
        now = now.add(const Duration(minutes: 5));
        final after = await ios('use', {'ticketId': next});
        expect(after['events'], hasLength(4));
        await ios('activity', {
          'ticketId': id,
          'targets': {'host': 25},
        });
        final updated = await ios('activity', {
          'ticketId': id,
          'targets': {'host': 10},
        });
        expect(updated['tickets'].last['targets']['host'], 25);
        await expectLater(
          ios('activity', {
            'ticketId': id,
            'targets': {'host': 280, 'app': 25},
          }),
          fails('invalid_duration'),
        );
      },
    );

    test(
      'foreground usage combines both devices, ignores stale watermarks, recovers yesterday',
      () async {
        await loginMac();
        final id = await create('usage', {
          'goalSeconds': 600,
          'apps': {
            'ios': ['a'],
          },
        });
        final updated = await desktop('apps', {
          'taskId': id,
          'apps': ['b'],
        });
        expect(updated['tasks'].single['apps'], {
          'ios': ['a'],
          'mac': ['b'],
        });
        final today = {'taskId': id, 'day': '2026-12-24', 'seconds': 300};
        await desktop('usage', today);
        await desktop('usage', {...today, 'seconds': 50});
        await ios('usage', today);
        await ios('usage', today);
        await ios('usage', {...today, 'day': '2026-12-23', 'seconds': 1400});
        await expectLater(
          ios('usage', {...today, 'day': '2026-12-22'}),
          fails('invalid_day'),
        );
        final state = await ios('state');
        expect(state['tasks'].single['done'], 1);
        expect(state['tasks'].single['progressSeconds'], 600);
        expect(state['tickets'], hasLength(3));
      },
    );

    test(
      'inside-only checks and continuous place credit exclude stale time',
      () async {
        await loginMac();
        final coords = {'latitude': -23.55, 'longitude': -46.63};
        final opts = {...coords, 'radius': 100};
        final visit = await create('place', opts);
        final check = {'taskId': visit, ...coords, 'action': 'check'};
        await expectLater(desktop('place', check), fails('ios_only'));
        await expectLater(
          ios('place', {...check, 'latitude': 0}),
          fails('outside'),
        );
        await ios('place', check);
        final timed = await create('place', {
          ...opts,
          'rewardSeconds': 20,
          'unitSeconds': 60,
          'dailyLimit': 600,
        });
        final session = {'taskId': timed, ...coords};
        await ios('place', {...session, 'action': 'start'});
        now = now.add(const Duration(minutes: 1));
        await ios('place', {...session, 'action': 'tick'});
        now = now.add(const Duration(minutes: 10));
        await ios('place', {...session, 'action': 'tick'});
        final state = await ios('place', {
          ...session,
          'action': 'tick',
          'latitude': 0,
        });
        expect(state['tickets'].first['seconds'], 20);
        expect(state['tasks'].last['startedAt'], isNull);
        await expectLater(
          ios('place', {...session, 'action': 'stop'}),
          fails('not_started'),
        );
      },
    );
    final proof = base64Encode(img.encodeJpg(img.Image(width: 16, height: 16)));
    const question = {'question': 'Is the desk clear?'};
    Json photoRead(String id, {bool thumbnail = false}) => {
      'reviewId': id,
      'thumbnail': thumbnail,
    };
    final missingPhoto = throwsA(
      isA<Failure>()
          .having((e) => e.status, 'status', 404)
          .having((e) => e.code, 'code', 'missing_photo'),
    );
    test(
      'metadata patches preserve progress, the running timer and a pending rate',
      () async {
        await loginMac();
        final id = await create('usage', {
          'unitSeconds': 90,
          'rewardSeconds': 30,
          'dailyLimit': 300,
          'description': 'Old',
          'apps': {
            'ios': ['app'],
          },
        });
        final usage = {'taskId': id, 'day': '2026-12-24', 'seconds': 92};
        final earned = await ios('usage', usage);
        await desktop('use', {'ticketId': earned['tickets'].single['id']});
        final before = await ios('reward', {
          'taskId': id,
          'rewardSeconds': 40,
          'unitSeconds': 70,
        });
        final patch = {
          'taskId': id,
          'requestId': uid(),
          'title': '  Nome novo  ',
          'description': '',
        };
        final after = await desktop('editTask', patch);
        expect(after['tasks'].single, {
          ...before['tasks'].single as Json,
          'title': 'Nome novo',
          'description': '',
        });
        expect(after['tickets'], before['tickets']);
        expect(after['events'], before['events']);
        await ios('editTask', {'taskId': id, 'title': 'Latest'});
        final replay = await desktop('editTask', patch);
        expect(replay['tasks'].single['title'], 'Latest');
        await expectLater(
          desktop('editTask', {...patch, 'description': 'Conflict'}),
          fails('request_id_conflict'),
        );
        final report = await ios('usage', {...usage, 'seconds': 93});
        expect(report['tasks'].single['done'], 31);
        expect(
          report['tasks'].single['pending'],
          before['tasks'].single['pending'],
        );
      },
    );

    test(
      'metadata edits enforce owner, platform, exact fields, task kind and bounds',
      () async {
        final id = await create('api');
        final edit = {'taskId': id, 'title': 'Updated', 'platform': 'ios'};
        final other = (await send('register', {
          'platform': 'ios',
          'timezone': 'UTC',
          'email': '${uid()}@example.com',
          'password': secret(),
        }))['token'];
        await expectLater(send('editTask', edit), fails('unauthorized'));
        await expectLater(send('editTask', edit, other), fails('unknown_task'));
        await expectLater(
          send('editTask', {...edit, 'platform': 'mac'}, phone),
          fails('unauthorized'),
        );
        await expectLater(
          ios('editTask', {'taskId': id}),
          fails('invalid_fields'),
        );
        for (final key in [
          'kind',
          'apps',
          'rewardSeconds',
          'unitSeconds',
          'dailyLimit',
          'done',
          'unknown',
        ]) {
          await expectLater(
            ios('editTask', {...edit, key: 1}),
            fails('invalid_fields'),
          );
        }
        await expectLater(
          ios('editTask', {...edit, 'question': 'Check?'}),
          fails('wrong_kind'),
        );
        await expectLater(
          ios('editTask', {...edit, 'radius': 15}),
          fails('wrong_kind'),
        );
        for (final value in ['\n  ', 'x' * 121, 'x\u0000', null, 3]) {
          await expectLater(
            ios('editTask', {...edit, 'title': value}),
            fails('invalid_title'),
          );
        }
        for (final value in ['x' * 2049, null, true]) {
          await expectLater(
            ios('editTask', {...edit, 'description': value}),
            fails('invalid_description'),
          );
        }
        expect((await ios('state'))['tasks'].single['title'], 'Test');
        final state = await ios('editTask', {
          ...edit,
          'description': ' Updated notes ',
        });
        final list = await send('list', {'apiId': state['apiId']});
        expect(list['tasks'].single['id'], id);
        expect(list['tasks'].single['title'], 'Updated');
        expect(list['tasks'].single['description'], 'Updated notes');
      },
    );

    test(
      'location edits on either device protect active verification and reject partial moves',
      () async {
        await loginMac();
        final origin = {'latitude': 20, 'longitude': 10, 'radius': 300};
        final id = await create('place', {
          ...origin,
          'unitSeconds': 3,
          'rewardSeconds': 1,
          'dailyLimit': 100,
        });
        final moved = {
          'taskId': id,
          'latitude': -33.5,
          'longitude': 45.5,
          'radius': 50,
        };
        await expectLater(
          desktop('editTask', {'taskId': id, 'latitude': 0}),
          fails('invalid_fields'),
        );
        for (final entry in {
          'radius': 9,
          'latitude': 91,
          'longitude': -181,
        }.entries) {
          await expectLater(
            desktop('editTask', {...moved, entry.key: entry.value}),
            fails('invalid_${entry.key}'),
          );
        }
        await desktop('editTask', moved);
        await expectLater(
          desktop('place', {...moved, 'action': 'start'}),
          fails('ios_only'),
        );
        await expectLater(
          ios('place', {'taskId': id, ...origin, 'action': 'start'}),
          fails('outside'),
        );
        await ios('place', {...moved, 'action': 'start'});
        now = now.add(const Duration(seconds: 30));
        final tick = await ios('place', {...moved, 'action': 'tick'});
        final same = await desktop('editTask', {...moved, 'title': 'Office'});
        expect(same['tasks'].single, {
          ...tick['tasks'].single as Json,
          'title': 'Office',
        });
        for (final entry in {
          'radius': 75,
          'latitude': 25,
          'longitude': 31,
        }.entries) {
          await expectLater(
            ios('editTask', {
              ...moved,
              entry.key: entry.value,
              'title': 'Invalid',
            }),
            throwsA(
              isA<Failure>()
                  .having((e) => e.code, 'code', 'visit_active')
                  .having((e) => e.status, 'status', 409),
            ),
          );
        }
        final textOnly = await ios('editTask', {
          'taskId': id,
          'description': 'Open',
        });
        expect(textOnly['tasks'].single['title'], 'Office');
        expect(textOnly['tasks'].single['progressSeconds'], 30);
        await ios('place', {...moved, 'action': 'stop'});
        final restored = await ios('editTask', {'taskId': id, ...origin});
        expect(restored['tasks'].single['latitude'], 20);
        expect(restored['tasks'].single['done'], 10);
        expect(restored['tickets'].single['seconds'], 10);
      },
    );

    test(
      'review leases use original prompts through edits, legacy rows and retries',
      () async {
        await loginMac();
        final id = await create('photo', {
          ...question,
          'dailyLimit': 4,
          'description': 'Old instructions',
        });
        final submission = {'taskId': id, 'image': proof};
        for (final text in ['  ', 'x' * 2049]) {
          await expectLater(
            ios('editTask', {'taskId': id, 'question': text}),
            fails('invalid_question'),
          );
        }
        await ios('photo', submission);
        await ios('photo', submission);
        // Simulate rows awaiting a worker when nullable prompt columns were added.
        await Review.db.updateWhere(
          sessions.build(),
          columnValues: (r) => [
            r.submittedTitle(null),
            r.submittedDescription(null),
            r.submittedQuestion(null),
          ],
          where: (r) => r.taskId.equals(id),
        );
        final legacy = await desktop('claim');
        expect(legacy['title'], 'Test');
        expect(legacy['description'], 'Old instructions');
        expect(legacy['question'], question['question']);
        await desktop('result', {
          ...legacy,
          'status': 'error',
          'message': 'Offline',
        });
        await ios('editTask', {'taskId': id, 'description': ''});
        await ios('editTask', {
          'taskId': id,
          'title': 'Second',
          'question': 'New prompt?',
        });
        await ios('photo', submission);
        await desktop('editTask', {
          'taskId': id,
          'title': 'Third',
          'description': 'New instructions',
          'question': 'Third prompt?',
        });
        final retry = await desktop('claim', {'reviewId': legacy['reviewId']});
        expect(retry['title'], 'Test');
        expect(retry['description'], 'Old instructions');
        expect(retry['question'], question['question']);
        await desktop('result', {...retry, 'status': 'approved'});
        final waiting = await desktop('claim');
        expect(waiting['title'], 'Test');
        expect(waiting['description'], 'Old instructions');
        expect(waiting['question'], question['question']);
        await desktop('result', {...waiting, 'status': 'approved'});
        final recent = await desktop('claim');
        expect(recent['title'], 'Second');
        expect(recent['description'], '');
        expect(recent['question'], 'New prompt?');
        final approved = await desktop('result', {
          ...recent,
          'status': 'approved',
        });
        expect(approved['tasks'].single['title'], 'Third');
        expect(approved['tickets'], hasLength(3));
        final video = await create('video', question);
        await ios('editTask', {
          'taskId': video,
          'title': 'Video',
          'description': 'Video instructions',
          'question': 'Walking?',
        });
        final clip = await desktop('video', {'taskId': video, 'seconds': 60});
        expect(clip['title'], 'Video');
        expect(clip['description'], 'Video instructions');
        expect(clip['question'], 'Walking?');
        await desktop('editTask', {'taskId': video, 'question': 'Reading?'});
        final verdict = await desktop('result', {
          ...clip,
          'status': 'approved',
        });
        expect(verdict['tickets'], hasLength(4));
      },
    );
    test(
      'task deletion is owner-only, confirmed, idempotent and preserves tickets and other tasks',
      () async {
        await loginMac();
        final apiTask = await create('api');
        final keep = await create('api');
        final complete = {'taskId': apiTask, 'requestId': uid()};
        await send('complete', complete);
        final input = {'taskId': apiTask, 'confirm': true, 'requestId': uid()};
        await expectLater(
          send('deleteTask', {...input, 'platform': 'ios'}),
          fails('unauthorized'),
        );
        await expectLater(
          send('deleteTask', {...input, 'platform': 'mac'}, phone),
          fails('unauthorized'),
        );
        await expectLater(
          ios('deleteTask', {'taskId': apiTask}),
          fails('confirmation_required'),
        );
        await expectLater(
          ios('deleteTask', {'confirm': true}),
          fails('invalid_taskId'),
        );
        await expectLater(ios('delete', input), fails('invalid_taskId'));
        await expectLater(
          ios('delete', {'confirm': true, 'taskId': null}),
          fails('invalid_taskId'),
        );
        final other = (await send('register', {
          'platform': 'ios',
          'timezone': 'UTC',
          'email': '${uid()}@example.com',
          'password': secret(),
        }))['token'];
        await expectLater(
          send('deleteTask', {...input, 'platform': 'ios'}, other),
          fails('unknown_task'),
        );
        final results = await Future.wait([
          ios('deleteTask', input),
          ios('deleteTask', input),
        ]);
        for (final after in results) {
          expect(after['tasks'].single['id'], keep);
          expect(after['tickets'].single['taskId'], apiTask);
          expect(after['events'].single['kind'], 'earned');
        }
        await expectLater(
          ios('deleteTask', {...input, 'taskId': keep}),
          fails('request_id_conflict'),
        );
        final state = await desktop('state');
        expect(
          (await send('list', {'apiId': state['apiId']}))['tasks'].single['id'],
          keep,
        );
        await expectLater(send('complete', complete), fails('unknown_task'));
        expect(
          await Receipt.db.count(
            sessions.build(),
            where: (r) => r.requestKey.like('$apiTask:%'),
          ),
          0,
        );
        expect(
          await DayTotal.db.count(
            sessions.build(),
            where: (r) => r.taskId.equals(apiTask),
          ),
          0,
        );
        final redeemed = await desktop('use', {
          'ticketId': state['tickets'].single['id'],
        });
        expect(redeemed['tickets'].single['usedOn'], 'mac');
        await send('complete', {'taskId': keep});
        expect((await ios('state'))['tickets'], hasLength(2));
      },
    );
    test(
      'task deletion clears queued photos, running review leases and reservations only for that task',
      () async {
        await loginMac();
        final first = await create('photo', question);
        final keep = await create('photo', question);
        await ios('photo', {'taskId': first, 'image': proof});
        await ios('photo', {'taskId': first, 'image': proof});
        final submitted = await ios('photo', {'taskId': keep, 'image': proof});
        final ids = (submitted['reviews'] as List)
            .take(2)
            .map((r) => r['id'] as String)
            .toSet();
        final running = await desktop('claim');
        final deleted = await desktop('deleteTask', {
          'taskId': first,
          'confirm': true,
        });
        expect(deleted['reviews'].single['taskId'], keep);
        expect(deleted['tasks'].single['done'], 1);
        expect(
          await Photo.db.count(
            sessions.build(),
            where: (p) => p.reviewId.inSet(ids),
          ),
          0,
        );
        expect(
          await DayTotal.db.count(
            sessions.build(),
            where: (d) => d.taskId.equals(first),
          ),
          0,
        );
        await expectLater(
          desktop('result', {...running, 'status': 'approved'}),
          fails('unknown_review'),
        );
        final fresh = await desktop('claim');
        expect(fresh['image'], proof);
        expect(fresh['reviewId'], deleted['reviews'].single['id']);
        await ios('reward', {'taskId': keep, 'rewardSeconds': 60});
        final result = await desktop('result', {
          ...fresh,
          'status': 'approved',
        });
        expect(result['tickets'].single['seconds'], 300);
        final state = await ios('deleteTask', {
          'taskId': keep,
          'confirm': true,
        });
        expect(state['tickets'].single['taskId'], keep);
        expect(state['tasks'], isEmpty);
        expect(state['reviews'], isEmpty);
      },
    );
    test(
      'heartbeat and platform restrictions protect photo and video review',
      () async {
        await expectLater(create('photo', question), fails('desktop_required'));
        await loginMac();
        final id = await create('photo', question);
        await expectLater(ios('claim'), fails('mac_only'));
        await expectLater(
          ios('photo', {'taskId': id, 'image': 'YWJj'}),
          fails('invalid_image'),
        );
        now = now.add(const Duration(hours: 24));
        await expectLater(
          ios('photo', {'taskId': id, 'image': proof}),
          fails('desktop_required'),
        );
        await desktop('state');
        final result = await ios('photo', {'taskId': id, 'image': proof});
        expect(result['tasks'].single['done'], 1);
        expect(result['tickets'], isEmpty);
        await expectLater(
          ios('result', {'status': 'approved'}),
          fails('mac_only'),
        );
        await ios('delete', {'confirm': true});
      },
    );

    test(
      'reviewPhoto reads legacy evidence without claiming, expiring or touching the heartbeat',
      () async {
        await loginMac();
        final task = await create('photo', question);
        final source = img.Image(width: 1600, height: 800);
        source.exif.imageIfd.orientation = 6;
        final original = base64Encode(img.encodeJpg(source));
        final state = await ios('photo', {'taskId': task, 'image': original});
        final id = state['reviews'].single['id'] as String;
        final db = sessions.build();
        await Review.db.updateWhere(
          db,
          columnValues: (r) => [
            r.submittedTitle(null),
            r.submittedDescription(null),
            r.submittedQuestion(null),
          ],
          where: (r) => r.uid.equals(id),
        );
        Future<Review> current() async =>
            (await Review.db.findFirstRow(db, where: (r) => r.uid.equals(id)))!;
        now = now.add(const Duration(minutes: 1));
        final preview = await desktop(
          'reviewPhoto',
          photoRead(id, thumbnail: true),
        );
        expect(preview.keys, ['image']);
        final decoded = img.decodeJpg(base64Decode(preview['image']))!;
        expect([decoded.width, decoded.height], [96, 192]);
        expect(decoded.exif.isEmpty, true);
        expect(await ios('reviewPhoto', photoRead(id)), {'image': original});
        expect((await current()).status, 'pending');
        expect((await ios('state'))['desktopAt'], state['desktopAt']);
        final lease = await desktop('claim');
        expect(lease['image'], original);
        final running = await current();
        now = now.add(const Duration(minutes: 16));
        expect(await desktop('reviewPhoto', photoRead(id)), {
          'image': original,
        });
        final unchanged = await current();
        expect(unchanged.status, 'running');
        expect(unchanged.leaseHash, running.leaseHash);
        expect(unchanged.leaseUntil, running.leaseUntil);
        await ios('deleteTask', {'taskId': task, 'confirm': true});
        await expectLater(ios('reviewPhoto', photoRead(id)), missingPhoto);
      },
    );
    test(
      'reviewPhoto requires an authenticated device, a boolean and a stored photo',
      () async {
        await loginMac();
        final task = await create('photo', question);
        final state = await ios('photo', {'taskId': task, 'image': proof});
        final id = state['reviews'].single['id'] as String;
        final read = photoRead(id, thumbnail: true);
        for (final payload in [
          {...read, 'platform': 'ios'},
          {...read, 'agentKey': state['agentKey']},
          {...read, 'apiId': state['apiId']},
        ]) {
          await expectLater(
            send('reviewPhoto', payload),
            fails('unauthorized'),
          );
        }
        await expectLater(
          send('reviewPhoto', {...read, 'platform': 'ios'}, mac),
          fails('unauthorized'),
        );
        await expectLater(
          ios('reviewPhoto', {'reviewId': id}),
          fails('invalid_thumbnail'),
        );
        await expectLater(
          ios('reviewPhoto', {...read, 'thumbnail': 'true'}),
          fails('invalid_thumbnail'),
        );
        final tiny = await ios('reviewPhoto', read);
        final decoded = img.decodeJpg(base64Decode(tiny['image']))!;
        expect([decoded.width, decoded.height], [16, 16]);
        await expectLater(
          desktop('reviewPhoto', photoRead(uid())),
          missingPhoto,
        );
        final video = await create('video', question);
        final lease = await desktop('video', {'taskId': video, 'seconds': 5});
        await expectLater(
          ios('reviewPhoto', photoRead(lease['reviewId'])),
          missingPhoto,
        );
        await Photo.db.deleteWhere(
          sessions.build(),
          where: (p) => p.reviewId.equals(id),
        );
        await expectLater(ios('reviewPhoto', read), missingPhoto);
      },
    );
    test(
      'single FIFO worker, failed command retry, scoped logs and evidence erasure',
      () async {
        await loginMac();
        final id = await create('photo', question);
        final submission = {'taskId': id, 'image': proof};
        final first = (await ios('photo', submission))['reviews'].single['id'];
        await ios('photo', submission);
        await expectLater(ios('photo', submission), fails('daily_limit'));
        final lease = await desktop('claim');
        expect(lease['reviewId'], first);
        expect(lease['image'], proof);
        expect(await desktop('claim'), isEmpty);
        final error = await desktop('result', {
          'reviewId': first,
          'lease': lease['lease'],
          'status': 'error',
          'message': 'CLI timeout',
          'logPath': '/tmp/review.log',
        });
        expect(error['reviews'].first['logPath'], '/tmp/review.log');
        expect(await ios('reviewPhoto', photoRead(first)), {'image': proof});
        expect(
          (await ios('state'))['reviews'].first.containsKey('logPath'),
          isFalse,
        );
        final retry = await desktop('claim', {'reviewId': first});
        expect(retry['image'], proof);
        expect(await desktop('reviewPhoto', photoRead(first)), {
          'image': proof,
        });
        expect(retry['lease'], isNot(lease['lease']));
        final decision = {
          'reviewId': first,
          'lease': retry['lease'],
          'status': 'approved',
          'message': 'Clear desk',
          'model': 'test',
        };
        await expectLater(
          desktop('result', {...decision, 'lease': lease['lease']}),
          fails('invalid_lease'),
        );
        expect(
          (await desktop('result', decision))['tickets'].single['seconds'],
          300,
        );
        await expectLater(desktop('result', decision), fails('invalid_lease'));
        await expectLater(ios('reviewPhoto', photoRead(first)), missingPhoto);
        expect(
          await Photo.db.findFirstRow(
            sessions.build(),
            where: (p) => p.reviewId.equals(first),
          ),
          isNull,
        );
        final second = await desktop('claim');
        final denied = await desktop('result', {
          'reviewId': second['reviewId'],
          'lease': second['lease'],
          'status': 'rejected',
          'message': 'Cables left on desk',
        });
        expect(denied['tickets'], hasLength(1));
        expect(denied['reviews'].last['message'], 'Cables left on desk');
        await expectLater(
          desktop(
            'reviewPhoto',
            photoRead(second['reviewId'], thumbnail: true),
          ),
          missingPhoto,
        );
        expect(
          await Photo.db.findFirstRow(
            sessions.build(),
            where: (p) => p.reviewId.equals(second['reviewId']),
          ),
          isNull,
        );
        expect(await desktop('claim'), isEmpty);
      },
    );

    test(
      'expired photos requeue while videos have no retained payload',
      () async {
        await loginMac();
        final id = await create('photo', question);
        await ios('photo', {'taskId': id, 'image': proof});
        final lease = await desktop('claim');
        final video = await create('video', {
          ...question,
          'rewardSeconds': 20,
          'unitSeconds': 60,
          'dailyLimit': 60,
        });
        final input = {'taskId': video, 'seconds': 240};
        final lost = await desktop('video', input);
        expect(lost.containsKey('image'), isFalse);
        now = now.add(const Duration(minutes: 16));
        final retry = await desktop('claim');
        expect(retry['reviewId'], lease['reviewId']);
        expect(retry['lease'], isNot(lease['lease']));
        final state = await ios('state');
        expect(state['reviews'].last['status'], 'error');
        expect(state['tasks'].last['done'], 0);
        final fresh = await desktop('video', input);
        final approved = await desktop('result', {
          ...fresh,
          'status': 'approved',
          'message': 'Read for 4 minutes',
        });
        expect(approved['tickets'].single['seconds'], 60);
        await expectLater(desktop('video', input), fails('daily_limit'));
        await ios('delete', {'confirm': true});
      },
    );

    test(
      'other accounts cannot use a task or read a proof, deletion cascades and invalidates both devices',
      () async {
        await loginMac();
        final id = await create('photo', question);
        final state = await ios('photo', {'taskId': id, 'image': proof});
        final proofId = state['reviews'].single['id'];
        final other = (await send('register', {
          'platform': 'mac',
          'timezone': 'UTC',
          'email': '${uid()}@example.com',
          'password': secret(),
        }))['token'];
        await expectLater(
          send('reward', {
            'taskId': id,
            'rewardSeconds': 120,
            'platform': 'mac',
          }, other),
          fails('unknown_task'),
        );
        expect(await send('claim', {'platform': 'mac'}, other), isEmpty);
        for (final thumbnail in [true, false]) {
          await expectLater(
            send('reviewPhoto', {
              'platform': 'mac',
              ...photoRead(proofId, thumbnail: thumbnail),
            }, other),
            missingPhoto,
          );
        }
        await expectLater(ios('delete'), fails('confirmation_required'));
        await desktop('delete', {'confirm': true});
        await expectLater(desktop('state'), fails('unauthorized'));
        await expectLater(ios('state'), fails('unauthorized'));
        await expectLater(
          send('list', {'apiId': state['apiId']}),
          fails('unknown_account'),
        );
        expect(
          await Photo.db.findFirstRow(
            sessions.build(),
            where: (p) => p.reviewId.equals(proofId),
          ),
          isNull,
        );
        expect(
          await Task.db.findFirstRow(
            sessions.build(),
            where: (t) => t.uid.equals(id),
          ),
          isNull,
        );
        await expectLater(
          send('login', {...login, 'platform': 'ios'}),
          fails('invalid_credentials'),
        );
        await send('delete', {'confirm': true, 'platform': 'mac'}, other);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
