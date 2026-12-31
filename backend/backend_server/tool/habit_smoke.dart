import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;

Future<void> main(List<String> args) async {
  final origin = args.length == 1 ? Uri.tryParse(args.single) : null;
  if (origin == null ||
      origin.host.isEmpty ||
      origin.userInfo.isNotEmpty ||
      origin.hasQuery ||
      origin.hasFragment ||
      !(origin.scheme == 'https' ||
          origin.scheme == 'http' &&
              {'localhost', '127.0.0.1', '::1'}.contains(origin.host))) {
    stderr.writeln(
      'Usage: dart run tool/habit_smoke.dart https://doomticket.serverpod.space',
    );
    exitCode = 64;
    return;
  }
  await checkHabits(origin);
}

/// Exercise the phone's actual requests without reading any existing account.
Future<void> checkHabits(Uri origin) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  const timeout = Duration(seconds: 60);
  const uuid = Uuid();
  String? token, mac;
  void verify(bool ok, String step) {
    if (!ok) throw StateError('Habit smoke check failed at $step.');
  }

  Future<Json> post(
    String action, [
    Json fields = const {},
    int expectedStatus = 200,
    String platform = 'ios',
  ]) async {
    final request = await client.postUrl(origin.resolve('/v1/$action'));
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    final device = platform == 'ios' ? token : mac;
    if (device != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $device');
    }
    request.add(utf8.encode(jsonEncode({'platform': platform, ...fields})));
    final response = await request.close().timeout(timeout);
    final body = await utf8.decodeStream(response).timeout(timeout);
    verify(
      response.statusCode == expectedStatus,
      '$action HTTP ${response.statusCode}',
    );
    try {
      return jsonDecode(body) as Json;
    } on FormatException {
      // Never include the response body in errors, even for a malformed token response.
      throw StateError('Invalid response to $action.');
    }
  }

  try {
    final credentials = {
      'email': 'habit-${uuid.v4()}@example.com',
      'password': uuid.v4(),
      'timezone': 'Etc/UTC',
    };
    final registration = await post('register', credentials);
    token = registration['token'] as String;
    try {
      final initial = await post('create', {
        'kind': 'api',
        'title': 'Temporary habit smoke test',
        'rewardSeconds': 180,
        'dailyLimit': 1,
        'requestId': uuid.v4(),
      });
      final id = initial['tasks'].single['id'] as String;
      final edit = {
        'taskId': id,
        'dailyTarget': 1,
        'dailyLimit': 3,
        'weeklyQuota': 5,
        'requestId': uuid.v4(),
      };
      await post('editTask', edit);
      final updated = (await post('editTask', edit))['tasks'].single;
      verify(
        updated['dailyLimit'] == 3 &&
            updated['dailyTarget'] == 1 &&
            updated['weeklyQuota'] == 5 &&
            updated['remaining'] == 3,
        'edit replay',
      );
      final day = updated['historyDay'];
      Future<Map<String, String>> rewards(int count) async {
        final game = await post('game');
        final grants = (game['chests'] as List)
            .cast<Json>()
            .where((c) => c['habitId'] == id)
            .toList();
        verify(game['day'] == day, 'same local day');
        final expected = {
          if (count >= 1) 'goal': 1,
          if (count == 3) 'limit': 3,
        };
        verify(grants.length == expected.length, 'chest count at $count');
        final result = <String, String>{};
        for (final grant in grants) {
          final source = grant['source'] as String;
          verify(
            grant['day'] == day &&
                expected.containsKey(source) &&
                expected.remove(source) == grant['target'],
            'chest threshold at $count',
          );
          result[source] = grant['id'] as String;
        }
        return result;
      }

      var previous = await rewards(0);
      for (var count = 1; count <= 3; count++) {
        final record = {'taskId': id, 'requestId': uuid.v4()};
        await post('habitCheck', record);
        final issued = await rewards(count);
        final repeat = await post('habitCheck', record);
        final habit = repeat['tasks'].single;
        verify(
          habit['dailyDone'] == count &&
              habit['weeklyDone'] == count &&
              habit['dailyTargetReached'] == true &&
              habit['canRecord'] == (count < 3) &&
              habit['remaining'] == 3 - count &&
              repeat['tickets'].length == count,
          'record replay at $count',
        );
        final synced = await rewards(count);
        verify(
          previous.entries.every((e) => issued[e.key] == e.value) &&
              issued.entries.every((e) => synced[e.key] == e.value),
          'stable grants at $count',
        );
        previous = synced;
      }

      final blocked = await post('habitCheck', {
        'taskId': id,
        'requestId': uuid.v4(),
      }, 409);
      verify(blocked['error'] == 'daily_limit', 'fourth check blocked');
      final saved = (await post('habitState'))['tasks'].single;
      verify(
        saved['dailyLimit'] == 3 &&
            saved['dailyTarget'] == 1 &&
            saved['weeklyQuota'] == 5 &&
            saved['dailyDone'] == 3,
        'persisted settings and progress',
      );
      stdout.writeln(
        'PASS daily goal 1, daily limit 3, weekly quota 5, two distinct chests and retry safety.',
      );
      // Run the review lifecycle with synthetic data on two device sessions.
      // The midnight boundary itself is tested with the injectable clock.
      mac = (await post('login', credentials, 200, 'mac'))['token'] as String;
      await post('state', {}, 200, 'mac');
      final created = await post('create', {
        'kind': 'photo',
        'title': 'Temporary review',
        'question': 'Synthetic test',
        'rewardSeconds': 180,
        'dailyTarget': 1,
        'dailyLimit': 2,
        'requestId': uuid.v4(),
      });
      final photo = (created['tasks'] as List).cast<Json>().singleWhere(
        (t) => t['kind'] == 'photo',
      )['id'];
      final proof = {
        'taskId': photo,
        'image': base64Encode(img.encodeJpg(img.Image(width: 32, height: 32))),
        'requestId': uuid.v4(),
      };
      await post('photo', proof);
      await post('photo', proof);
      Future<List<Json>> photoGrants() async =>
          ((await post('game'))['chests'] as List)
              .cast<Json>()
              .where((c) => c['habitId'] == photo)
              .toList();
      verify((await photoGrants()).isEmpty, 'pending proof has no award');
      final claim = await post('claim', {}, 200, 'mac');
      verify(claim['image'] == proof['image'], 'proof delivered to reviewer');
      final approval = {
        'reviewId': claim['reviewId'],
        'lease': claim['lease'],
        'status': 'approved',
        'requestId': uuid.v4(),
      };
      await post('result', approval, 200, 'mac');
      await post('result', approval, 200, 'mac');
      final confirmed = await post('habitState');
      final row = (confirmed['tasks'] as List).cast<Json>().singleWhere(
        (t) => t['id'] == photo,
      );
      final grants = await photoGrants();
      verify(
        row['dailyDone'] == 1 &&
            row['dailyTargetReached'] == true &&
            grants.length == 1 &&
            grants.single['source'] == 'goal' &&
            grants.single['day'] == day &&
            (await post('state'))['tickets'].length == 4 &&
            (await post('claim', {}, 200, 'mac')).isEmpty,
        'approval applied exactly once',
      );
      stdout.writeln(
        'PASS repeated photo and approval across iOS and Mac, one ticket and one goal chest.',
      );
    } finally {
      await post('delete', {'confirm': true});
      await post('state', {}, 401);
      if (mac != null) await post('state', {}, 401, 'mac');
      stdout.writeln('PASS temporary account removed and session revoked.');
    }
  } finally {
    client.close(force: true);
  }
}
