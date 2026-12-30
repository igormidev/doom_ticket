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

abstract class Ticket implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Ticket._({
    this.id,
    required this.owner,
    required this.uid,
    required this.taskId,
    this.taskTitle,
    required this.seconds,
    this.bonusCentiseconds,
    this.bonusCredits,
    required this.earnedAt,
    required this.day,
    required this.platform,
    this.usedAt,
    this.usedOn,
    this.expiresAt,
    this.target,
    required this.targets,
    this.validUntil,
    this.consumedAt,
    bool? paused,
  }) : paused = paused ?? false;

  factory Ticket({
    int? id,
    required int owner,
    required String uid,
    required String taskId,
    String? taskTitle,
    required int seconds,
    int? bonusCentiseconds,
    Map<String, int>? bonusCredits,
    required DateTime earnedAt,
    required String day,
    required String platform,
    DateTime? usedAt,
    String? usedOn,
    DateTime? expiresAt,
    String? target,
    required Map<String, int> targets,
    DateTime? validUntil,
    DateTime? consumedAt,
    bool? paused,
  }) = _TicketImpl;

  factory Ticket.fromJson(Map<String, dynamic> jsonSerialization) {
    return Ticket(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      uid: jsonSerialization['uid'] as String,
      taskId: jsonSerialization['taskId'] as String,
      taskTitle: jsonSerialization['taskTitle'] as String?,
      seconds: jsonSerialization['seconds'] as int,
      bonusCentiseconds: jsonSerialization['bonusCentiseconds'] as int?,
      bonusCredits: jsonSerialization['bonusCredits'] == null
          ? null
          : _ij04tvhs.Protocol().deserialize<Map<String, int>>(
              jsonSerialization['bonusCredits'],
            ),
      earnedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['earnedAt'],
      ),
      day: jsonSerialization['day'] as String,
      platform: jsonSerialization['platform'] as String,
      usedAt: jsonSerialization['usedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['usedAt']),
      usedOn: jsonSerialization['usedOn'] as String?,
      expiresAt: jsonSerialization['expiresAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['expiresAt']),
      target: jsonSerialization['target'] as String?,
      targets: _ij04tvhs.Protocol().deserialize<Map<String, int>>(
        jsonSerialization['targets'],
      ),
      validUntil: jsonSerialization['validUntil'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['validUntil']),
      consumedAt: jsonSerialization['consumedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['consumedAt']),
      paused: jsonSerialization['paused'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['paused']),
    );
  }

  static final t = TicketTable();

  static const db = TicketRepository._();

  @override
  int? id;

  int owner;

  String uid;

  String taskId;

  String? taskTitle;

  int seconds;

  int? bonusCentiseconds;

  Map<String, int>? bonusCredits;

  DateTime earnedAt;

  String day;

  String platform;

  DateTime? usedAt;

  String? usedOn;

  DateTime? expiresAt;

  String? target;

  Map<String, int> targets;

  DateTime? validUntil;

  DateTime? consumedAt;

  bool paused;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Ticket]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Ticket copyWith({
    int? id,
    int? owner,
    String? uid,
    String? taskId,
    String? taskTitle,
    int? seconds,
    int? bonusCentiseconds,
    Map<String, int>? bonusCredits,
    DateTime? earnedAt,
    String? day,
    String? platform,
    DateTime? usedAt,
    String? usedOn,
    DateTime? expiresAt,
    String? target,
    Map<String, int>? targets,
    DateTime? validUntil,
    DateTime? consumedAt,
    bool? paused,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Ticket',
      if (id != null) 'id': id,
      'owner': owner,
      'uid': uid,
      'taskId': taskId,
      if (taskTitle != null) 'taskTitle': taskTitle,
      'seconds': seconds,
      if (bonusCentiseconds != null) 'bonusCentiseconds': bonusCentiseconds,
      if (bonusCredits != null) 'bonusCredits': bonusCredits?.toJson(),
      'earnedAt': earnedAt.toJson(),
      'day': day,
      'platform': platform,
      if (usedAt != null) 'usedAt': usedAt?.toJson(),
      if (usedOn != null) 'usedOn': usedOn,
      if (expiresAt != null) 'expiresAt': expiresAt?.toJson(),
      if (target != null) 'target': target,
      'targets': targets.toJson(),
      if (validUntil != null) 'validUntil': validUntil?.toJson(),
      if (consumedAt != null) 'consumedAt': consumedAt?.toJson(),
      'paused': paused,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static TicketInclude include() {
    return TicketInclude._();
  }

  static TicketIncludeList includeList({
    _is.WhereExpressionBuilder<TicketTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    TicketInclude? include,
  }) {
    return TicketIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TicketImpl extends Ticket {
  _TicketImpl({
    int? id,
    required int owner,
    required String uid,
    required String taskId,
    String? taskTitle,
    required int seconds,
    int? bonusCentiseconds,
    Map<String, int>? bonusCredits,
    required DateTime earnedAt,
    required String day,
    required String platform,
    DateTime? usedAt,
    String? usedOn,
    DateTime? expiresAt,
    String? target,
    required Map<String, int> targets,
    DateTime? validUntil,
    DateTime? consumedAt,
    bool? paused,
  }) : super._(
         id: id,
         owner: owner,
         uid: uid,
         taskId: taskId,
         taskTitle: taskTitle,
         seconds: seconds,
         bonusCentiseconds: bonusCentiseconds,
         bonusCredits: bonusCredits,
         earnedAt: earnedAt,
         day: day,
         platform: platform,
         usedAt: usedAt,
         usedOn: usedOn,
         expiresAt: expiresAt,
         target: target,
         targets: targets,
         validUntil: validUntil,
         consumedAt: consumedAt,
         paused: paused,
       );

  /// Returns a shallow copy of this [Ticket]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Ticket copyWith({
    Object? id = _Undefined,
    int? owner,
    String? uid,
    String? taskId,
    Object? taskTitle = _Undefined,
    int? seconds,
    Object? bonusCentiseconds = _Undefined,
    Object? bonusCredits = _Undefined,
    DateTime? earnedAt,
    String? day,
    String? platform,
    Object? usedAt = _Undefined,
    Object? usedOn = _Undefined,
    Object? expiresAt = _Undefined,
    Object? target = _Undefined,
    Map<String, int>? targets,
    Object? validUntil = _Undefined,
    Object? consumedAt = _Undefined,
    bool? paused,
  }) {
    return Ticket(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      uid: uid ?? this.uid,
      taskId: taskId ?? this.taskId,
      taskTitle: taskTitle is String? ? taskTitle : this.taskTitle,
      seconds: seconds ?? this.seconds,
      bonusCentiseconds: bonusCentiseconds is int?
          ? bonusCentiseconds
          : this.bonusCentiseconds,
      bonusCredits: bonusCredits is Map<String, int>?
          ? bonusCredits
          : this.bonusCredits?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            ),
      earnedAt: earnedAt ?? this.earnedAt,
      day: day ?? this.day,
      platform: platform ?? this.platform,
      usedAt: usedAt is DateTime? ? usedAt : this.usedAt,
      usedOn: usedOn is String? ? usedOn : this.usedOn,
      expiresAt: expiresAt is DateTime? ? expiresAt : this.expiresAt,
      target: target is String? ? target : this.target,
      targets:
          targets ??
          this.targets.map(
            (
              key0,
              value0,
            ) => MapEntry(
              key0,
              value0,
            ),
          ),
      validUntil: validUntil is DateTime? ? validUntil : this.validUntil,
      consumedAt: consumedAt is DateTime? ? consumedAt : this.consumedAt,
      paused: paused ?? this.paused,
    );
  }
}

class TicketUpdateTable extends _is.UpdateTable<TicketTable> {
  TicketUpdateTable(super.table);

  _is.ColumnValue<int, int> owner(int value) => _is.ColumnValue(
    table.owner,
    value,
  );

  _is.ColumnValue<String, String> uid(String value) => _is.ColumnValue(
    table.uid,
    value,
  );

  _is.ColumnValue<String, String> taskId(String value) => _is.ColumnValue(
    table.taskId,
    value,
  );

  _is.ColumnValue<String, String> taskTitle(String? value) => _is.ColumnValue(
    table.taskTitle,
    value,
  );

  _is.ColumnValue<int, int> seconds(int value) => _is.ColumnValue(
    table.seconds,
    value,
  );

  _is.ColumnValue<int, int> bonusCentiseconds(int? value) => _is.ColumnValue(
    table.bonusCentiseconds,
    value,
  );

  _is.ColumnValue<Map<String, int>, Map<String, int>> bonusCredits(
    Map<String, int>? value,
  ) => _is.ColumnValue(
    table.bonusCredits,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> earnedAt(DateTime value) =>
      _is.ColumnValue(
        table.earnedAt,
        value,
      );

  _is.ColumnValue<String, String> day(String value) => _is.ColumnValue(
    table.day,
    value,
  );

  _is.ColumnValue<String, String> platform(String value) => _is.ColumnValue(
    table.platform,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> usedAt(DateTime? value) =>
      _is.ColumnValue(
        table.usedAt,
        value,
      );

  _is.ColumnValue<String, String> usedOn(String? value) => _is.ColumnValue(
    table.usedOn,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> expiresAt(DateTime? value) =>
      _is.ColumnValue(
        table.expiresAt,
        value,
      );

  _is.ColumnValue<String, String> target(String? value) => _is.ColumnValue(
    table.target,
    value,
  );

  _is.ColumnValue<Map<String, int>, Map<String, int>> targets(
    Map<String, int> value,
  ) => _is.ColumnValue(
    table.targets,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> validUntil(DateTime? value) =>
      _is.ColumnValue(
        table.validUntil,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> consumedAt(DateTime? value) =>
      _is.ColumnValue(
        table.consumedAt,
        value,
      );

  _is.ColumnValue<bool, bool> paused(bool value) => _is.ColumnValue(
    table.paused,
    value,
  );
}

class TicketTable extends _is.Table<int?> {
  TicketTable({super.tableRelation}) : super(tableName: 'dt_ticket') {
    updateTable = TicketUpdateTable(this);
    owner = _is.ColumnInt(
      'owner',
      this,
    );
    uid = _is.ColumnString(
      'uid',
      this,
    );
    taskId = _is.ColumnString(
      'taskId',
      this,
    );
    taskTitle = _is.ColumnString(
      'taskTitle',
      this,
    );
    seconds = _is.ColumnInt(
      'seconds',
      this,
    );
    bonusCentiseconds = _is.ColumnInt(
      'bonusCentiseconds',
      this,
    );
    bonusCredits = _is.ColumnSerializable<Map<String, int>>(
      'bonusCredits',
      this,
    );
    earnedAt = _is.ColumnDateTime(
      'earnedAt',
      this,
    );
    day = _is.ColumnString(
      'day',
      this,
    );
    platform = _is.ColumnString(
      'platform',
      this,
    );
    usedAt = _is.ColumnDateTime(
      'usedAt',
      this,
    );
    usedOn = _is.ColumnString(
      'usedOn',
      this,
    );
    expiresAt = _is.ColumnDateTime(
      'expiresAt',
      this,
    );
    target = _is.ColumnString(
      'target',
      this,
    );
    targets = _is.ColumnSerializable<Map<String, int>>(
      'targets',
      this,
    );
    validUntil = _is.ColumnDateTime(
      'validUntil',
      this,
    );
    consumedAt = _is.ColumnDateTime(
      'consumedAt',
      this,
    );
    paused = _is.ColumnBool(
      'paused',
      this,
      hasDefault: true,
    );
  }

  late final TicketUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnString uid;

  late final _is.ColumnString taskId;

  late final _is.ColumnString taskTitle;

  late final _is.ColumnInt seconds;

  late final _is.ColumnInt bonusCentiseconds;

  late final _is.ColumnSerializable<Map<String, int>> bonusCredits;

  late final _is.ColumnDateTime earnedAt;

  late final _is.ColumnString day;

  late final _is.ColumnString platform;

  late final _is.ColumnDateTime usedAt;

  late final _is.ColumnString usedOn;

  late final _is.ColumnDateTime expiresAt;

  late final _is.ColumnString target;

  late final _is.ColumnSerializable<Map<String, int>> targets;

  late final _is.ColumnDateTime validUntil;

  late final _is.ColumnDateTime consumedAt;

  late final _is.ColumnBool paused;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    uid,
    taskId,
    taskTitle,
    seconds,
    bonusCentiseconds,
    bonusCredits,
    earnedAt,
    day,
    platform,
    usedAt,
    usedOn,
    expiresAt,
    target,
    targets,
    validUntil,
    consumedAt,
    paused,
  ];
}

class TicketInclude extends _is.IncludeObject {
  TicketInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Ticket.t;
}

class TicketIncludeList extends _is.IncludeList {
  TicketIncludeList._({
    _is.WhereExpressionBuilder<TicketTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Ticket.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Ticket.t;
}

class TicketRepository {
  const TicketRepository._();

  /// Returns a list of [Ticket]s matching the given query parameters.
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
  Future<List<Ticket>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TicketTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Ticket>(
      where: where?.call(Ticket.t),
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [Ticket] matching the given query parameters.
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
  Future<Ticket?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TicketTable>? where,
    int? offset,
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Ticket>(
      where: where?.call(Ticket.t),
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Ticket] by its [id] or null if no such row exists.
  Future<Ticket?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Ticket>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Ticket]s in the list and returns the inserted rows.
  ///
  /// The returned [Ticket]s will have their `id` fields set.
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
  Future<List<Ticket>> insert(
    _is.DatabaseSession session,
    List<Ticket> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Ticket>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Ticket] and returns the inserted row.
  ///
  /// The returned [Ticket] will have its `id` field set.
  Future<Ticket> insertRow(
    _is.DatabaseSession session,
    Ticket row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Ticket>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Ticket]s in the list and returns the resulting rows.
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
  /// The returned [Ticket]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Ticket>> upsert(
    _is.DatabaseSession session,
    List<Ticket> rows, {
    required _is.ColumnSelections<TicketTable> conflictColumns,
    _is.ColumnSelections<TicketTable>? updateColumns,
    _is.WhereExpressionBuilder<TicketTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Ticket>(
      rows,
      conflictColumns: conflictColumns(Ticket.t),
      updateColumns: updateColumns?.call(Ticket.t),
      updateWhere: updateWhere?.call(Ticket.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Ticket] and returns the resulting row.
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
  /// The returned [Ticket] will have its `id` field set.
  Future<Ticket?> upsertRow(
    _is.DatabaseSession session,
    Ticket row, {
    required _is.ColumnSelections<TicketTable> conflictColumns,
    _is.ColumnSelections<TicketTable>? updateColumns,
    _is.WhereExpressionBuilder<TicketTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Ticket>(
      row,
      conflictColumns: conflictColumns(Ticket.t),
      updateColumns: updateColumns?.call(Ticket.t),
      updateWhere: updateWhere?.call(Ticket.t),
      transaction: transaction,
    );
  }

  /// Updates all [Ticket]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Ticket>> update(
    _is.DatabaseSession session,
    List<Ticket> rows, {
    _is.ColumnSelections<TicketTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Ticket>(
      rows,
      columns: columns?.call(Ticket.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Ticket]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Ticket> updateRow(
    _is.DatabaseSession session,
    Ticket row, {
    _is.ColumnSelections<TicketTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Ticket>(
      row,
      columns: columns?.call(Ticket.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Ticket] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Ticket?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<TicketUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Ticket>(
      id,
      columnValues: columnValues(Ticket.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Ticket]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Ticket>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<TicketUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<TicketTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Ticket>(
      columnValues: columnValues(Ticket.t.updateTable),
      where: where(Ticket.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Ticket]s in the list and returns the deleted rows.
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
  Future<List<Ticket>> delete(
    _is.DatabaseSession session,
    List<Ticket> rows, {
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Ticket>(
      rows,
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Ticket].
  Future<Ticket> deleteRow(
    _is.DatabaseSession session,
    Ticket row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Ticket>(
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
  Future<List<Ticket>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TicketTable> where,
    _is.OrderByBuilder<TicketTable>? orderBy,
    _is.OrderByListBuilder<TicketTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Ticket>(
      where: where(Ticket.t),
      orderBy: orderBy?.call(Ticket.t),
      orderByList: orderByList?.call(Ticket.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TicketTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Ticket>(
      where: where?.call(Ticket.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Ticket] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TicketTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Ticket>(
      where: where(Ticket.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
