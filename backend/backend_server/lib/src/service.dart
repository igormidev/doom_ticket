import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:timezone/timezone.dart' as tz;

import 'auth.dart';
import 'generated/protocol.dart';
import 'validation.dart';

part 'ledger.dart';
part 'reviews.dart';
part 'snapshot.dart';

/// Everything under a single account uses the same PostgreSQL row lock.
/// This serializes redemptions and awards across replicas without requiring
/// in-memory queues, clocks or caches to be shared.
Future<Json> dispatch(
  Session session,
  String action,
  Json body,
  AuthenticationInfo? identity, {
  DateTime Function()? clock,
}) {
  DateTime now() => (clock?.call() ?? DateTime.now()).toUtc();
  const public = {'list', 'complete', 'duration'};
  final platform = public.contains(action)
      ? 'api'
      : body.oneOf('platform', {'mac', 'ios'});
  if (action == 'register' || action == 'login') {
    check(identity == null, 'already_signed_in', 409);
    return signIn(session, action, body, platform, now());
  }
  return session.db.transaction((tx) async {
    Device? device;
    final Account? account;
    if (action == 'list') {
      account = await Account.db.findFirstRow(
        session,
        where: (a) => a.apiId.equals(body.key('apiId')),
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
    } else {
      final int owner;
      if (platform == 'api') {
        final task = await Task.db.findFirstRow(
          session,
          where: (t) => t.uid.equals(body.key('taskId')) & t.kind.equals('api'),
          transaction: tx,
        );
        if (task == null) throw const Failure('unknown_task', 404);
        owner = task.owner;
      } else {
        if (identity == null) throw const Failure('unauthorized', 401);
        device = await Device.db.findFirstRow(
          session,
          where: (d) =>
              d.loginId.equals(identity.serverSideSessionId) &
              d.platform.equals(platform),
          transaction: tx,
        );
        if (device == null) throw const Failure('unauthorized', 401);
        owner = device.owner;
      }
      account = await Account.db.findById(
        session,
        owner,
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
    }
    if (account == null) throw const Failure('unknown_account', 404);
    final time = now();

    if (platform != 'api') {
      check(identity?.authUserId == account.authUserId, 'unauthorized', 401);
    }
    if (action == 'logout') {
      await AuthServices.instance.tokenManager.revokeToken(
        session,
        tokenId: identity!.authId,
        transaction: tx,
      );
      return <String, dynamic>{};
    }
    if (action == 'delete') {
      // The account endpoint must never interpret a task deletion as consent
      // to delete the whole account, even when a client got the route wrong.
      check(!body.containsKey('taskId'), 'invalid_taskId');
      check(body['confirm'] == true, 'confirmation_required');
      await removeAccount(session, account, tx);
      return <String, dynamic>{};
    }
    if (platform == 'mac') account.desktopAt = time;
    if (platform == 'mac') {
      await Account.db.updateRow(session, account, transaction: tx);
    }
    return _Request(
      session,
      tx,
      account,
      body,
      time,
      platform,
      device?.id,
    ).run(action);
  });
}

class _Request {
  final Session db;
  final Transaction tx;
  final Account account;
  final Json body;
  final DateTime now;
  final String platform;
  final int? deviceId;
  _Request(
    this.db,
    this.tx,
    this.account,
    this.body,
    this.now,
    this.platform,
    this.deviceId,
  );

  int get owner => account.id!;
  late final zone = tz.getLocation(account.timezone);
  late final local = tz.TZDateTime.from(now, zone);
  late final today = dayOf(local);
  late final yesterday = dayOf(
    tz.TZDateTime(zone, local.year, local.month, local.day - 1),
  );
  late List<Task> tasks;

  String dayOf(DateTime d) => d.toIso8601String().substring(0, 10);
  Task get task => byId(body.key('taskId'));

  Task byId(String id) =>
      tasks.where((t) => t.uid == id).firstOrNull ??
      (throw const Failure('unknown_task', 404));

  void requireMac() => check(platform == 'mac', 'mac_only', 403);
  void requireIPhone() => check(platform == 'ios', 'ios_only', 403);
  void requireReviewer() => check(
    account.desktopAt?.isAfter(now.subtract(const Duration(hours: 24))) == true,
    'desktop_required',
    409,
  );

  Future<Json> run(String action) async {
    tasks = await Task.db.find(
      db,
      where: (t) => t.owner.equals(owner),
      orderBy: (t) => t.id,
      transaction: tx,
    );
    for (final t in tasks) {
      if (t.effectiveAt != null && !t.effectiveAt!.isAfter(now)) {
        // Old pending edits changed only the numerator.
        await applyRate(t, t.nextReward!, t.nextUnitSeconds ?? t.unitSeconds);
        await Task.db.updateRow(db, t, transaction: tx);
      }
    }
    if (platform != 'api') await expireLeases();

    Receipt? receipt;
    const retryable = {
      'complete',
      'duration',
      'create',
      'editTask',
      'deleteTask',
      'apps',
      'cancel',
      'reward',
      'place',
      'use',
      'photo',
      'result',
    };
    if (retryable.contains(action) && body['requestId'] != null) {
      final key = '${deviceId ?? body.key('taskId')}:${body.key('requestId')}';
      final existing = await Receipt.db.findFirstRow(
        db,
        where: (r) => r.owner.equals(owner) & r.requestKey.equals(key),
        transaction: tx,
      );
      final signature = hash('$action:${jsonEncode(_ordered(body))}');
      if (existing != null) {
        check(signature == existing.signature, 'request_id_conflict', 409);
        if (existing.response == null) return snapshot();
        return jsonDecode(existing.response!) as Json;
      }
      receipt = Receipt(owner: owner, requestKey: key, signature: signature);
    }

    Json? result;
    switch (action) {
      case 'state':
        break;
      case 'list':
        return apiList();
      case 'complete':
      case 'duration':
        result = await apiReward(action);
      case 'create':
        await create();
      case 'editTask':
        await editTask();
      case 'deleteTask':
        await deleteTask();
      case 'reward':
      case 'cancel':
      case 'apps':
        await edit(action);
      case 'usage':
        await usage();
      case 'use':
        await use();
      case 'activity':
        await activity();
      case 'place':
        await place();
      case 'photo':
        await submit(video: false);
      case 'video':
        return submit(video: true);
      case 'claim':
        return claim();
      case 'result':
        await decide();
      default:
        throw const Failure('not_found', 404);
    }
    if (receipt != null) {
      if (result != null) receipt.response = jsonEncode(result);
      await Receipt.db.insertRow(db, receipt, transaction: tx);
    }
    return result ?? await snapshot();
  }
}

Object? _ordered(Object? value) {
  if (value is Json) {
    return {
      for (final key in value.keys.toList()..sort()) key: _ordered(value[key]),
    };
  }
  if (value is List) return value.map(_ordered).toList();
  return value;
}
