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
        expect(
          (await ios('state'))['reviews'].first.containsKey('logPath'),
          isFalse,
        );
        final retry = await desktop('claim', {'reviewId': first});
        expect(retry['image'], proof);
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
