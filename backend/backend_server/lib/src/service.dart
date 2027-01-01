import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:timezone/timezone.dart' as tz;

import 'auth.dart';
import 'generated/protocol.dart';
import 'habit_icons.dart';
import 'validation.dart';

part 'agent_reviews.dart';
part 'amethyst.dart';
part 'habits.dart';
part 'habit_history.dart';
part 'ledger.dart';
part 'modifier_history.dart';
part 'forge.dart';
part 'rewards.dart';
part 'planner.dart';
part 'recurrence.dart';
part 'review_page.dart';
part 'review_photo.dart';
part 'reviews.dart';
part 'snapshot.dart';

const _agentHabits = {
  'habitsToday',
  'habitsList',
  'habitCreate',
  'habitUpdate',
  'habitLog',
};
const _plannerWrites = {'plannerCreate', 'plannerSet', 'plannerStop'};
const _planner = {
  ..._plannerWrites,
  'plannerToday',
  'plannerPast',
  'plannerFuture',
  'plannerWindow',
  'plannerGet',
};
final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Everything under a single account uses the same PostgreSQL row lock.
/// This serializes redemptions and awards across replicas without requiring
/// in-memory queues, clocks or caches to be shared.
Future<Json> dispatch(
  Session session,
  String action,
  Json body,
  AuthenticationInfo? identity, {
  DateTime Function()? clock,
}) async {
  DateTime now() => (clock?.call() ?? DateTime.now()).toUtc();
  const public = {'list', 'complete', 'duration'};
  final agent =
      _agentReviews.contains(action) ||
      _agentHabits.contains(action) ||
      (_planner.contains(action) && body.containsKey('agentKey'));
  if (agent) {
    check(
      identity == null &&
          !body.containsKey('platform') &&
          !body.containsKey('apiId'),
      'invalid_agentKey',
      401,
    );
    check(
      body['agentKey'] is String &&
          _uuid.hasMatch(body['agentKey'].toString().toLowerCase()),
      'invalid_agentKey',
      401,
    );
  } else {
    check(!body.containsKey('agentKey'), 'unauthorized', 401);
    if (_planner.contains(action) ||
        action == 'rotateAgentKey' ||
        action == 'reviewPage' ||
        action == 'reviewPhoto' ||
        action == 'habitCheck') {
      check(identity != null, 'unauthorized', 401);
    }
  }
  final platform = agent
      ? 'agent'
      : public.contains(action)
      ? 'api'
      : body.oneOf('platform', {'mac', 'ios'});
  if (action == 'register' || action == 'login') {
    check(identity == null, 'already_signed_in', 409);
    return signIn(session, action, body, platform, now());
  }
  final response = await session.db.transaction<Json>((tx) async {
    Device? device;
    final Account? account;
    if (agent) {
      account = await Account.db.findFirstRow(
        session,
        where: (a) => a.agentKey.equals(body.key('agentKey')),
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
      if (account == null) throw const Failure('invalid_agentKey', 401);
    } else if (action == 'list') {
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

    if (platform != 'api' && !agent) {
      check(identity?.authUserId == account.authUserId, 'unauthorized', 401);
    }
    if (action == 'reviewPhoto') {
      // A preview is a pure read. Skip the desktop heartbeat, ledger
      // maintenance, lease expiration and mutation receipts.
      return {'image': await _readReviewPhoto(session, tx, account.id!, body)};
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
      check(
        !body.containsKey('taskId') &&
            !body.containsKey('id') &&
            !body.containsKey('seriesId'),
        'invalid_taskId',
      );
      check(body['confirm'] == true, 'confirmation_required');
      await removeAccount(session, account, tx);
      return <String, dynamic>{};
    }
    if (platform == 'mac' && action != 'prepareChest') {
      account.desktopAt = time;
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
  if (action == 'reviewPhoto') {
    // Release the account lock before doing any image work.
    return _photoResponse(
      response['image'] as Uint8List,
      body['thumbnail'] as bool,
    );
  }
  if (action == 'reviewInspect' && response['image'] is Uint8List) {
    response['image'] = base64Encode(response['image'] as Uint8List);
  }
  return response;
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
  Json get dateInfo => {
    'timezone': account.timezone,
    'now': _iso(now),
    'today': today,
  };

  String dayOf(DateTime d) => d.toIso8601String().substring(0, 10);
  Task get task => byId(body.key('taskId'));

  Task byId(String id) =>
      tasks.where((t) => t.uid == id).firstOrNull ??
      (throw const Failure('unknown_task', 404));

  void requireMac() => check(platform == 'mac', 'mac_only', 403);
  void requireIPhone() => check(platform == 'ios', 'ios_only', 403);
  void requireReviewer({required bool video}) {
    final cutoff = now.subtract(const Duration(hours: 24));
    check(
      account.desktopAt?.isAfter(cutoff) == true ||
          (!video && agentReviewerAt?.isAfter(cutoff) == true),
      'desktop_required',
      409,
    );
  }

  Future<void> loadLedger() async {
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
    await settleAmethyst();
    await recoverApprovedDays();
  }

  Json? _game;
  Json get game => _game ??= account.game == null
      ? <String, dynamic>{}
      : jsonDecode(account.game!) as Json;

  Future<void> saveGame() async {
    if (_game == null) return;
    final encoded = jsonEncode(game);
    if (account.game == encoded) return;
    account.game = encoded;
    await Account.db.updateRow(db, account, transaction: tx);
  }

  Future<Json> run(String action) async {
    final response = await _run(action);
    await saveGame();
    return response;
  }

  Future<Json> _run(String action) async {
    if (_agentReviews.contains(action)) {
      validateReviewFields(action);
      if (action != 'reviewDecide') {
        // Polling the queue should not settle unrelated rewards or video jobs.
        await expireLeases(remoteOnly: true);
        game['agentReviewerAt'] = _iso(now);
        return action == 'reviewsList' ? listAgentReviews() : inspectReview();
      }
    }
    // An animation can start during a refresh or even after a lost reply.
    // Read the same device's opening receipt without settling or writing.
    final preparing = action == 'prepareChest';
    final receiptAction = preparing ? 'openChest' : action;
    if (!preparing && !_planner.contains(action)) await loadLedger();
    Receipt? receipt;
    const retryable = {
      ..._rewardWrites,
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
      'reviewDecide',
      'rotateAgentKey',
      'habitCheck',
      'habitCreate',
      'habitUpdate',
      'habitLog',
      ..._plannerWrites,
    };
    if (_rewardWrites.contains(receiptAction) ||
        _plannerWrites.contains(action) ||
        action == 'reviewDecide' ||
        action == 'habitCreate' ||
        action == 'habitUpdate' ||
        action == 'habitLog' ||
        action == 'habitCheck') {
      check(_uuid.hasMatch(body.key('requestId')), 'invalid_requestId');
    }
    if (retryable.contains(receiptAction) && body['requestId'] != null) {
      final scope = platform == 'agent'
          ? 'agent'
          : deviceId ?? body.key('taskId');
      final key = '$scope:${body.key('requestId')}';
      final existing = await Receipt.db.findFirstRow(
        db,
        where: (r) => r.owner.equals(owner) & r.requestKey.equals(key),
        transaction: tx,
      );
      // Authorization precedes receipt lookup. Rotating an agent key blocks
      // the old credential but does not double-pay a retried command.
      final payload = platform == 'agent'
          ? (Json.of(body)..remove('agentKey'))
          : body;
      final signature = hash('$receiptAction:${jsonEncode(_ordered(payload))}');
      if (existing != null) {
        check(signature == existing.signature, 'request_id_conflict', 409);
        if (preparing) return jsonDecode(existing.response!) as Json;
        if (action == 'openChest') {
          final previous = jsonDecode(existing.response!) as Json;
          return {...await rewards(), ...previous};
        }
        if (existing.response == null) return snapshot();
        return jsonDecode(existing.response!) as Json;
      }
      if (preparing) return prepareChest();
      receipt = Receipt(owner: owner, requestKey: key, signature: signature);
    }

    Json? result;
    switch (action) {
      case 'habitState':
        return snapshot(habitsOnly: true, reviewPreview: true);
      case 'analytics':
        return analytics();
      case 'preferences':
        return preferences();
      case 'wallet':
        return snapshot(walletOnly: true);
      case 'game':
        return rewards(visit: body['visit'] != false);
      case 'gameEvent':
        if (body['insights'] == true) recordBest('insights', 1);
        if (body.containsKey('blocked')) {
          recordBest('blocked', body.number('blocked', 0, 10000));
        }
        return rewards();
      case 'seenItems':
        if (body.number('version', 0, 1 << 52) == (game['version'] ?? 0)) {
          game.remove('unseen');
        }
        return rewards();
      case 'openChest':
        result = await openChest();
      case 'modifier':
        await consumeItem();
        recordModifier(receipt!);
      case 'forge':
        await forge();
      case 'pauseBonus':
        await pauseBonus();
      case 'state':
        return snapshot(reviewPreview: body['reviewPreview'] == true);
      case 'reviewPage':
        return reviewPage();
      case 'rotateAgentKey':
        check(body['confirm'] == true, 'confirmation_required');
        game.remove('agentReviewerAt');
        account.agentKey = uid();
        await Account.db.updateRow(db, account, transaction: tx);
      case 'habitsToday':
      case 'habitsList':
        return {
          ...dateInfo,
          if (action == 'habitsList')
            'bonus': bonusSummary(await amethystTicket()),
          'habits': await habitsToday(includeHidden: action == 'habitsList'),
        };
      case 'habitCreate':
        result = {...dateInfo, 'habit': await createHabit()};
      case 'habitUpdate':
        result = {...dateInfo, 'habit': await updateHabit()};
      case 'habitLog':
        result = {...dateInfo, ...await apiReward(action)};
      case 'habitCheck':
        await apiReward(action);
      case 'plannerCreate':
      case 'plannerSet':
      case 'plannerStop':
        result = await changePlan(action);
        if (action == 'plannerCreate') game.remove('plansKnown');
      case 'plannerToday':
      case 'plannerPast':
      case 'plannerFuture':
      case 'plannerWindow':
      case 'plannerGet':
        return readPlan(action);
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
        await rewards();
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
      case 'reviewDecide':
        result = await decideAgentReview();
      default:
        throw const Failure('not_found', 404);
    }
    if (action == 'create' || action == 'habitCreate') {
      recordBest('habits', tasks.length - 1);
      track('habits');
      recordBest(tasks.last.kind, 1);
    }
    if (receipt != null) {
      if (result != null) receipt.response = jsonEncode(result);
      await Receipt.db.insertRow(db, receipt, transaction: tx);
    }
    if (action == 'openChest') return {...await rewards(), ...result!};
    return result ??
        await snapshot(
          reviewPreview: action == 'result' && body['reviewPreview'] == true,
        );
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
