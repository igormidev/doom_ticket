import 'package:backend_server/src/auth.dart';
import 'package:backend_server/server.dart';
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import '../../tool/smoke.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  tz.initializeTimeZones();
  withServerpod('Swift JSON HTTP contract', (sessions, _) {
    test(
      'all action families and account cleanup',
      () async {
        final pod = sessions.build().serverpod;
        initializeAuth(pod);
        final web = pod.webServer;
        web.addRoute(TicketRoute(), '/v1/:action');
        // withServerpod already started its test API. Rebind it with the
        // production authentication handler and the web listener attached.
        await pod.withPausedRequestHandling(() async {});
        await smoke(Uri.parse('http://127.0.0.1:${web.port}'));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
