import 'dart:convert';

import 'package:timezone/data/latest_all.dart' as tz;

import 'src/auth.dart';
import 'src/generated/serverpod.dart';
import 'src/service.dart';
import 'src/validation.dart';

Future<void> run(List<String> args) async {
  tz.initializeTimeZones();
  final pod = Serverpod(args);
  initializeAuth(pod);
  pod.webServer.addRoute(TicketRoute(), '/v1/:action');
  await pod.start();
}

class TicketRoute extends Route {
  TicketRoute() : super(methods: {Method.post});

  Response _reply(int status, Json json) => Response(
    status,
    headers: Headers.fromMap({
      'cache-control': ['no-store'],
    }),
    body: Body.fromString(jsonEncode(json), mimeType: MimeType.json),
  );

  @override
  Future<Result> handleCall(Session session, Request request) async {
    try {
      final action = request.url.pathSegments.last;
      final maxBytes = action == 'photo' || action == 'plannerSet'
          ? 1572864
          : 65536;
      final contents = await request.readAsString(
        encoding: utf8,
        maxLength: maxBytes,
      );
      final data = jsonDecode(contents);
      if (data is! Json) throw const Failure('invalid_body');
      return _reply(
        200,
        await dispatch(session, action, data, session.authenticated),
      );
    } on Failure catch (e) {
      return _reply(e.status, {'error': e.code});
    } on MaxBodySizeExceeded {
      return _reply(413, {'error': 'too_large'});
    } on FormatException {
      return _reply(400, {'error': 'invalid_body'});
    } catch (error, stack) {
      // Never log user content, bearer credentials, or SQL parameters.
      session.log(
        'Doom Ticket request failed (${error.runtimeType})',
        level: LogLevel.error,
        stackTrace: stack,
      );
      return _reply(500, {'error': 'server_error'});
    }
  }
}
