import 'dart:io';
import 'dart:math';
import 'dart:convert';

// Bootstrap per-developer secrets without modifying any existing file.
void main() {
  final target = File('config/passwords.yaml');
  if (!File('config/development.yaml').existsSync()) {
    throw StateError('Run inside backend/backend_server.');
  }
  if (target.existsSync()) return;
  final random = Random.secure();
  String password() =>
      base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
  final contents = [
    for (final mode in ['development', 'test'])
      '$mode:\n  database: ${password()}\n  serviceSecret: ${password()}\n  emailSecretHashPepper: ${password()}\n  serverSideSessionKeyHashPepper: ${password()}\n',
  ].join();
  target.createSync(exclusive: true);
  target.writeAsStringSync(contents);
  if (!Platform.isWindows) Process.runSync('chmod', ['600', target.path]);
}
