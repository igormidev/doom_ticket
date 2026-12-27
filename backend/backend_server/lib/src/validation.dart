import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;

class Failure implements Exception {
  final String code;
  final int status;

  const Failure(this.code, [this.status = 400]);

  @override
  String toString() => 'Failure($status, $code)';
}

void check(bool valid, String error, [int status = 400]) {
  if (!valid) throw Failure(error, status);
}

String uid() => const Uuid().v4();

String hash(String input) => sha256.convert(utf8.encode(input)).toString();

String secret() {
  final random = Random.secure();
  return base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
}

extension Fields on Json {
  String text(String name, int max, {bool required = false}) {
    final value = this[name] ?? '';
    if (value is! String || value.length > max || value.contains('\u0000')) {
      throw Failure('invalid_$name');
    }
    if (required && value.trim().isEmpty) throw Failure('invalid_$name');
    return value.trim();
  }

  String key(String name) => text(name, 64, required: true).toLowerCase();

  int number(String name, int min, int max, {int? fallback}) {
    final value = this[name] ?? fallback;
    if (value is! int || value < min || value > max) {
      throw Failure('invalid_$name');
    }
    return value;
  }

  double decimal(String name, double min, double max) {
    final value = this[name];
    if (value is! num || !value.isFinite || value < min || value > max) {
      throw Failure('invalid_$name');
    }
    return value.toDouble();
  }

  String oneOf(String name, Set<String> valid) {
    final value = text(name, 24);
    check(valid.contains(value), 'invalid_$name');
    return value;
  }
}

List<String> appIds(Object? value) {
  if (value is! List || value.length > 100) throw const Failure('invalid_apps');
  final ids = <String>{};
  for (final app in value) {
    if (app is! String ||
        app.trim().isEmpty ||
        app.length > 256 ||
        app.contains('\u0000')) {
      throw const Failure('invalid_apps');
    }
    ids.add(app.trim());
  }
  return ids.toList();
}
