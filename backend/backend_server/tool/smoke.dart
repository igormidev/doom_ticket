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
      await post('photo', {'taskId': photo, 'image': jpeg});
      await post('editTask', {
        'taskId': photo,
        'title': 'Changed after submission',
        'description': 'Change must not affect a submitted job',
        'question': 'New review criteria',
      });
      await post('claim', {}, 'ios', {403});
      final lease = await post('claim', {}, 'mac');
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
      await post('delete', {}, 'ios', {400});
    } finally {
      await post('delete', {'confirm': true});
      await post('state', {}, 'ios', {401});
      if (mac != null) await post('state', {}, 'mac', {401});
      // Automation uses independent UUIDs, so session revocation alone is insufficient.
      if (apiId != null) await post('list', {'apiId': apiId}, 'api', {404});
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
