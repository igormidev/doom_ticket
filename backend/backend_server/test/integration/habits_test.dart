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
          expect((await app('state'))['tickets'], hasLength(5));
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
          expect(h['rewardSeconds'], 20);
          expect(h['unitSeconds'], 0);
          expect(h['dailyLimit'], 1);
          final event = {'taskId': h['id'], 'requestId': uid()};
          await expectLater(
            agent('habitLog', {...event, 'seconds': 3}),
            fails('invalid_seconds'),
          );
          expect((await agent('habitLog', event))['awardedSeconds'], 20);
          expect((await agent('habitLog', event))['awardedSeconds'], 20);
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
