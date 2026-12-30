import 'dart:convert';
import 'dart:io';

import 'package:backend_server/server.dart';
import 'package:backend_server/src/auth.dart';
import 'package:backend_server/src/generated/protocol.dart' show Account;
import 'package:backend_server/src/service.dart' show dispatch;
import 'package:backend_server/src/validation.dart' show uid;
import 'package:test/test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'test_tools/serverpod_test_tools.dart';

// An opt-in UI suite against the same ephemeral PostgreSQL, credentials and
// authenticated listener as http_test. The runner is restricted to loopback.
void main() {
  final simulator = Platform.environment['DOOM_UI_SIMULATOR'];
  if (simulator == null) return;
  tz.initializeTimeZones();
  withServerpod('Apple UI', (sessions, _) {
    test(
      'wallet host signs in to the isolated HTTP server',
      () async {
        final pod = sessions.build().serverpod;
        initializeAuth(pod);
        final web = pod.webServer;
        web.addRoute(TicketRoute(), '/v1/:action');
        await pod.withPausedRequestHandling(() async {});
        final filter = Platform.environment['DOOM_UI_TESTS']?.split(',') ?? [];
        final environment = {'TEST_RUNNER_DOOM_TEST_PORT': '${web.port}'};
        for (final entry in {
          'testModifierInventoryAcrossDevices': 'DOOM_FIXTURE',
          'testThreeTargetsRequired': 'DOOM_TRIPLE',
        }.entries) {
          if (filter.any((t) => t.isNotEmpty) && !filter.contains(entry.key)) {
            continue;
          }
          // Seed only the disposable database. The UI still uses the normal
          // HTTP API for all reads, confirmations and transfers.
          final session = sessions.build();
          final email = 'rewards-${uid().substring(0, 12)}@example.com';
          final password = 'Test${uid().substring(0, 12)}';
          await dispatch(session, 'register', {
            'email': email,
            'password': password,
            'timezone': 'America/Sao_Paulo',
            'platform': 'mac',
          }, null);
          final owner = (await Account.db.findFirstRow(
            session,
            where: (row) => row.email.equals(email),
          ))!;
          owner.game = jsonEncode(
            entry.value == 'DOOM_TRIPLE'
                ? {
                    'inventory': {'shieldSilver': 1, 'extend3x48': 1},
                  }
                : {
                    'inventory': {
                      'boost5': 1,
                      'convert': 1,
                      'current200': 1,
                      'next2': 1,
                      'next3': 1,
                      'shieldBronze': 2,
                    },
                    'unseen': {'boost5': 1, 'convert': 1, 'next2': 1},
                    'version': 3,
                  },
          );
          await Account.db.updateRow(session, owner);
          environment['TEST_RUNNER_${entry.value}_EMAIL'] = email;
          environment['TEST_RUNNER_${entry.value}_PASSWORD'] = password;
        }
        final process = await Process.start(
          '../../Tests/Wallet/run.sh',
          [
            simulator,
            for (final name in filter)
              if (name.isNotEmpty) '-only-testing:WalletUI/WalletTests/$name',
          ],
          environment: environment,
        );
        await Future.wait([
          stdout.addStream(process.stdout),
          stderr.addStream(process.stderr),
        ]);
        expect(await process.exitCode, 0);
      },
      timeout: const Timeout(Duration(minutes: 45)),
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
