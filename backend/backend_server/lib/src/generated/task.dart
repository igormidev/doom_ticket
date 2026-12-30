/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:backend_server/src/generated/protocol.dart' as _ij04tvhs;
import 'package:serverpod/serverpod.dart' as _is;

abstract class Task implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Task._({
    this.id,
    required this.owner,
    required this.uid,
    required this.title,
    this.icon,
    int? streakPercent,
    required this.description,
    required this.kind,
    required this.rewardSeconds,
    required this.unitSeconds,
    required this.goalSeconds,
    required this.dailyLimit,
    this.dailyTarget,
    int? weekdayMask,
    this.quotaPeriod,
    int? quotaCount,
    int? dailyQuota,
    int? weeklyQuota,
    int? monthlyQuota,
    bool? legacyDayQuota,
    this.scheduleFrom,
    required this.question,
    this.latitude,
    this.longitude,
    this.radius,
    required this.macApps,
    required this.iosApps,
    this.nextReward,
    this.nextUnitSeconds,
    this.effectiveAt,
    this.startedAt,
    this.lastFix,
    int? verifiedMs,
    int? pricedSeconds,
    int? pricedReward,
    required this.createdAt,
    int? shields,
  }) : streakPercent = streakPercent ?? 0,
       weekdayMask = weekdayMask ?? 127,
       quotaCount = quotaCount ?? 0,
       dailyQuota = dailyQuota ?? 0,
       weeklyQuota = weeklyQuota ?? 0,
       monthlyQuota = monthlyQuota ?? 0,
       legacyDayQuota = legacyDayQuota ?? false,
       verifiedMs = verifiedMs ?? 0,
       pricedSeconds = pricedSeconds ?? 0,
       pricedReward = pricedReward ?? 0,
       shields = shields ?? 0;

  factory Task({
    int? id,
    required int owner,
    required String uid,
    required String title,
    String? icon,
    int? streakPercent,
    required String description,
    required String kind,
    required int rewardSeconds,
    required int unitSeconds,
    required int goalSeconds,
    required int dailyLimit,
    int? dailyTarget,
    int? weekdayMask,
    String? quotaPeriod,
    int? quotaCount,
    int? dailyQuota,
    int? weeklyQuota,
    int? monthlyQuota,
    bool? legacyDayQuota,
    DateTime? scheduleFrom,
    required String question,
    double? latitude,
    double? longitude,
    double? radius,
    required List<String> macApps,
    required List<String> iosApps,
    int? nextReward,
    int? nextUnitSeconds,
    DateTime? effectiveAt,
    DateTime? startedAt,
    DateTime? lastFix,
    int? verifiedMs,
    int? pricedSeconds,
    int? pricedReward,
    required DateTime createdAt,
    int? shields,
  }) = _TaskImpl;

  factory Task.fromJson(Map<String, dynamic> jsonSerialization) {
    return Task(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      uid: jsonSerialization['uid'] as String,
      title: jsonSerialization['title'] as String,
      icon: jsonSerialization['icon'] as String?,
      streakPercent: jsonSerialization['streakPercent'] as int?,
      description: jsonSerialization['description'] as String,
      kind: jsonSerialization['kind'] as String,
      rewardSeconds: jsonSerialization['rewardSeconds'] as int,
      unitSeconds: jsonSerialization['unitSeconds'] as int,
      goalSeconds: jsonSerialization['goalSeconds'] as int,
      dailyLimit: jsonSerialization['dailyLimit'] as int,
      dailyTarget: jsonSerialization['dailyTarget'] as int?,
      weekdayMask: jsonSerialization['weekdayMask'] as int?,
      quotaPeriod: jsonSerialization['quotaPeriod'] as String?,
      quotaCount: jsonSerialization['quotaCount'] as int?,
      dailyQuota: jsonSerialization['dailyQuota'] as int?,
      weeklyQuota: jsonSerialization['weeklyQuota'] as int?,
      monthlyQuota: jsonSerialization['monthlyQuota'] as int?,
      legacyDayQuota: jsonSerialization['legacyDayQuota'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['legacyDayQuota']),
      scheduleFrom: jsonSerialization['scheduleFrom'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['scheduleFrom'],
            ),
      question: jsonSerialization['question'] as String,
      latitude: (jsonSerialization['latitude'] as num?)?.toDouble(),
      longitude: (jsonSerialization['longitude'] as num?)?.toDouble(),
      radius: (jsonSerialization['radius'] as num?)?.toDouble(),
      macApps: _ij04tvhs.Protocol().deserialize<List<String>>(
        jsonSerialization['macApps'],
      ),
      iosApps: _ij04tvhs.Protocol().deserialize<List<String>>(
        jsonSerialization['iosApps'],
      ),
      nextReward: jsonSerialization['nextReward'] as int?,
      nextUnitSeconds: jsonSerialization['nextUnitSeconds'] as int?,
      effectiveAt: jsonSerialization['effectiveAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['effectiveAt'],
            ),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      lastFix: jsonSerialization['lastFix'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastFix']),
      verifiedMs: jsonSerialization['verifiedMs'] as int?,
      pricedSeconds: jsonSerialization['pricedSeconds'] as int?,
      pricedReward: jsonSerialization['pricedReward'] as int?,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      shields: jsonSerialization['shields'] as int?,
    );
  }

  static final t = TaskTable();

  static const db = TaskRepository._();

  @override
  int? id;

  int owner;

  String uid;

  String title;

  String? icon;

  int streakPercent;

  String description;

  String kind;

  int rewardSeconds;

  int unitSeconds;

  int goalSeconds;

  int dailyLimit;

  int? dailyTarget;

  int weekdayMask;

  String? quotaPeriod;

  int quotaCount;

  int dailyQuota;

  int weeklyQuota;

  int monthlyQuota;

  bool legacyDayQuota;

  DateTime? scheduleFrom;

  String question;

  double? latitude;

  double? longitude;

  double? radius;

  List<String> macApps;

  List<String> iosApps;

  int? nextReward;

  int? nextUnitSeconds;

  DateTime? effectiveAt;

  DateTime? startedAt;

  DateTime? lastFix;

  int verifiedMs;

  int pricedSeconds;

  int pricedReward;

  DateTime createdAt;

  int shields;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Task]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Task copyWith({
    int? id,
    int? owner,
    String? uid,
    String? title,
    String? icon,
    int? streakPercent,
    String? description,
    String? kind,
    int? rewardSeconds,
    int? unitSeconds,
    int? goalSeconds,
    int? dailyLimit,
    int? dailyTarget,
    int? weekdayMask,
    String? quotaPeriod,
    int? quotaCount,
    int? dailyQuota,
    int? weeklyQuota,
    int? monthlyQuota,
    bool? legacyDayQuota,
    DateTime? scheduleFrom,
    String? question,
    double? latitude,
    double? longitude,
    double? radius,
    List<String>? macApps,
    List<String>? iosApps,
    int? nextReward,
    int? nextUnitSeconds,
    DateTime? effectiveAt,
    DateTime? startedAt,
    DateTime? lastFix,
    int? verifiedMs,
    int? pricedSeconds,
    int? pricedReward,
    DateTime? createdAt,
    int? shields,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Task',
      if (id != null) 'id': id,
      'owner': owner,
      'uid': uid,
      'title': title,
      if (icon != null) 'icon': icon,
      'streakPercent': streakPercent,
      'description': description,
      'kind': kind,
      'rewardSeconds': rewardSeconds,
      'unitSeconds': unitSeconds,
      'goalSeconds': goalSeconds,
      'dailyLimit': dailyLimit,
      if (dailyTarget != null) 'dailyTarget': dailyTarget,
      'weekdayMask': weekdayMask,
      if (quotaPeriod != null) 'quotaPeriod': quotaPeriod,
      'quotaCount': quotaCount,
      'dailyQuota': dailyQuota,
      'weeklyQuota': weeklyQuota,
      'monthlyQuota': monthlyQuota,
      'legacyDayQuota': legacyDayQuota,
      if (scheduleFrom != null) 'scheduleFrom': scheduleFrom?.toJson(),
      'question': question,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (radius != null) 'radius': radius,
      'macApps': macApps.toJson(),
      'iosApps': iosApps.toJson(),
      if (nextReward != null) 'nextReward': nextReward,
      if (nextUnitSeconds != null) 'nextUnitSeconds': nextUnitSeconds,
      if (effectiveAt != null) 'effectiveAt': effectiveAt?.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (lastFix != null) 'lastFix': lastFix?.toJson(),
      'verifiedMs': verifiedMs,
      'pricedSeconds': pricedSeconds,
      'pricedReward': pricedReward,
      'createdAt': createdAt.toJson(),
      'shields': shields,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static TaskInclude include() {
    return TaskInclude._();
  }

  static TaskIncludeList includeList({
    _is.WhereExpressionBuilder<TaskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    TaskInclude? include,
  }) {
    return TaskIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TaskImpl extends Task {
  _TaskImpl({
    int? id,
    required int owner,
    required String uid,
    required String title,
    String? icon,
    int? streakPercent,
    required String description,
    required String kind,
    required int rewardSeconds,
    required int unitSeconds,
    required int goalSeconds,
    required int dailyLimit,
    int? dailyTarget,
    int? weekdayMask,
    String? quotaPeriod,
    int? quotaCount,
    int? dailyQuota,
    int? weeklyQuota,
    int? monthlyQuota,
    bool? legacyDayQuota,
    DateTime? scheduleFrom,
    required String question,
    double? latitude,
    double? longitude,
    double? radius,
    required List<String> macApps,
    required List<String> iosApps,
    int? nextReward,
    int? nextUnitSeconds,
    DateTime? effectiveAt,
    DateTime? startedAt,
    DateTime? lastFix,
    int? verifiedMs,
    int? pricedSeconds,
    int? pricedReward,
    required DateTime createdAt,
    int? shields,
  }) : super._(
         id: id,
         owner: owner,
         uid: uid,
         title: title,
         icon: icon,
         streakPercent: streakPercent,
         description: description,
         kind: kind,
         rewardSeconds: rewardSeconds,
         unitSeconds: unitSeconds,
         goalSeconds: goalSeconds,
         dailyLimit: dailyLimit,
         dailyTarget: dailyTarget,
         weekdayMask: weekdayMask,
         quotaPeriod: quotaPeriod,
         quotaCount: quotaCount,
         dailyQuota: dailyQuota,
         weeklyQuota: weeklyQuota,
         monthlyQuota: monthlyQuota,
         legacyDayQuota: legacyDayQuota,
         scheduleFrom: scheduleFrom,
         question: question,
         latitude: latitude,
         longitude: longitude,
         radius: radius,
         macApps: macApps,
         iosApps: iosApps,
         nextReward: nextReward,
         nextUnitSeconds: nextUnitSeconds,
         effectiveAt: effectiveAt,
         startedAt: startedAt,
         lastFix: lastFix,
         verifiedMs: verifiedMs,
         pricedSeconds: pricedSeconds,
         pricedReward: pricedReward,
         createdAt: createdAt,
         shields: shields,
       );

  /// Returns a shallow copy of this [Task]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Task copyWith({
    Object? id = _Undefined,
    int? owner,
    String? uid,
    String? title,
    Object? icon = _Undefined,
    int? streakPercent,
    String? description,
    String? kind,
    int? rewardSeconds,
    int? unitSeconds,
    int? goalSeconds,
    int? dailyLimit,
    Object? dailyTarget = _Undefined,
    int? weekdayMask,
    Object? quotaPeriod = _Undefined,
    int? quotaCount,
    int? dailyQuota,
    int? weeklyQuota,
    int? monthlyQuota,
    bool? legacyDayQuota,
    Object? scheduleFrom = _Undefined,
    String? question,
    Object? latitude = _Undefined,
    Object? longitude = _Undefined,
    Object? radius = _Undefined,
    List<String>? macApps,
    List<String>? iosApps,
    Object? nextReward = _Undefined,
    Object? nextUnitSeconds = _Undefined,
    Object? effectiveAt = _Undefined,
    Object? startedAt = _Undefined,
    Object? lastFix = _Undefined,
    int? verifiedMs,
    int? pricedSeconds,
    int? pricedReward,
    DateTime? createdAt,
    int? shields,
  }) {
    return Task(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      uid: uid ?? this.uid,
      title: title ?? this.title,
      icon: icon is String? ? icon : this.icon,
      streakPercent: streakPercent ?? this.streakPercent,
      description: description ?? this.description,
      kind: kind ?? this.kind,
      rewardSeconds: rewardSeconds ?? this.rewardSeconds,
      unitSeconds: unitSeconds ?? this.unitSeconds,
      goalSeconds: goalSeconds ?? this.goalSeconds,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      dailyTarget: dailyTarget is int? ? dailyTarget : this.dailyTarget,
      weekdayMask: weekdayMask ?? this.weekdayMask,
      quotaPeriod: quotaPeriod is String? ? quotaPeriod : this.quotaPeriod,
      quotaCount: quotaCount ?? this.quotaCount,
      dailyQuota: dailyQuota ?? this.dailyQuota,
      weeklyQuota: weeklyQuota ?? this.weeklyQuota,
      monthlyQuota: monthlyQuota ?? this.monthlyQuota,
      legacyDayQuota: legacyDayQuota ?? this.legacyDayQuota,
      scheduleFrom: scheduleFrom is DateTime?
          ? scheduleFrom
          : this.scheduleFrom,
      question: question ?? this.question,
      latitude: latitude is double? ? latitude : this.latitude,
      longitude: longitude is double? ? longitude : this.longitude,
      radius: radius is double? ? radius : this.radius,
      macApps: macApps ?? this.macApps.map((e0) => e0).toList(),
      iosApps: iosApps ?? this.iosApps.map((e0) => e0).toList(),
      nextReward: nextReward is int? ? nextReward : this.nextReward,
      nextUnitSeconds: nextUnitSeconds is int?
          ? nextUnitSeconds
          : this.nextUnitSeconds,
      effectiveAt: effectiveAt is DateTime? ? effectiveAt : this.effectiveAt,
      startedAt: startedAt is DateTime? ? startedAt : this.startedAt,
      lastFix: lastFix is DateTime? ? lastFix : this.lastFix,
      verifiedMs: verifiedMs ?? this.verifiedMs,
      pricedSeconds: pricedSeconds ?? this.pricedSeconds,
      pricedReward: pricedReward ?? this.pricedReward,
      createdAt: createdAt ?? this.createdAt,
      shields: shields ?? this.shields,
    );
  }
}

class TaskUpdateTable extends _is.UpdateTable<TaskTable> {
  TaskUpdateTable(super.table);

  _is.ColumnValue<int, int> owner(int value) => _is.ColumnValue(
    table.owner,
    value,
  );

  _is.ColumnValue<String, String> uid(String value) => _is.ColumnValue(
    table.uid,
    value,
  );

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> icon(String? value) => _is.ColumnValue(
    table.icon,
    value,
  );

  _is.ColumnValue<int, int> streakPercent(int value) => _is.ColumnValue(
    table.streakPercent,
    value,
  );

  _is.ColumnValue<String, String> description(String value) => _is.ColumnValue(
    table.description,
    value,
  );

  _is.ColumnValue<String, String> kind(String value) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<int, int> rewardSeconds(int value) => _is.ColumnValue(
    table.rewardSeconds,
    value,
  );

  _is.ColumnValue<int, int> unitSeconds(int value) => _is.ColumnValue(
    table.unitSeconds,
    value,
  );

  _is.ColumnValue<int, int> goalSeconds(int value) => _is.ColumnValue(
    table.goalSeconds,
    value,
  );

  _is.ColumnValue<int, int> dailyLimit(int value) => _is.ColumnValue(
    table.dailyLimit,
    value,
  );

  _is.ColumnValue<int, int> dailyTarget(int? value) => _is.ColumnValue(
    table.dailyTarget,
    value,
  );

  _is.ColumnValue<int, int> weekdayMask(int value) => _is.ColumnValue(
    table.weekdayMask,
    value,
  );

  _is.ColumnValue<String, String> quotaPeriod(String? value) => _is.ColumnValue(
    table.quotaPeriod,
    value,
  );

  _is.ColumnValue<int, int> quotaCount(int value) => _is.ColumnValue(
    table.quotaCount,
    value,
  );

  _is.ColumnValue<int, int> dailyQuota(int value) => _is.ColumnValue(
    table.dailyQuota,
    value,
  );

  _is.ColumnValue<int, int> weeklyQuota(int value) => _is.ColumnValue(
    table.weeklyQuota,
    value,
  );

  _is.ColumnValue<int, int> monthlyQuota(int value) => _is.ColumnValue(
    table.monthlyQuota,
    value,
  );

  _is.ColumnValue<bool, bool> legacyDayQuota(bool value) => _is.ColumnValue(
    table.legacyDayQuota,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> scheduleFrom(DateTime? value) =>
      _is.ColumnValue(
        table.scheduleFrom,
        value,
      );

  _is.ColumnValue<String, String> question(String value) => _is.ColumnValue(
    table.question,
    value,
  );

  _is.ColumnValue<double, double> latitude(double? value) => _is.ColumnValue(
    table.latitude,
    value,
  );

  _is.ColumnValue<double, double> longitude(double? value) => _is.ColumnValue(
    table.longitude,
    value,
  );

  _is.ColumnValue<double, double> radius(double? value) => _is.ColumnValue(
    table.radius,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> macApps(List<String> value) =>
      _is.ColumnValue(
        table.macApps,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> iosApps(List<String> value) =>
      _is.ColumnValue(
        table.iosApps,
        value,
      );

  _is.ColumnValue<int, int> nextReward(int? value) => _is.ColumnValue(
    table.nextReward,
    value,
  );

  _is.ColumnValue<int, int> nextUnitSeconds(int? value) => _is.ColumnValue(
    table.nextUnitSeconds,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> effectiveAt(DateTime? value) =>
      _is.ColumnValue(
        table.effectiveAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> startedAt(DateTime? value) =>
      _is.ColumnValue(
        table.startedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> lastFix(DateTime? value) =>
      _is.ColumnValue(
        table.lastFix,
        value,
      );

  _is.ColumnValue<int, int> verifiedMs(int value) => _is.ColumnValue(
    table.verifiedMs,
    value,
  );

  _is.ColumnValue<int, int> pricedSeconds(int value) => _is.ColumnValue(
    table.pricedSeconds,
    value,
  );

  _is.ColumnValue<int, int> pricedReward(int value) => _is.ColumnValue(
    table.pricedReward,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );

  _is.ColumnValue<int, int> shields(int value) => _is.ColumnValue(
    table.shields,
    value,
  );
}

class TaskTable extends _is.Table<int?> {
  TaskTable({super.tableRelation}) : super(tableName: 'dt_task') {
    updateTable = TaskUpdateTable(this);
    owner = _is.ColumnInt(
      'owner',
      this,
    );
    uid = _is.ColumnString(
      'uid',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    icon = _is.ColumnString(
      'icon',
      this,
    );
    streakPercent = _is.ColumnInt(
      'streakPercent',
      this,
      hasDefault: true,
    );
    description = _is.ColumnString(
      'description',
      this,
    );
    kind = _is.ColumnString(
      'kind',
      this,
    );
    rewardSeconds = _is.ColumnInt(
      'rewardSeconds',
      this,
    );
    unitSeconds = _is.ColumnInt(
      'unitSeconds',
      this,
    );
    goalSeconds = _is.ColumnInt(
      'goalSeconds',
      this,
    );
    dailyLimit = _is.ColumnInt(
      'dailyLimit',
      this,
    );
    dailyTarget = _is.ColumnInt(
      'dailyTarget',
      this,
    );
    weekdayMask = _is.ColumnInt(
      'weekdayMask',
      this,
      hasDefault: true,
    );
    quotaPeriod = _is.ColumnString(
      'quotaPeriod',
      this,
    );
    quotaCount = _is.ColumnInt(
      'quotaCount',
      this,
      hasDefault: true,
    );
    dailyQuota = _is.ColumnInt(
      'dailyQuota',
      this,
      hasDefault: true,
    );
    weeklyQuota = _is.ColumnInt(
      'weeklyQuota',
      this,
      hasDefault: true,
    );
    monthlyQuota = _is.ColumnInt(
      'monthlyQuota',
      this,
      hasDefault: true,
    );
    legacyDayQuota = _is.ColumnBool(
      'legacyDayQuota',
      this,
      hasDefault: true,
    );
    scheduleFrom = _is.ColumnDateTime(
      'scheduleFrom',
      this,
    );
    question = _is.ColumnString(
      'question',
      this,
    );
    latitude = _is.ColumnDouble(
      'latitude',
      this,
    );
    longitude = _is.ColumnDouble(
      'longitude',
      this,
    );
    radius = _is.ColumnDouble(
      'radius',
      this,
    );
    macApps = _is.ColumnSerializable<List<String>>(
      'macApps',
      this,
    );
    iosApps = _is.ColumnSerializable<List<String>>(
      'iosApps',
      this,
    );
    nextReward = _is.ColumnInt(
      'nextReward',
      this,
    );
    nextUnitSeconds = _is.ColumnInt(
      'nextUnitSeconds',
      this,
    );
    effectiveAt = _is.ColumnDateTime(
      'effectiveAt',
      this,
    );
    startedAt = _is.ColumnDateTime(
      'startedAt',
      this,
    );
    lastFix = _is.ColumnDateTime(
      'lastFix',
      this,
    );
    verifiedMs = _is.ColumnInt(
      'verifiedMs',
      this,
      hasDefault: true,
    );
    pricedSeconds = _is.ColumnInt(
      'pricedSeconds',
      this,
      hasDefault: true,
    );
    pricedReward = _is.ColumnInt(
      'pricedReward',
      this,
      hasDefault: true,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
    );
    shields = _is.ColumnInt(
      'shields',
      this,
      hasDefault: true,
    );
  }

  late final TaskUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnString uid;

  late final _is.ColumnString title;

  late final _is.ColumnString icon;

  late final _is.ColumnInt streakPercent;

  late final _is.ColumnString description;

  late final _is.ColumnString kind;

  late final _is.ColumnInt rewardSeconds;

  late final _is.ColumnInt unitSeconds;

  late final _is.ColumnInt goalSeconds;

  late final _is.ColumnInt dailyLimit;

  late final _is.ColumnInt dailyTarget;

  late final _is.ColumnInt weekdayMask;

  late final _is.ColumnString quotaPeriod;

  late final _is.ColumnInt quotaCount;

  late final _is.ColumnInt dailyQuota;

  late final _is.ColumnInt weeklyQuota;

  late final _is.ColumnInt monthlyQuota;

  late final _is.ColumnBool legacyDayQuota;

  late final _is.ColumnDateTime scheduleFrom;

  late final _is.ColumnString question;

  late final _is.ColumnDouble latitude;

  late final _is.ColumnDouble longitude;

  late final _is.ColumnDouble radius;

  late final _is.ColumnSerializable<List<String>> macApps;

  late final _is.ColumnSerializable<List<String>> iosApps;

  late final _is.ColumnInt nextReward;

  late final _is.ColumnInt nextUnitSeconds;

  late final _is.ColumnDateTime effectiveAt;

  late final _is.ColumnDateTime startedAt;

  late final _is.ColumnDateTime lastFix;

  late final _is.ColumnInt verifiedMs;

  late final _is.ColumnInt pricedSeconds;

  late final _is.ColumnInt pricedReward;

  late final _is.ColumnDateTime createdAt;

  late final _is.ColumnInt shields;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    uid,
    title,
    icon,
    streakPercent,
    description,
    kind,
    rewardSeconds,
    unitSeconds,
    goalSeconds,
    dailyLimit,
    dailyTarget,
    weekdayMask,
    quotaPeriod,
    quotaCount,
    dailyQuota,
    weeklyQuota,
    monthlyQuota,
    legacyDayQuota,
    scheduleFrom,
    question,
    latitude,
    longitude,
    radius,
    macApps,
    iosApps,
    nextReward,
    nextUnitSeconds,
    effectiveAt,
    startedAt,
    lastFix,
    verifiedMs,
    pricedSeconds,
    pricedReward,
    createdAt,
    shields,
  ];
}

class TaskInclude extends _is.IncludeObject {
  TaskInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Task.t;
}

class TaskIncludeList extends _is.IncludeList {
  TaskIncludeList._({
    _is.WhereExpressionBuilder<TaskTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Task.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Task.t;
}

class TaskRepository {
  const TaskRepository._();

  /// Returns a list of [Task]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<Task>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TaskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Task>(
      where: where?.call(Task.t),
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [Task] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<Task?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TaskTable>? where,
    int? offset,
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Task>(
      where: where?.call(Task.t),
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Task] by its [id] or null if no such row exists.
  Future<Task?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Task>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Task]s in the list and returns the inserted rows.
  ///
  /// The returned [Task]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> insert(
    _is.DatabaseSession session,
    List<Task> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Task>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Task] and returns the inserted row.
  ///
  /// The returned [Task] will have its `id` field set.
  Future<Task> insertRow(
    _is.DatabaseSession session,
    Task row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Task>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Task]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [Task]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> upsert(
    _is.DatabaseSession session,
    List<Task> rows, {
    required _is.ColumnSelections<TaskTable> conflictColumns,
    _is.ColumnSelections<TaskTable>? updateColumns,
    _is.WhereExpressionBuilder<TaskTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Task>(
      rows,
      conflictColumns: conflictColumns(Task.t),
      updateColumns: updateColumns?.call(Task.t),
      updateWhere: updateWhere?.call(Task.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Task] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [Task] will have its `id` field set.
  Future<Task?> upsertRow(
    _is.DatabaseSession session,
    Task row, {
    required _is.ColumnSelections<TaskTable> conflictColumns,
    _is.ColumnSelections<TaskTable>? updateColumns,
    _is.WhereExpressionBuilder<TaskTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Task>(
      row,
      conflictColumns: conflictColumns(Task.t),
      updateColumns: updateColumns?.call(Task.t),
      updateWhere: updateWhere?.call(Task.t),
      transaction: transaction,
    );
  }

  /// Updates all [Task]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> update(
    _is.DatabaseSession session,
    List<Task> rows, {
    _is.ColumnSelections<TaskTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Task>(
      rows,
      columns: columns?.call(Task.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Task]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Task> updateRow(
    _is.DatabaseSession session,
    Task row, {
    _is.ColumnSelections<TaskTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Task>(
      row,
      columns: columns?.call(Task.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Task] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Task?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<TaskUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Task>(
      id,
      columnValues: columnValues(Task.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Task]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<TaskUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<TaskTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Task>(
      columnValues: columnValues(Task.t.updateTable),
      where: where(Task.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Task]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> delete(
    _is.DatabaseSession session,
    List<Task> rows, {
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Task>(
      rows,
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Task].
  Future<Task> deleteRow(
    _is.DatabaseSession session,
    Task row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Task>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Task>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TaskTable> where,
    _is.OrderByBuilder<TaskTable>? orderBy,
    _is.OrderByListBuilder<TaskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Task>(
      where: where(Task.t),
      orderBy: orderBy?.call(Task.t),
      orderByList: orderByList?.call(Task.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TaskTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Task>(
      where: where?.call(Task.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Task] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TaskTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Task>(
      where: where(Task.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
