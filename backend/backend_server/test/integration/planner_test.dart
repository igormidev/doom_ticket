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
  withServerpod('Planner, agent and queue', (sessions, _) {
    late DateTime now;
    late String phone, mac, key;
    late Json credentials;
    setUpAll(() => initializeAuth(sessions.build().serverpod));
    Future<Json> send(String action, Json body, [String? token]) async {
      final session = sessions.build();
      final identity = token == null
          ? null
          : await AuthServices.instance.authenticationHandler(session, token);
      return dispatch(session, action, body, identity, clock: () => now);
    }

    Future<Json> ios(String action, [Json body = const {}]) =>
        send(action, {'platform': 'ios', ...body}, phone);
    Future<Json> desktop(String action, [Json body = const {}]) =>
        send(action, {'platform': 'mac', ...body}, mac);
    Future<Json> agent(String action, [Json body = const {}]) =>
        send(action, {'agentKey': key, ...body});
    Matcher fails(String code) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', code));
    Future<Json> create([Json fields = const {}]) async =>
        (await ios('plannerCreate', {
              'title': 'Appointment',
              'requestId': uid(),
              ...fields,
            }))['item']
            as Json;
    Future<Json> change(String id, String status) async =>
        (await agent('plannerSet', {
              'id': id,
              'status': status,
              'requestId': uid(),
            }))['item']
            as Json;
    Future<Json> get(String id) async =>
        (await desktop('plannerGet', {'id': id}))['item'] as Json;
    Future<List> list(String action, [Json body = const {}]) async =>
        (await agent(action, body))['items'] as List;

    setUp(() async {
      now = DateTime.utc(2027, 3, 13, 19, 25);
      credentials = {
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

    test(
      'one-offs carry, overlap, close, reopen and never alter the ticket ledger',
      () async {
        final first = await create({'description': 'Dentist'});
        final id = first['id'];
        expect(first['status'], 'open');
        expect(first['start'], now.toIso8601String());
        expect(first['schedule'], {
          'mode': 'dates',
          'dates': ['2027-03-13'],
        });
        expect(await list('plannerPast'), isEmpty);
        expect(await list('plannerFuture'), isEmpty);
        now = now.add(const Duration(days: 30));
        expect((await list('plannerToday')).single['id'], id);
        expect(await list('plannerPast'), [first]);
        expect(await list('plannerFuture'), isEmpty);
        expect(await list('plannerWindow'), [first]);
        final closed = await change(id, 'completed');
        expect(closed['end'], now.toIso8601String());
        expect(await list('plannerToday'), [closed]);
        expect(await list('plannerFuture'), isEmpty);
        await expectLater(change(id, 'failed'), fails('already_closed'));
        expect((await change(id, 'open'))['end'], isNull);
        expect((await change(id, 'failed'))['status'], 'failed');
        await change(id, 'open');
        final dismissed = await change(id, 'dismissed');
        now = now.add(const Duration(days: 1));
        expect(await list('plannerToday'), isEmpty);
        expect(await list('plannerPast'), [dismissed]);
        expect(await get(id), dismissed);
        expect((await ios('state'))['tickets'], isEmpty);
        expect((await ios('state'))['tasks'], isEmpty);
      },
    );

    test(
      'civil midnight, DST, deadlines, aging, virtual future and undo',
      () async {
        final first = await create({
          'schedule': {'mode': 'daily'},
          'carry': 'day',
          'dueDays': 5,
          'dueTime': '15:30',
        });
        expect(first['expiresAt'], '2027-03-14T05:00:00.000Z');
        expect(first['deadline'], '2027-03-18T19:30:00.000Z');
        final future = await list('plannerFuture');
        expect(future, hasLength(6));
        final next = future.first;
        expect(next['status'], 'scheduled');
        expect(next['start'], '2027-03-14T05:00:00.000Z');
        expect(next['expiresAt'], '2027-03-15T04:00:00.000Z');
        await expectLater(
          change(next['id'], 'completed'),
          fails('not_started'),
        );
        expect((await change(next['id'], 'dismissed'))['status'], 'dismissed');
        expect((await change(next['id'], 'open'))['status'], 'scheduled');
        now = DateTime.utc(2027, 3, 14, 5);
        expect((await list('plannerToday')).single['id'], next['id']);
        final failed = await get(first['id']);
        expect(failed['status'], 'failed');
        expect(failed['end'], first['expiresAt']);
        await expectLater(change(first['id'], 'completed'), fails('expired'));
        await expectLater(change(first['id'], 'open'), fails('expired'));
        expect((await change(next['id'], 'completed'))['status'], 'completed');
        now = DateTime.utc(2027, 11, 7, 4);
        final fall = (await list('plannerToday')).single;
        expect(fall['start'], '2027-11-07T04:00:00.000Z');
        expect(fall['expiresAt'], '2027-11-08T05:00:00.000Z');
        expect(await list('plannerPast'), hasLength(6));
        expect(await list('plannerWindow'), hasLength(13));
        expect((await get(next['id']))['status'], 'completed');
      },
    );

    test(
      'overlapping stack copies stay independent with exact local due times',
      () async {
        final start = await create({
          'schedule': {'mode': 'daily'},
          'dueDays': 2,
          'dueTime': '17:30',
        });
        expect(start['deadline'], '2027-03-15T21:30:00.000Z');
        now = DateTime.utc(2027, 3, 15, 21, 29, 59);
        final copies = await list('plannerToday');
        expect(copies, hasLength(3));
        expect(copies.map((e) => e['id']).toSet(), hasLength(3));
        expect(copies.every((e) => e['status'] == 'open'), isTrue);
        await change(copies.last['id'], 'completed');
        now = now.add(const Duration(seconds: 1));
        expect((await get(start['id']))['status'], 'failed');
        expect((await get(copies[1]['id']))['status'], 'open');
        final closed = await create({'dueDays': 0});
        expect(closed['expiresAt'], '2027-03-16T04:00:00.000Z');
        final same = await create({'dueTime': '18:00'});
        expect(same['expiresAt'], '2027-03-15T22:00:00.000Z');
      },
    );

    test(
      'sparse replacement finds exact next dates and skips nonexistent month days',
      () async {
        final sparse = await create({
          'schedule': {
            'mode': 'dates',
            'dates': ['2028-02-29', '2027-03-13'],
          },
          'carry': 'replace',
        });
        expect(sparse['expiresAt'], '2028-02-29T05:00:00.000Z');
        final monthly = await create({
          'schedule': {
            'mode': 'monthly',
            'monthDays': [31],
          },
          'carry': 'replace',
        });
        expect(monthly['start'], '2027-03-31T04:00:00.000Z');
        expect(monthly['expiresAt'], '2027-05-31T04:00:00.000Z');
        final weekly = await create({
          'schedule': {
            'mode': 'weekly',
            'weekdays': [4, 1],
          },
          'carry': 'replace',
        });
        expect(weekly['start'], '2027-03-15T04:00:00.000Z');
        expect(weekly['expiresAt'], '2027-03-18T04:00:00.000Z');
        final distant = await list('plannerWindow', {'day': '2028-02-29'});
        final last = distant
            .where((e) => e['seriesId'] == sparse['seriesId'])
            .last;
        expect(last['status'], 'scheduled');
        expect(last['expiresAt'], isNull);
        now = DateTime.utc(2028, 2, 29, 5);
        final active = await list('plannerToday');
        expect(
          active.where((e) => e['seriesId'] == sparse['seriesId']).single['id'],
          last['id'],
        );
        expect((await get(sparse['id']))['status'], 'failed');
        expect((await get(last['id']))['status'], 'open');
      },
    );

    test(
      'stopping from a virtual occurrence keeps open work and historical outcomes',
      () async {
        final first = await create({
          'schedule': {'mode': 'daily'},
          'carry': 'replace',
        });
        now = now.add(const Duration(days: 2));
        final running = (await list('plannerToday')).single;
        final future = (await list('plannerFuture')).last;
        final stop = {'id': future['id'], 'requestId': uid()};
        final reply = await agent('plannerStop', stop);
        expect(reply['stopped'], isTrue);
        expect(await agent('plannerStop', stop), reply);
        await expectLater(get(future['id']), fails('unknown_item'));
        now = now.add(const Duration(days: 40));
        final left = (await list('plannerToday')).single;
        expect(left['id'], running['id']);
        expect(left['expiresAt'], isNull);
        expect(left['stopped'], isTrue);
        expect((await get(first['id']))['status'], 'failed');
        expect((await change(left['id'], 'dismissed'))['status'], 'dismissed');
      },
    );

    test(
      'agent scopes, concurrent retries, rotation, session binding, ownership and cascading removal',
      () async {
        final state = await desktop('state');
        expect(key, state['agentKey']);
        expect(key, isNot(state['apiId']));
        await expectLater(
          send('plannerToday', {'agentKey': state['apiId']}),
          fails('invalid_agentKey'),
        );
        await expectLater(
          send('plannerToday', {'platform': 'mac'}, phone),
          fails('unauthorized'),
        );
        await expectLater(
          agent('delete', {'confirm': true}),
          fails('unauthorized'),
        );
        await expectLater(
          agent('deleteTask', {'confirm': true}),
          fails('unauthorized'),
        );
        await expectLater(
          agent('rotateAgentKey', {'confirm': true}),
          fails('unauthorized'),
        );
        await expectLater(agent('reviewPage'), fails('unauthorized'));
        final input = {'requestId': uid(), 'title': 'Agent task'};
        final repeats = await Future.wait(
          List.generate(4, (_) => agent('plannerCreate', input)),
        );
        expect(
          repeats.toSet().map((r) => r['item']['id']).toSet(),
          hasLength(1),
        );
        final item = repeats.first['item'];
        expect(jsonEncode(repeats.first), isNot(contains(key)));
        await expectLater(
          agent('plannerCreate', {...input, 'title': 'Other'}),
          fails('request_id_conflict'),
        );
        final other = (await send('register', {
          ...credentials,
          'email': '${uid()}@example.com',
          'platform': 'ios',
        }))['token'];
        await expectLater(
          send('plannerGet', {'platform': 'ios', 'id': item['id']}, other),
          fails('unknown_item'),
        );
        await expectLater(
          ios('rotateAgentKey'),
          fails('confirmation_required'),
        );
        final rotate = {'confirm': true, 'requestId': uid()};
        final old = key;
        key = (await ios('rotateAgentKey', rotate))['agentKey'];
        expect(key, isNot(old));
        expect((await ios('rotateAgentKey', rotate))['agentKey'], key);
        await expectLater(
          send('plannerCreate', {'agentKey': old, ...input}),
          fails('invalid_agentKey'),
        );
        expect(await agent('plannerCreate', input), repeats.first);
        await ios('plannerCreate', input);
        await desktop('plannerCreate', input);
        expect(await list('plannerToday'), hasLength(3));
        await change(item['id'], 'completed');
        final persisted = (await PlanSeries.db.findFirstRow(
          sessions.build(),
          where: (s) => s.uid.equals(item['seriesId']),
        ))!;
        await ios('delete', {'confirm': true});
        await expectLater(agent('plannerToday'), fails('invalid_agentKey'));
        expect(
          await PlanSeries.db.findById(sessions.build(), persisted.id!),
          isNull,
        );
        expect(
          await PlanOutcome.db.count(
            sessions.build(),
            where: (o) => o.series.equals(persisted.id),
          ),
          0,
        );
      },
    );

    test(
      'invalid schedules, dates, fields and deadlines are rejected',
      () async {
        await expectLater(
          ios('plannerCreate', {'title': 'missing ID'}),
          fails('invalid_requestId'),
        );
        await expectLater(
          create({'rewardSeconds': 60}),
          fails('invalid_fields'),
        );
        await expectLater(create({'title': '  '}), fails('invalid_title'));
        await expectLater(
          create({'dueTime': '14:25'}),
          fails('invalid_dueTime'),
        );
        await expectLater(
          create({'dueTime': '24:00'}),
          fails('invalid_dueTime'),
        );
        await expectLater(create({'dueDays': -1}), fails('invalid_dueDays'));
        await expectLater(
          create({
            'schedule': {
              'mode': 'weekly',
              'weekdays': [0],
            },
          }),
          fails('invalid_weekdays'),
        );
        await expectLater(
          create({
            'schedule': {
              'mode': 'monthly',
              'monthDays': [31, 31],
            },
          }),
          fails('invalid_monthDays'),
        );
        for (final raw in [
          [],
          ['2027-03-12'],
          ['2027-02-29'],
          ['2027-04-31'],
          ['2027-04-01', '2027-04-01'],
        ]) {
          await expectLater(
            create({
              'schedule': {'mode': 'dates', 'dates': raw},
            }),
            fails('invalid_dates'),
          );
        }
        await expectLater(
          list('plannerWindow', {'day': '2027-02-29'}),
          fails('invalid_day'),
        );
        expect(await list('plannerToday'), isEmpty);
      },
    );

    test(
      'large stacks use a stable server cursor without materializing years of rows',
      () async {
        final first = await create({
          'schedule': {'mode': 'daily'},
        });
        now = now.add(const Duration(days: 505));
        final before = await ios('plannerToday');
        expect(before['items'], hasLength(500));
        final after = await ios('plannerToday', {
          'cursor': before['nextCursor'],
        });
        expect(after['items'], hasLength(6));
        expect(after.containsKey('nextCursor'), isFalse);
        final combined = [...before['items'], ...after['items']];
        expect(combined.map((t) => t['id']).toSet(), hasLength(506));
        expect(combined.first['id'], first['id']);
        final upcoming = await ios('plannerFuture');
        expect(upcoming['items'], hasLength(6));
        expect(
          upcoming['items'].every((o) => o['status'] == 'scheduled'),
          isTrue,
        );
        expect(upcoming.containsKey('nextCursor'), isFalse);
        await expectLater(
          ios('plannerToday', {'cursor': 'bad'}),
          fails('invalid_cursor'),
        );
      },
    );

    test(
      'review pagination orders active work first and returns only a restricted preview',
      () async {
        final raw = (await Account.db.findFirstRow(
          sessions.build(),
          where: (a) => a.agentKey.equals(key),
        ))!;
        final statuses = [
          'approved',
          'error',
          'rejected',
          ...List.filled(6, 'pending'),
          'running',
        ];
        final rows = await Review.db.insert(sessions.build(), [
          for (final status in statuses)
            Review(
              owner: raw.id!,
              uid: uid(),
              taskId: uid(),
              kind: 'photo',
              createdAt: now,
              day: '2027-03-13',
              platform: 'ios',
              seconds: 0,
              reserved: 1,
              rewardSeconds: 20,
              status: status,
              message: 'Example',
              logPath: '/private',
              leaseUntil: now.add(const Duration(minutes: 10)),
            ),
        ]);
        final preview = await ios('state', {'reviewPreview': true});
        expect(preview['pendingCount'], 7);
        expect(preview['reviews'], hasLength(5));
        expect(preview['reviews'].first['status'], 'running');
        expect((await ios('state'))['reviews'], hasLength(10));
        final gathered = <String>[];
        for (var i = 0; i < 4; i++) {
          final page = await ios('reviewPage', {'page': i, 'pageSize': 3});
          expect(page['total'], 10);
          for (final r in page['reviews']) {
            expect(r.containsKey('logPath'), isFalse);
            gathered.add(r['id']);
          }
        }
        expect(gathered, [
          rows.last.uid,
          ...rows.skip(3).take(6).map((r) => r.uid),
          rows[1].uid,
          rows[2].uid,
          rows.first.uid,
        ]);
        expect(
          (await desktop('reviewPage'))['reviews'].first['logPath'],
          '/private',
        );
        await expectLater(
          ios('reviewPage', {'page': -1}),
          fails('invalid_page'),
        );
        await expectLater(
          ios('reviewPage', {'pageSize': 101}),
          fails('invalid_pageSize'),
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
