import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/smoke.dart https://doomticket.serverpod.space',
    );
    exitCode = 64;
    return;
  }
  await smoke(Uri.parse(args.single));
}

/// A fresh isolated account, deleted in finally. Never accepts real credentials
/// and never emits a secret, task ID, user data or response body.
Future<void> smoke(Uri origin) async {
  if (origin.host.isEmpty ||
      origin.userInfo.isNotEmpty ||
      !(origin.scheme == 'https' ||
          origin.scheme == 'http' &&
              {'localhost', '127.0.0.1', '::1'}.contains(origin.host))) {
    throw ArgumentError('Use HTTPS or a loopback HTTP address.');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  String? phone;
  String? mac;
  var calls = 0;
  void verify(bool condition, String label) {
    if (!condition) throw StateError('Check failed: $label');
  }

  Future<Json> post(
    String action, [
    Json body = const {},
    String platform = 'ios',
    Set<int> statuses = const {200},
  ]) async {
    final token = platform == 'mac'
        ? mac
        : platform == 'ios'
        ? phone
        : null;
    final request = await client.postUrl(origin.resolve('/v1/$action'));
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    if (token != null && action != 'login' && action != 'register') {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    request.add(
      utf8.encode(
        jsonEncode({if (platform != 'api') 'platform': platform, ...body}),
      ),
    );
    final response = await request.close().timeout(const Duration(seconds: 60));
    final contents = await utf8
        .decodeStream(response)
        .timeout(const Duration(seconds: 60));
    calls++;
    if (action == 'reviewPhoto' || action == 'reviewInspect') {
      verify(
        response.headers.value(HttpHeaders.cacheControlHeader) == 'no-store',
        'private image cache policy',
      );
    }
    verify(
      statuses.contains(response.statusCode),
      '$action returned HTTP ${response.statusCode}',
    );
    return jsonDecode(contents) as Json;
  }

  Future<String> task(
    String kind, [
    Json fields = const {},
    String platform = 'ios',
  ]) async {
    final data = await post('create', {
      'title': 'Doom Ticket smoke test',
      'description': 'Temporary test. No real user data.',
      'rewardSeconds': 300,
      'dailyLimit': 2,
      'kind': kind,
      'requestId': const Uuid().v4(),
      ...fields,
    }, platform);
    return data['tasks'].last['id'] as String;
  }

  try {
    final credentials = {
      'email': 'smoke-${const Uuid().v4()}@example.com',
      'password': const Uuid().v4(),
      'timezone': 'Etc/UTC',
    };
    phone = (await post('register', credentials))['token'] as String;
    String? apiId;
    String? agentKey;
    String? completionId;
    String? durationId;
    try {
      await post('register', credentials, 'ios', {409});
      await post(
        'login',
        {...credentials, 'password': const Uuid().v4()},
        'mac',
        {401},
      );
      mac = (await post('login', credentials, 'mac'))['token'] as String;
      await post('logout', {}, 'mac');
      await post('state', {}, 'mac', {401});
      mac = (await post('login', credentials, 'mac'))['token'] as String;
      final state = await post('state');
      apiId = state['apiId'] as String;
      agentKey = state['agentKey'] as String;
      verify(agentKey != apiId, 'distinct restricted credentials');
      verify(
        state['email'] == credentials['email'] &&
            state['tasks'].isEmpty &&
            state['userId'] == (await post('state', {}, 'mac'))['userId'],
        'cross-device email sign-in',
      );
      final day = state['now'].toString().substring(0, 10);
      final previousDay = DateTime.parse(state['now'])
          .toUtc()
          .subtract(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      final id = await task('api');
      completionId = id;
      final edit = await post('reward', {'taskId': id, 'rewardSeconds': 900});
      verify(
        edit['tasks'].single['rewardSeconds'] == 300 &&
            edit['tasks'].single['pending']['rewardSeconds'] == 900,
        'delayed edit',
      );
      final patch = {
        'taskId': id,
        'title': 'Edited smoke task',
        'description': '',
        'requestId': const Uuid().v4(),
      };
      await post('editTask', patch, 'mac');
      final renamed = await post('editTask', patch, 'mac');
      verify(
        renamed['tasks'].single['title'] == patch['title'] &&
            renamed['tasks'].single['description'] == '' &&
            renamed['tasks'].single['pending']['at'] ==
                edit['tasks'].single['pending']['at'],
        'metadata retries preserve pending reward',
      );
      await post('editTask', {'taskId': id, 'rewardSeconds': 1}, 'ios', {400});
      await post(
        'editTask',
        {'taskId': id, 'question': 'Invalid'},
        'ios',
        {400},
      );
      verify(
        (await post('cancel', {'taskId': id}))['tasks'].single['pending'] ==
            null,
        'cancel',
      );
      final meter = await task('api', {
        'unitSeconds': 60,
        'rewardSeconds': 120,
        'dailyLimit': 600,
      });
      durationId = meter;
      final usage = await task('usage', {
        'goalSeconds': 120,
        'apps': {
          'ios': ['personal-test'],
        },
      });
      final list =
          (await post('list', {'apiId': apiId}, 'api'))['tasks'] as List;
      verify(
        list.length == 2 &&
            list.any((t) => t['type'] == 'duration') &&
            list.any(
              (t) => t['type'] == 'complete' && t['title'] == patch['title'],
            ),
        'agent scope',
      );
      await post('complete', {'taskId': usage}, 'api', {404});
      await post('complete', {'taskId': meter}, 'api', {400});
      final request = {'taskId': id, 'requestId': const Uuid().v4()};
      final repeats = await Future.wait(
        List.generate(3, (_) => post('complete', request, 'api')),
      );
      verify(repeats.every((r) => r['done'] == 1), 'idempotent retries');
      final races = await Future.wait(
        List.generate(
          3,
          (_) => post('complete', {'taskId': id}, 'api', {200, 409}),
        ),
      );
      verify(
        races.where((r) => r['done'] == 2).length == 1 &&
            races.where((r) => r['error'] == 'daily_limit').length == 2,
        'concurrent daily cap',
      );
      final timed = {'taskId': meter, 'seconds': 240};
      verify(
        (await post('duration', timed, 'api'))['awardedSeconds'] == 480,
        'ratio',
      );
      verify(
        (await post('duration', timed, 'api'))['awardedSeconds'] == 120,
        'partial cap',
      );
      await post('duration', timed, 'api', {409});
      final selected = await post('apps', {
        'taskId': usage,
        'apps': ['org.example.Test'],
      }, 'mac');
      final historyTasks = (selected['tasks'] as List).cast<Json>();
      final measured = historyTasks.firstWhere((t) => t['id'] == meter);
      final timedDay = (measured['history'] as List).single;
      verify(
        measured['createdDay'] == day &&
            measured['historyDay'] == day &&
            measured['hasHistory'] == true &&
            timedDay['day'] == day &&
            timedDay['completions'] == 2 &&
            timedDay['done'] == 600 &&
            timedDay['progressSeconds'] == 480 &&
            historyTasks.last['hasHistory'] == false,
        'native habit history separates activity from capped rewards',
      );
      verify(
        selected['tasks'].last['apps']['ios'].length == 1,
        'preserve other platform',
      );
      final report = {'taskId': usage, 'day': day, 'seconds': 60};
      await post('usage', report, 'mac');
      await post('usage', report);
      final repeated = await post('usage', report);
      verify(
        repeated['tasks'].last['done'] == 1 && repeated['tickets'].length == 5,
        'usage aggregation',
      );
      final retro = await post('usage', {
        ...report,
        'seconds': 120,
        'day': previousDay,
      });
      verify(
        retro['tickets'].length == 6 && retro['tasks'].last['done'] == 1,
        'yesterday credit',
      );
      final pos = {'latitude': 0, 'longitude': 0};
      final visit = await task('place', {...pos, 'radius': 50});
      final check = {'taskId': visit, ...pos, 'action': 'check'};
      await post('place', check, 'mac', {403});
      await post('place', {...check, 'latitude': 1}, 'ios', {409});
      final visitState = await post('place', check);
      verify(visitState['tickets'].length == 7, 'location');
      final use = {
        'ticketId': visitState['tickets'].first['id'],
        'target': 'example.org',
        'requestId': const Uuid().v4(),
      };
      final redeemed = await post('use', use, 'mac');
      verify(
        redeemed['tickets'].first['usedOn'] == 'mac' &&
            redeemed['events'].length == 8,
        'redemption and analytics',
      );
      await post('use', use, 'mac');
      await post('use', use, 'ios', {409});
      await post(
        'use',
        {'ticketId': visitState['tickets'].last['id']},
        'mac',
        {409},
      );
      final activity = await post('activity', {
        'ticketId': use['ticketId'],
        'targets': {'example.org': 1},
      }, 'mac');
      verify(
        activity['tickets'].first['targets']['example.org'] == 1,
        'target analytics',
      );
      const question = {'question': 'Synthetic review payload'};
      final photo = await task('photo', question);
      final jpeg = base64Encode(
        img.encodeJpg(img.Image(width: 32, height: 32)),
      );
      final submitted = await post('photo', {'taskId': photo, 'image': jpeg});
      final readPhoto = {
        'reviewId': submitted['reviews'].single['id'],
        'thumbnail': true,
      };
      final small = await post('reviewPhoto', readPhoto);
      verify(
        small.length == 1 &&
            img.decodeJpg(base64Decode(small['image']))?.width == 32,
        'pending review thumbnail',
      );
      await post('editTask', {
        'taskId': photo,
        'title': 'Changed after submission',
        'description': 'Change must not affect a submitted job',
        'question': 'New review criteria',
      });
      await post('claim', {}, 'ios', {403});
      final lease = await post('claim', {}, 'mac');
      final original = await post('reviewPhoto', {
        ...readPhoto,
        'thumbnail': false,
      }, 'mac');
      verify(
        original.length == 1 && original['image'] == jpeg,
        'running review photo',
      );
      final preview = await post('state', {'reviewPreview': true});
      verify(
        preview['pendingCount'] == 1 &&
            preview['reviews'].single['status'] == 'running',
        'running claim in restricted queue preview',
      );
      verify(
        lease['image'] == jpeg &&
            lease['description'] == 'Temporary test. No real user data.' &&
            lease['question'] == question['question'] &&
            lease['title'] == 'Doom Ticket smoke test',
        'photo round trip and original review criteria',
      );
      final verdict = {
        'reviewId': lease['reviewId'],
        'lease': lease['lease'],
        'status': 'rejected',
        'message': 'Test only',
      };
      final denied = await post('result', verdict, 'mac');
      verify(
        denied['tickets'].length == 7 &&
            denied['reviews'].single['status'] == 'rejected',
        'review rejection',
      );
      await post('result', verdict, 'mac', {409});
      final unavailable = await post('reviewPhoto', readPhoto, 'ios', {404});
      verify(
        unavailable['error'] == 'missing_photo',
        'resolved photo unavailable',
      );
      verify((await post('claim', {}, 'mac')).isEmpty, 'queue drained');
      final video = await task('video', {
        ...question,
        'unitSeconds': 60,
        'rewardSeconds': 20,
        'dailyLimit': 120,
      }, 'mac');
      await post('editTask', {
        'taskId': video,
        'title': 'Edited video',
        'description': 'New instructions',
        'question': 'Updated video criteria',
      });
      final clip = await post('video', {
        'taskId': video,
        'seconds': 120,
      }, 'mac');
      verify(
        clip['title'] == 'Edited video' &&
            clip['description'] == 'New instructions' &&
            clip['question'] == 'Updated video criteria',
        'video lease uses criteria at submission',
      );
      final approved = await post('result', {
        ...clip,
        'status': 'approved',
        'message': 'Test only',
      }, 'mac');
      final older = await post('reviewPage', {'page': 1, 'pageSize': 1});
      verify(
        older['total'] == 2 &&
            older['reviews'].single['id'] == lease['reviewId'],
        'server review pagination',
      );
      verify(
        approved['tickets'].first['seconds'] == 40 &&
            approved['tickets'].length == 8,
        'immediate video decision',
      );
      final editRate = await post('reward', {
        'taskId': video,
        'rewardSeconds': 30,
        'unitSeconds': 120,
        'dailyLimit': 20,
      });
      verify(
        editRate['tasks'].last['unitSeconds'] == 120 &&
            editRate['tasks'].last['rewardSeconds'] == 30 &&
            editRate['tasks'].last['done'] == 40 &&
            editRate['tasks'].last['dailyLimit'] == 20,
        'rate reduction and cap below earned progress',
      );
      final delayed = await post('reward', {
        'taskId': video,
        'rewardSeconds': 15,
        'unitSeconds': 30,
      });
      verify(
        delayed['tasks'].last['pending']['unitSeconds'] == 30 &&
            delayed['tasks'].last['unitSeconds'] == 120,
        'higher effective rate delayed despite smaller numerator',
      );
      await post('deleteTask', {'taskId': video}, 'ios', {400});
      final removed = await post('deleteTask', {
        'taskId': video,
        'confirm': true,
        'requestId': const Uuid().v4(),
      });
      verify(
        (removed['tasks'] as List).every((t) => t['id'] != video) &&
            (removed['reviews'] as List).every((r) => r['taskId'] != video) &&
            removed['tickets'].length == 8,
        'task deletion preserves earned tickets',
      );
      final tracked = await task('place', {
        ...pos,
        'radius': 30,
        'unitSeconds': 60,
        'rewardSeconds': 1,
      });
      final destination = {
        'taskId': tracked,
        'latitude': 1,
        'longitude': 1,
        'radius': 75,
      };
      await post('editTask', destination, 'mac');
      final started = await post('place', {...destination, 'action': 'start'});
      final conflict = await post(
        'editTask',
        {...destination, 'radius': 100},
        'mac',
        {409},
      );
      final note = await post('editTask', {
        'taskId': tracked,
        'description': 'Active visit',
      });
      verify(
        conflict['error'] == 'visit_active' &&
            note['tasks'].last['startedAt'] ==
                started['tasks'].last['startedAt'] &&
            note['tasks'].last['radius'] == 75,
        'location changes cannot invalidate an active session',
      );
      await post('place', {...destination, 'action': 'stop'});
      Future<Json> agent(
        String action, [
        Json fields = const {},
        Set<int> statuses = const {200},
      ]) => post(action, {'agentKey': agentKey, ...fields}, 'api', statuses);
      await agent('plannerToday', {'agentKey': apiId}, {401});
      await agent('reviewPage', {}, {401});
      await agent('deleteTask', {'taskId': id, 'confirm': true}, {401});
      final createPlan = {
        'title': 'Temporary calendar entry',
        'description': 'Verify this calendar entry',
        'question': 'Does the entry exist?',
        'rewardSeconds': 300,
        'schedule': {'mode': 'daily'},
        'carry': 'day',
        'dueDays': 3,
        'requestId': const Uuid().v4(),
      };
      final entry = (await agent('plannerCreate', createPlan))['item'];
      final repeatedPlan = (await agent('plannerCreate', createPlan))['item'];
      final current = await agent('plannerToday');
      final past = await agent('plannerPast');
      final future = await agent('plannerFuture');
      final window = await post('plannerWindow', {
        'day': current['today'],
      }, 'mac');
      verify(
        entry['id'] == repeatedPlan['id'] &&
            current['timezone'] == 'Etc/UTC' &&
            current['items'].single['description'] ==
                createPlan['description'] &&
            !current.containsKey('agentKey') &&
            past['items'].isEmpty &&
            future['items'].length == 6 &&
            window['items'].length == 7,
        'cross-device planner creation and adjacent date ranges',
      );
      final futureId = future['items'].first['id'];
      await agent(
        'plannerSet',
        {
          'id': futureId,
          'status': 'completed',
          'requestId': const Uuid().v4(),
        },
        {409},
      );
      await agent('plannerSet', {
        'id': entry['id'],
        'verified': true,
        'status': 'completed',
        'requestId': const Uuid().v4(),
      });
      final finished = await agent('plannerGet', {'id': entry['id']});
      verify(
        finished['item']['status'] == 'completed' &&
            finished['item']['awardedSeconds'] == 300,
        'planner completion',
      );
      await agent('plannerStop', {
        'id': entry['id'],
        'requestId': const Uuid().v4(),
      });
      verify(
        (await agent('plannerFuture'))['items'].isEmpty,
        'planner series stop',
      );
      final habit = await agent('habitCreate', {
        'title': 'Temporary habit',
        'period': 'week',
        'quota': 1,
        'dailyLimit': 2,
        'requestId': const Uuid().v4(),
      });
      final habitId = habit['habit']['id'];
      final habits = await agent('habitsToday');
      verify(
        habit['habit']['rewardSeconds'] == 180 &&
            habit['habit']['kind'] == 'api' &&
            (habits['habits'] as List).any((h) => h['id'] == habitId) &&
            (habits['habits'] as List).every(
              (h) => !h.containsKey('latitude') && !h.containsKey('question'),
            ),
        'restricted habit summaries',
      );
      final command = {'taskId': habitId, 'requestId': const Uuid().v4()};
      final grant = await agent('habitLog', command);
      verify(
        grant['done'] == 1 && grant['awardedSeconds'] == 180,
        'agent habit grant',
      );
      await agent(
        'habitLog',
        {...command, 'requestId': const Uuid().v4()},
        {409},
      );
      final allHabits = await agent('habitsList');
      final hidden = (allHabits['habits'] as List).singleWhere(
        (h) => h['id'] == habitId,
      );
      verify(
        hidden['availableToday'] == false && hidden['weeklyDone'] == 1,
        'hidden habit editing',
      );
      final updated = await agent('habitUpdate', {
        'taskId': habitId,
        'requestId': const Uuid().v4(),
        'dailyQuota': 2,
        'weeklyQuota': 3,
        'monthlyQuota': 4,
        'dailyLimit': 1,
        'rewardSeconds': 300,
      });
      final changed = updated['habit'];
      verify(
        changed['canRecord'] == true &&
            changed['rewardSeconds'] == 180 &&
            changed['pending']['rewardSeconds'] == 300 &&
            changed['monthlyQuota'] == 4,
        'simultaneous limits and delayed increase',
      );
      await agent(
        'habitUpdate',
        {
          'taskId': habitId,
          'requestId': const Uuid().v4(),
          'title': 'No rename',
        },
        {400},
      );
      final extra = {'taskId': habitId, 'requestId': const Uuid().v4()};
      final unpaid = await agent('habitLog', extra);
      verify(
        unpaid['done'] == 1 &&
            unpaid['dailyDone'] == 2 &&
            unpaid['canRecord'] == false &&
            unpaid['awardedSeconds'] == 0 &&
            (await agent('habitLog', extra))['dailyDone'] == 2,
        'unpaid habit progress and idempotency',
      );
      // Exercise both reviewer paths with synthetic evidence on this disposable
      // account. Never print the proof, response body, key or inspection ID.
      await agent('reviewsList', {'agentKey': apiId}, {401});
      final queuedPhoto = await post('photo', {
        'taskId': photo,
        'image': jpeg,
        'requestId': const Uuid().v4(),
      });
      final photoReviewId = queuedPhoto['reviews'].last['id'];
      final queuedTask = (await post('plannerCreate', {
        'title': 'Synthetic review test',
        'description': 'Validate a synthetic two-minute proof.',
        'question':
            'Is this the synthetic 32 by 32 JPEG and two-minute test record?',
        'rewardSeconds': 20,
        'unitSeconds': 60,
        'requestId': const Uuid().v4(),
      }))['item'];
      const proofText = 'Synthetic test record, 10:00–10:02 UTC.';
      final queued = (await post('plannerSet', {
        'id': queuedTask['id'],
        'status': 'completed',
        'minutes': 2,
        'evidence': proofText,
        'image': jpeg,
        'requestId': const Uuid().v4(),
      }))['item'];
      final queue = await agent('reviewsList');
      verify(
        queue['total'] == 2 &&
            queue['reviews'].first['reviewId'] == photoReviewId &&
            queue['reviews'].last['reviewId'] == queued['reviewId'] &&
            !jsonEncode(queue).contains(proofText) &&
            !jsonEncode(queue).contains(jpeg),
        'private proof queue',
      );
      final photoRef = {'reviewId': photoReviewId};
      final imageProof = await agent('reviewInspect', photoRef);
      verify(
        imageProof['image'] == jpeg &&
            imageProof['question'] == 'New review criteria',
        'agent photo inspection',
      );
      await agent('reviewDecide', {
        ...photoRef,
        'inspectionId': imageProof['inspectionId'],
        'status': 'rejected',
        'message': 'Synthetic placeholder, no activity shown.',
        'requestId': const Uuid().v4(),
      });
      final taskRef = {'reviewId': queued['reviewId']};
      final decision = {
        ...taskRef,
        'status': 'approved',
        'message': 'Synthetic test record and image verified.',
        'requestId': const Uuid().v4(),
      };
      await agent('reviewDecide', decision, {409});
      final proof = await agent('reviewInspect', taskRef);
      verify(
        proof['image'] == jpeg &&
            proof['evidence'] == proofText &&
            proof['seconds'] == 120 &&
            proof['taskId'] == queuedTask['id'],
        'timed proof inspection',
      );
      final approval = {...decision, 'inspectionId': proof['inspectionId']};
      final settled = await agent('reviewDecide', approval);
      final replay = await agent('reviewDecide', approval);
      final resolved = (await post('plannerGet', {
        'id': queuedTask['id'],
      }))['item'];
      verify(
        settled['awardedSeconds'] == 40 &&
            replay['awardedSeconds'] == 40 &&
            resolved['status'] == 'completed' &&
            (await agent('reviewsList'))['total'] == 0 &&
            (await post('claim', {'planner': true}, 'mac')).isEmpty,
        'agent settlement and retry',
      );
      await agent('reviewInspect', taskRef, {409});
      await post('reviewPhoto', {...taskRef, 'thumbnail': false}, 'ios', {404});
      final oldKey = agentKey;
      final rotated = await post('rotateAgentKey', {
        'confirm': true,
        'requestId': const Uuid().v4(),
      });
      agentKey = rotated['agentKey'] as String;
      await agent('habitLog', {...command, 'agentKey': oldKey}, {401});
      await agent('reviewsList', {'agentKey': oldKey}, {401});
      final retried = await agent('habitLog', command);
      verify(
        retried['done'] == 1 && agentKey != oldKey,
        'agent rotation and retry',
      );
      final rewards = await post('game');
      final free = (rewards['chests'] as List).firstWhere(
        (chest) => chest['source'] == 'free',
      );
      verify(!free.containsKey('item'), 'hidden reward before preparation');
      final opening = {'id': free['id'], 'requestId': const Uuid().v4()};
      final draw = await post('prepareChest', opening);
      final opened = await post('openChest', opening);
      verify(
        draw.length == 1 &&
            draw['item'] is String &&
            opened['item'] == draw['item'] &&
            (await post('prepareChest', opening))['item'] == draw['item'],
        'early reward response, confirmation and replay',
      );
      await post('prepareChest', opening, 'mac', {409});
      await post('delete', {}, 'ios', {400});
    } finally {
      await post('delete', {'confirm': true});
      await post('state', {}, 'ios', {401});
      if (mac != null) await post('state', {}, 'mac', {401});
      // Automation uses independent UUIDs, so session revocation alone is insufficient.
      if (apiId != null) await post('list', {'apiId': apiId}, 'api', {404});
      if (agentKey != null) {
        await post('plannerToday', {'agentKey': agentKey}, 'api', {401});
      }
      if (completionId != null) {
        await post('complete', {'taskId': completionId}, 'api', {404});
      }
      if (durationId != null) {
        await post(
          'duration',
          {'taskId': durationId, 'seconds': 60},
          'api',
          {404},
        );
      }
      stdout.writeln(
        'Removed the temporary account and verified credential revocation.',
      );
    }
    stdout.writeln('Passed all checks using $calls HTTP requests.');
  } finally {
    client.close(force: true);
  }
}
