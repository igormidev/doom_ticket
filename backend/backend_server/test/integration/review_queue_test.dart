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
  withServerpod('Mac review queue', (sessions, _) {
    setUpAll(() => initializeAuth(sessions.build().serverpod));
    var now = DateTime.utc(2026, 12, 24, 12);
    late String mac, phone, task;
    final photo = base64Encode(img.encodeJpg(img.Image(width: 8, height: 8)));

    Future<Json> send(String action, Json body, [String? token]) async {
      final session = sessions.build();
      final identity = token == null
          ? null
          : await AuthServices.instance.authenticationHandler(session, token);
      return dispatch(session, action, body, identity, clock: () => now);
    }

    Future<Json> desktop(String action, [Json body = const {}]) =>
        send(action, {'platform': 'mac', ...body}, mac);
    Future<Json> mobile(String action, [Json body = const {}]) =>
        send(action, {'platform': 'ios', ...body}, phone);
    Future<Json> page(String section, [int index = 0, int size = 20]) =>
        desktop('reviewPage', {
          'section': section,
          'page': index,
          'pageSize': size,
        });
    Future<Json> select(String id) =>
        desktop('claim', {'selected': true, 'reviewId': id, 'planner': true});
    Future<Json> finish(Json lease, String status) {
      now = now.add(const Duration(seconds: 3));
      return desktop('result', {
        'reviewId': lease['reviewId'],
        'lease': lease['lease'],
        'status': status,
        'message': 'Synthetic decision',
        'reviewPreview': true,
      });
    }

    Future<String> submit() async {
      final result = await mobile('photo', {'taskId': task, 'image': photo});
      return result['reviews'].last['id'] as String;
    }

    Matcher fails(String code) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', code));

    setUp(() async {
      final credentials = {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'Etc/UTC',
      };
      phone = (await send('register', {
        ...credentials,
        'platform': 'ios',
      }))['token'];
      addTearDown(() async {
        await mobile('delete', {'confirm': true});
      });
      mac = (await send('login', {...credentials, 'platform': 'mac'}))['token'];
      task = (await mobile('create', {
        'kind': 'photo',
        'title': 'Synthetic image',
        'question': 'Is it square?',
        'rewardSeconds': 300,
        'dailyLimit': 10,
      }))['tasks'].single['id'];
    });

    test(
      'selected items never fall back to an unselected photo, including stale and foreign IDs',
      () async {
        final first = await submit();
        final second = await submit();
        await expectLater(
          desktop('claim', {'selected': true}),
          fails('invalid_reviewId'),
        );
        await expectLater(
          desktop('claim', {'selected': 'yes'}),
          fails('invalid_selected'),
        );
        await expectLater(
          mobile('claim', {'selected': true, 'reviewId': second}),
          fails('mac_only'),
        );
        final other = await send('register', {
          'platform': 'mac',
          'email': '${uid()}@example.com',
          'password': secret(),
          'timezone': 'Etc/UTC',
        });
        addTearDown(() async {
          await send('delete', {
            'platform': 'mac',
            'confirm': true,
          }, other['token']);
        });
        expect(
          await send('claim', {
            'platform': 'mac',
            'selected': true,
            'reviewId': second,
          }, other['token']),
          isEmpty,
        );
        expect(await select(uid()), isEmpty);
        final lease = await select(second);
        expect(lease['taskId'], task);
        expect(lease['reviewId'], second);
        expect(lease['image'], photo);
        await expectLater(select(first), fails('review_busy'));
        expect((await page('queue'))['reviews'].first['id'], second);
        await finish(lease, 'approved');
        expect(await select(second), isEmpty);
        expect((await page('queue'))['reviews'].single['id'], first);
        expect((await page('history'))['reviews'].single['id'], second);
        expect((await desktop('claim'))['reviewId'], first);
      },
    );

    test(
      'history is newest run first, including errors, retries and legacy rows',
      () async {
        final first = await submit();
        final second = await submit();
        final third = await submit();
        await finish(await select(third), 'approved');
        // Downgrade one decision to a pre-migration row.
        await Review.db.updateWhere(
          sessions.build(),
          where: (r) => r.uid.equals(third),
          columnValues: (r) => [r.lastRunAt(null)],
        );
        await finish(await select(second), 'rejected');
        await finish(await select(first), 'error');
        expect((await page('queue'))['total'], 0);
        final recent = await page('history', 0, 2);
        expect(recent['total'], 3);
        expect(recent['reviews'].first['id'], first);
        expect(recent['reviews'].first['completedAt'], now.toIso8601String());
        expect(recent['reviews'].first['hasImage'], isTrue);
        expect(recent['reviews'].last['id'], second);
        expect((await page('history', 1, 2))['reviews'].single['id'], third);
        expect((await page('history', 2, 2))['reviews'], isEmpty);
        expect(await select(first), isEmpty);
        final retry = await desktop('claim', {'reviewId': first});
        expect(retry['image'], photo);
        expect((await page('history'))['total'], 2);
        await finish(retry, 'approved');
        expect((await page('history'))['reviews'].first['hasImage'], isFalse);
        expect((await mobile('reviewPage'))['total'], 3);
        await expectLater(page('unrelated'), fails('invalid_section'));
      },
    );

    test(
      'the automatic task worker never consumes a pending habit selection',
      () async {
        final waiting = await submit();
        final plan = await mobile('plannerCreate', {
          'title': 'Exercise',
          'description': 'Add 2 and 2.',
          'question': 'Is the answer 4?',
          'requestId': uid(),
        });
        final item = await mobile('plannerSet', {
          'id': plan['item']['id'],
          'status': 'completed',
          'evidence': '2 + 2 = 4',
          'requestId': uid(),
        });
        final job = await desktop('claim', {
          'planner': true,
          'plannerOnly': true,
        });
        expect(job['reviewId'], item['item']['reviewId']);
        await finish(job, 'approved');
        expect(
          await desktop('claim', {'planner': true, 'plannerOnly': true}),
          isEmpty,
        );
        expect((await select(waiting))['reviewId'], waiting);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
