import 'dart:convert';

import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart' show Photo, Review;
import 'package:backend_server/src/service.dart';
import 'package:backend_server/src/validation.dart';
import 'package:image/image.dart' as img;
import 'package:serverpod_auth_idp_server/core.dart' show AuthServices;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Agent review queue', (sessions, _) {
    setUpAll(() => initializeAuth(sessions.build().serverpod));
    late DateTime now;
    late Json credentials;
    late String phone, key, mac;
    final image = base64Encode(img.encodeJpg(img.Image(width: 4, height: 4)));
    const practice = {
      'kind': 'photo',
      'title': 'Piano practice',
      'description': 'Play one scale',
      'question': 'Is there a piano?',
      'dailyLimit': 1,
      'rewardSeconds': 180,
    };
    Matcher fails(String code) =>
        throwsA(isA<Failure>().having((e) => e.code, 'code', code));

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
        send(action, {'agentKey': key, ...fields});
    Future<Json> inspect(String id) => agent('reviewInspect', {'reviewId': id});

    setUp(() async {
      // 23:58 on December 28 in São Paulo.
      now = DateTime.utc(2026, 12, 29, 2, 58);
      credentials = {
        'email': '${uid()}@example.com',
        'password': secret(),
        'timezone': 'America/Sao_Paulo',
      };
      phone = (await send('register', {
        ...credentials,
        'platform': 'ios',
      }))['token'];
      key = (await ios('state'))['agentKey'];
    });
    tearDown(() => ios('delete', {'confirm': true}));

    Future<void> loginMac() async {
      mac = (await send('login', {...credentials, 'platform': 'mac'}))['token'];
    }

    Future<String> photo([String? id]) async {
      final task = id ?? (await ios('create', practice))['tasks'].single['id'];
      return (await ios('photo', {
        'taskId': task,
        'image': image,
        'requestId': uid(),
      }))['reviews'].last['id'];
    }

    Future<String> submitPlan(String id, Json proof) async =>
        (await ios('plannerSet', {
          'id': id,
          'status': 'completed',
          'requestId': uid(),
          ...proof,
        }))['item']['reviewId'];

    Future<String> plan([Json fields = const {}]) async =>
        (await ios('plannerCreate', {
          'title': 'Lesson',
          'description': 'Piano',
          'question': 'Is there a receipt?',
          'requestId': uid(),
          ...fields,
        }))['item']['id'];

    Json decision(Json evidence, [String status = 'approved']) => {
      'reviewId': evidence['reviewId'],
      'inspectionId': evidence['inspectionId'],
      'requestId': uid(),
      'status': status,
      'message': status == 'approved' ? 'Verified' : 'Missing receipt',
    };

    test('only an active reviewer enables photos, never video', () async {
      await expectLater(ios('create', practice), fails('desktop_required'));
      await agent('habitsToday');
      await expectLater(ios('create', practice), fails('desktop_required'));
      expect(await agent('reviewsList'), {'reviews': [], 'total': 0});
      final state = await ios('habitState');
      expect(state['agentReviewerAt'], now.toIso8601String());
      expect(state['desktopAt'], isNull);
      await expectLater(
        ios('create', {...practice, 'kind': 'video'}),
        fails('desktop_required'),
      );
      final task = (await ios('create', practice))['tasks'].single['id'];
      now = now.add(const Duration(hours: 24));
      await expectLater(photo(task), fails('desktop_required'));
      await agent('reviewsList');
      final proof = await inspect(await photo(task));
      final rotated = await ios('rotateAgentKey', {
        'confirm': true,
        'requestId': uid(),
      });
      expect(rotated['agentReviewerAt'], isNull);
      await expectLater(agent('reviewsList'), fails('invalid_agentKey'));
      key = rotated['agentKey'];
      await expectLater(
        agent('reviewDecide', decision(proof)),
        fails('invalid_inspection'),
      );
      expect((await agent('reviewsList'))['total'], 1);
    });

    test(
      'separates accounts and credentials, limits list fields and paging',
      () async {
        await agent('reviewsList');
        final id = await photo();
        final second = await submitPlan(await plan(), {
          'evidence': 'Private proof',
        });
        final firstPage = await agent('reviewsList', {'pageSize': 1});
        expect(firstPage['total'], 2);
        final first = firstPage['reviews'].single as Json;
        expect(first['reviewId'], id);
        expect(
          first.keys,
          unorderedEquals([
            'reviewId',
            'taskId',
            'kind',
            'title',
            'createdAt',
            'day',
            'seconds',
            'hasImage',
            'status',
          ]),
        );
        final next = await agent('reviewsList', {'pageSize': 1, 'page': 1});
        expect(next['reviews'].single['reviewId'], second);
        expect(jsonEncode(next), isNot(contains('Private proof')));
        await expectLater(
          agent('reviewsList', {'pageSize': 51}),
          fails('invalid_pageSize'),
        );
        await expectLater(
          agent('reviewsList', {'section': 'history'}),
          fails('invalid_fields'),
        );
        await expectLater(
          send('reviewsList', {'agentKey': key}, phone),
          fails('invalid_agentKey'),
        );
        await expectLater(
          ios('reviewInspect', {'reviewId': id}),
          fails('invalid_agentKey'),
        );
        await expectLater(
          agent('reviewPhoto', {'reviewId': id}),
          fails('unauthorized'),
        );
        final other = (await send('register', {
          ...credentials,
          'email': '${uid()}@example.com',
          'platform': 'ios',
        }))['token'];
        try {
          final otherKey = (await send('state', {
            'platform': 'ios',
          }, other))['agentKey'];
          expect(
            (await agent('reviewsList', {'agentKey': otherKey}))['total'],
            0,
          );
          await expectLater(
            agent('reviewInspect', {'agentKey': otherKey, 'reviewId': id}),
            fails('unknown_review'),
          );
          await expectLater(
            agent('reviewDecide', {
              ...decision(await inspect(id)),
              'agentKey': otherKey,
            }),
            fails('unknown_review'),
          );
        } finally {
          await send('delete', {'platform': 'ios', 'confirm': true}, other);
        }
      },
    );

    test(
      'frozen photo prompt, late approval and retries pay only once',
      () async {
        await agent('reviewsList');
        final id = await photo();
        final taskId = (await agent('reviewsList'))['reviews'].single['taskId'];
        await ios('editTask', {
          'taskId': taskId,
          'title': 'Changed',
          'question': 'Changed?',
          'description': 'Changed',
        });
        now = now.add(const Duration(minutes: 4));
        final evidence = await inspect(id);
        expect(evidence['question'], practice['question']);
        expect(evidence['description'], practice['description']);
        expect(evidence['title'], practice['title']);
        expect(evidence['image'], image);
        expect(evidence['unitSeconds'], 0);
        expect(evidence['rewardSeconds'], 180);
        expect(evidence['day'], '2026-12-28');
        final request = decision(evidence);
        final paid = await agent('reviewDecide', request);
        expect(paid, {
          'reviewId': id,
          'taskId': taskId,
          'kind': 'photo',
          'status': 'approved',
          'day': '2026-12-28',
          'awardedSeconds': 180,
        });
        expect(await agent('reviewDecide', request), paid);
        await expectLater(
          agent('reviewDecide', {...request, 'message': 'Other'}),
          fails('request_id_conflict'),
        );
        await expectLater(
          agent('reviewDecide', decision(evidence)),
          fails('review_unavailable'),
        );
        await expectLater(inspect(id), fails('review_unavailable'));
        expect((await agent('reviewsList'))['total'], 0);
        final state = await ios('state');
        final earned = (state['tickets'] as List).cast<Json>().where(
          (t) => t['taskId'] == taskId,
        );
        expect(earned.single['day'], '2026-12-28');
        expect(earned.single['seconds'], 180);
        expect(state['reviews'].single['model'], 'agent');
        expect(state['tasks'].single['streakDays'], 1);
        expect(
          await Photo.db.count(
            sessions.build(),
            where: (p) => p.reviewId.equals(id),
          ),
          0,
        );
      },
    );

    test(
      'one-use inspection, validation and rejection release reserved capacity',
      () async {
        now = now.subtract(const Duration(hours: 1));
        await agent('reviewsList');
        final id = await photo();
        final fake = decision({'reviewId': id, 'inspectionId': secret()});
        await expectLater(
          agent('reviewDecide', fake),
          fails('invalid_inspection'),
        );
        final replaced = decision(await inspect(id));
        final expired = decision(await inspect(id));
        await expectLater(
          agent('reviewDecide', replaced),
          fails('invalid_inspection'),
        );
        now = now.add(const Duration(minutes: 15));
        await expectLater(
          agent('reviewDecide', expired),
          fails('invalid_inspection'),
        );
        final fresh = await inspect(id);
        final rejected = decision(fresh, 'rejected');
        await expectLater(
          agent('reviewDecide', {...rejected, 'status': 'error'}),
          fails('invalid_status'),
        );
        await expectLater(
          agent('reviewDecide', {...rejected, 'message': ' '}),
          fails('invalid_message'),
        );
        await expectLater(
          agent('reviewDecide', {...rejected, 'requestId': null}),
          fails('invalid_requestId'),
        );
        await expectLater(
          agent('reviewDecide', {...rejected, 'model': 'forged'}),
          fails('invalid_fields'),
        );
        expect((await agent('reviewDecide', rejected))['awardedSeconds'], 0);
        expect((await ios('state'))['tickets'], isEmpty);
        expect(await photo(fresh['taskId']), isNot(id));
      },
    );

    test(
      'planner proof includes the precise occurrence, duration and rate',
      () async {
        final id = await plan({'unitSeconds': 60, 'rewardSeconds': 20});
        now = now.add(const Duration(days: 1));
        final submission = now;
        final proof = await submitPlan(id, {
          'evidence': 'Lesson 18:00 to 18:19',
          'image': image,
          'minutes': 19,
        });
        now = now.add(const Duration(hours: 3));
        final evidence = await inspect(proof);
        expect(evidence['kind'], 'planner');
        expect(evidence['createdAt'], submission.toIso8601String());
        expect(evidence['occurrenceDay'], '2026-12-28');
        expect(evidence['day'], '2026-12-29');
        expect(evidence['timezone'], 'America/Sao_Paulo');
        expect(evidence['unitSeconds'], 60);
        expect(evidence['rewardSeconds'], 20);
        expect(evidence['seconds'], 1140);
        expect(evidence['minutes'], 19);
        expect(evidence['image'], image);
        expect(evidence['evidence'], 'Lesson 18:00 to 18:19');
        expect(evidence['question'], 'Is there a receipt?');
        final request = decision(evidence);
        final approved = await agent('reviewDecide', request);
        expect(approved['awardedSeconds'], 380);
        expect(await agent('reviewDecide', request), approved);
        expect((await ios('state'))['tickets'].single['day'], '2026-12-29');
        final result = (await ios('plannerGet', {'id': id}))['item'];
        expect(result['end'], submission.toIso8601String());
        expect(result['status'], 'completed');
        expect(result['awardedSeconds'], 380);
        expect(
          (await Review.db.findFirstRow(
            sessions.build(),
            where: (r) => r.uid.equals(proof),
          ))!.evidence,
          isNull,
        );
        expect(
          await Photo.db.count(
            sessions.build(),
            where: (p) => p.reviewId.equals(proof),
          ),
          0,
        );
      },
    );

    test(
      'text-only rejection records the reason, then allows resubmission',
      () async {
        final id = await plan();
        final original = await submitPlan(id, {'evidence': 'Wrong day'});
        final evidence = await inspect(original);
        expect(evidence['hasImage'], isFalse);
        expect(evidence, isNot(contains('image')));
        expect(evidence['evidence'], 'Wrong day');
        final request = decision(evidence, 'rejected');
        await agent('reviewDecide', request);
        final result = (await ios('plannerGet', {'id': id}))['item'];
        expect(result['status'], 'open');
        expect(result['reviewMessage'], 'Missing receipt');
        final next = await submitPlan(id, {'image': image});
        expect(next, isNot(original));
        await expectLater(
          agent('reviewDecide', {
            ...request,
            'reviewId': next,
            'requestId': uid(),
          }),
          fails('invalid_inspection'),
        );
        expect((await ios('state'))['tickets'], isEmpty);
      },
    );

    test(
      'Mac preempts an inspection, agent can re-inspect technical errors',
      () async {
        await loginMac();
        final id = await photo();
        final inspected = await inspect(id);
        final lease = await desktop('claim');
        expect(lease['reviewId'], id);
        expect((await agent('reviewsList'))['total'], 0);
        await expectLater(inspect(id), fails('review_unavailable'));
        await expectLater(
          agent('reviewDecide', decision(inspected)),
          fails('review_unavailable'),
        );
        final result = {
          'reviewId': id,
          'lease': lease['lease'],
          'status': 'error',
          'message': 'Offline',
          'logPath': '/private/log/path',
        };
        await desktop('result', result);
        final row = (await agent('reviewsList'))['reviews'].single;
        expect(row['status'], 'error');
        await expectLater(
          agent('reviewDecide', decision(inspected)),
          fails('invalid_inspection'),
        );
        final retry = await inspect(id);
        expect(retry, isNot(contains('logPath')));
        expect(retry, isNot(contains('message')));
        expect(retry['image'], image);
        await agent('reviewDecide', decision(retry));
        await expectLater(
          desktop('result', {...result, 'status': 'approved'}),
          fails('invalid_lease'),
        );
        final state = await desktop('state');
        expect(state['reviews'].single['logPath'], isNull);
        expect(state['reviews'].single['model'], 'agent');
        expect((await desktop('claim')), isEmpty);
      },
    );

    test(
      'never exposes videos, recovers expired Mac claims without a second client',
      () async {
        await loginMac();
        final videoId = (await desktop('create', {
          ...practice,
          'kind': 'video',
        }))['tasks'].single['id'];
        final video = await desktop('video', {
          'taskId': videoId,
          'seconds': 120,
        });
        final id = await submitPlan(await plan(), {'image': image});
        final claim = await desktop('claim', {'planner': true});
        expect(claim['reviewId'], id);
        expect((await agent('reviewsList'))['total'], 0);
        await expectLater(inspect(video['reviewId']), fails('unknown_review'));
        now = now.add(const Duration(minutes: 16));
        expect((await agent('reviewsList'))['reviews'].single['reviewId'], id);
        final proof = await inspect(id);
        expect(proof['image'], image);
        await agent('reviewDecide', decision(proof));
        await expectLater(
          desktop('result', {
            'reviewId': id,
            'lease': claim['lease'],
            'status': 'approved',
          }),
          fails('invalid_lease'),
        );
      },
    );

    test(
      'concurrent Mac claim and agent decision have a single winner',
      () async {
        await loginMac();
        final id = await submitPlan(await plan(), {'image': image});
        final request = decision(await inspect(id));
        Future<Json> resolve() async {
          try {
            return await agent('reviewDecide', request);
          } on Failure catch (e) {
            if (e.code != 'review_unavailable') rethrow;
            return {};
          }
        }

        final outcomes = await Future.wait([
          desktop('claim', {'planner': true}),
          resolve(),
        ]);
        expect(outcomes.where((r) => r.isNotEmpty), hasLength(1));
        if (outcomes.first.isNotEmpty) {
          await desktop('result', {
            'reviewId': id,
            'lease': outcomes.first['lease'],
            'status': 'approved',
          });
        } else {
          expect(outcomes.last['status'], 'approved');
        }
        expect((await ios('state'))['tickets'], hasLength(1));
        expect((await agent('reviewsList'))['total'], 0);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
