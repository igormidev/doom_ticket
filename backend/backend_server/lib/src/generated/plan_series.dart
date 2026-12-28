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

abstract class PlanSeries
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PlanSeries._({
    this.id,
    required this.owner,
    required this.uid,
    required this.title,
    required this.description,
    this.question,
    int? rewardSeconds,
    int? unitSeconds,
    required this.createdAt,
    required this.firstDay,
    required this.mode,
    required this.weekdays,
    required this.monthDays,
    required this.dates,
    required this.carry,
    this.dueDays,
    this.dueTime,
    this.stoppedAt,
  }) : rewardSeconds = rewardSeconds ?? 300,
       unitSeconds = unitSeconds ?? 0;

  factory PlanSeries({
    int? id,
    required int owner,
    required String uid,
    required String title,
    required String description,
    String? question,
    int? rewardSeconds,
    int? unitSeconds,
    required DateTime createdAt,
    required String firstDay,
    required String mode,
    required List<int> weekdays,
    required List<int> monthDays,
    required List<String> dates,
    required String carry,
    int? dueDays,
    String? dueTime,
    DateTime? stoppedAt,
  }) = _PlanSeriesImpl;

  factory PlanSeries.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlanSeries(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      uid: jsonSerialization['uid'] as String,
      title: jsonSerialization['title'] as String,
      description: jsonSerialization['description'] as String,
      question: jsonSerialization['question'] as String?,
      rewardSeconds: jsonSerialization['rewardSeconds'] as int?,
      unitSeconds: jsonSerialization['unitSeconds'] as int?,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      firstDay: jsonSerialization['firstDay'] as String,
      mode: jsonSerialization['mode'] as String,
      weekdays: _ij04tvhs.Protocol().deserialize<List<int>>(
        jsonSerialization['weekdays'],
      ),
      monthDays: _ij04tvhs.Protocol().deserialize<List<int>>(
        jsonSerialization['monthDays'],
      ),
      dates: _ij04tvhs.Protocol().deserialize<List<String>>(
        jsonSerialization['dates'],
      ),
      carry: jsonSerialization['carry'] as String,
      dueDays: jsonSerialization['dueDays'] as int?,
      dueTime: jsonSerialization['dueTime'] as String?,
      stoppedAt: jsonSerialization['stoppedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['stoppedAt']),
    );
  }

  static final t = PlanSeriesTable();

  static const db = PlanSeriesRepository._();

  @override
  int? id;

  int owner;

  String uid;

  String title;

  String description;

  String? question;

  int rewardSeconds;

  int unitSeconds;

  DateTime createdAt;

  String firstDay;

  String mode;

  List<int> weekdays;

  List<int> monthDays;

  List<String> dates;

  String carry;

  int? dueDays;

  String? dueTime;

  DateTime? stoppedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PlanSeries]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PlanSeries copyWith({
    int? id,
    int? owner,
    String? uid,
    String? title,
    String? description,
    String? question,
    int? rewardSeconds,
    int? unitSeconds,
    DateTime? createdAt,
    String? firstDay,
    String? mode,
    List<int>? weekdays,
    List<int>? monthDays,
    List<String>? dates,
    String? carry,
    int? dueDays,
    String? dueTime,
    DateTime? stoppedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlanSeries',
      if (id != null) 'id': id,
      'owner': owner,
      'uid': uid,
      'title': title,
      'description': description,
      if (question != null) 'question': question,
      'rewardSeconds': rewardSeconds,
      'unitSeconds': unitSeconds,
      'createdAt': createdAt.toJson(),
      'firstDay': firstDay,
      'mode': mode,
      'weekdays': weekdays.toJson(),
      'monthDays': monthDays.toJson(),
      'dates': dates.toJson(),
      'carry': carry,
      if (dueDays != null) 'dueDays': dueDays,
      if (dueTime != null) 'dueTime': dueTime,
      if (stoppedAt != null) 'stoppedAt': stoppedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PlanSeriesInclude include() {
    return PlanSeriesInclude._();
  }

  static PlanSeriesIncludeList includeList({
    _is.WhereExpressionBuilder<PlanSeriesTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    PlanSeriesInclude? include,
  }) {
    return PlanSeriesIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PlanSeriesImpl extends PlanSeries {
  _PlanSeriesImpl({
    int? id,
    required int owner,
    required String uid,
    required String title,
    required String description,
    String? question,
    int? rewardSeconds,
    int? unitSeconds,
    required DateTime createdAt,
    required String firstDay,
    required String mode,
    required List<int> weekdays,
    required List<int> monthDays,
    required List<String> dates,
    required String carry,
    int? dueDays,
    String? dueTime,
    DateTime? stoppedAt,
  }) : super._(
         id: id,
         owner: owner,
         uid: uid,
         title: title,
         description: description,
         question: question,
         rewardSeconds: rewardSeconds,
         unitSeconds: unitSeconds,
         createdAt: createdAt,
         firstDay: firstDay,
         mode: mode,
         weekdays: weekdays,
         monthDays: monthDays,
         dates: dates,
         carry: carry,
         dueDays: dueDays,
         dueTime: dueTime,
         stoppedAt: stoppedAt,
       );

  /// Returns a shallow copy of this [PlanSeries]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PlanSeries copyWith({
    Object? id = _Undefined,
    int? owner,
    String? uid,
    String? title,
    String? description,
    Object? question = _Undefined,
    int? rewardSeconds,
    int? unitSeconds,
    DateTime? createdAt,
    String? firstDay,
    String? mode,
    List<int>? weekdays,
    List<int>? monthDays,
    List<String>? dates,
    String? carry,
    Object? dueDays = _Undefined,
    Object? dueTime = _Undefined,
    Object? stoppedAt = _Undefined,
  }) {
    return PlanSeries(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      uid: uid ?? this.uid,
      title: title ?? this.title,
      description: description ?? this.description,
      question: question is String? ? question : this.question,
      rewardSeconds: rewardSeconds ?? this.rewardSeconds,
      unitSeconds: unitSeconds ?? this.unitSeconds,
      createdAt: createdAt ?? this.createdAt,
      firstDay: firstDay ?? this.firstDay,
      mode: mode ?? this.mode,
      weekdays: weekdays ?? this.weekdays.map((e0) => e0).toList(),
      monthDays: monthDays ?? this.monthDays.map((e0) => e0).toList(),
      dates: dates ?? this.dates.map((e0) => e0).toList(),
      carry: carry ?? this.carry,
      dueDays: dueDays is int? ? dueDays : this.dueDays,
      dueTime: dueTime is String? ? dueTime : this.dueTime,
      stoppedAt: stoppedAt is DateTime? ? stoppedAt : this.stoppedAt,
    );
  }
}

class PlanSeriesUpdateTable extends _is.UpdateTable<PlanSeriesTable> {
  PlanSeriesUpdateTable(super.table);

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

  _is.ColumnValue<String, String> description(String value) => _is.ColumnValue(
    table.description,
    value,
  );

  _is.ColumnValue<String, String> question(String? value) => _is.ColumnValue(
    table.question,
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

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );

  _is.ColumnValue<String, String> firstDay(String value) => _is.ColumnValue(
    table.firstDay,
    value,
  );

  _is.ColumnValue<String, String> mode(String value) => _is.ColumnValue(
    table.mode,
    value,
  );

  _is.ColumnValue<List<int>, List<int>> weekdays(List<int> value) =>
      _is.ColumnValue(
        table.weekdays,
        value,
      );

  _is.ColumnValue<List<int>, List<int>> monthDays(List<int> value) =>
      _is.ColumnValue(
        table.monthDays,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> dates(List<String> value) =>
      _is.ColumnValue(
        table.dates,
        value,
      );

  _is.ColumnValue<String, String> carry(String value) => _is.ColumnValue(
    table.carry,
    value,
  );

  _is.ColumnValue<int, int> dueDays(int? value) => _is.ColumnValue(
    table.dueDays,
    value,
  );

  _is.ColumnValue<String, String> dueTime(String? value) => _is.ColumnValue(
    table.dueTime,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> stoppedAt(DateTime? value) =>
      _is.ColumnValue(
        table.stoppedAt,
        value,
      );
}

class PlanSeriesTable extends _is.Table<int?> {
  PlanSeriesTable({super.tableRelation}) : super(tableName: 'dt_plan_series') {
    updateTable = PlanSeriesUpdateTable(this);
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
    description = _is.ColumnString(
      'description',
      this,
    );
    question = _is.ColumnString(
      'question',
      this,
    );
    rewardSeconds = _is.ColumnInt(
      'rewardSeconds',
      this,
      hasDefault: true,
    );
    unitSeconds = _is.ColumnInt(
      'unitSeconds',
      this,
      hasDefault: true,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
    );
    firstDay = _is.ColumnString(
      'firstDay',
      this,
    );
    mode = _is.ColumnString(
      'mode',
      this,
    );
    weekdays = _is.ColumnSerializable<List<int>>(
      'weekdays',
      this,
    );
    monthDays = _is.ColumnSerializable<List<int>>(
      'monthDays',
      this,
    );
    dates = _is.ColumnSerializable<List<String>>(
      'dates',
      this,
    );
    carry = _is.ColumnString(
      'carry',
      this,
    );
    dueDays = _is.ColumnInt(
      'dueDays',
      this,
    );
    dueTime = _is.ColumnString(
      'dueTime',
      this,
    );
    stoppedAt = _is.ColumnDateTime(
      'stoppedAt',
      this,
    );
  }

  late final PlanSeriesUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnString uid;

  late final _is.ColumnString title;

  late final _is.ColumnString description;

  late final _is.ColumnString question;

  late final _is.ColumnInt rewardSeconds;

  late final _is.ColumnInt unitSeconds;

  late final _is.ColumnDateTime createdAt;

  late final _is.ColumnString firstDay;

  late final _is.ColumnString mode;

  late final _is.ColumnSerializable<List<int>> weekdays;

  late final _is.ColumnSerializable<List<int>> monthDays;

  late final _is.ColumnSerializable<List<String>> dates;

  late final _is.ColumnString carry;

  late final _is.ColumnInt dueDays;

  late final _is.ColumnString dueTime;

  late final _is.ColumnDateTime stoppedAt;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    uid,
    title,
    description,
    question,
    rewardSeconds,
    unitSeconds,
    createdAt,
    firstDay,
    mode,
    weekdays,
    monthDays,
    dates,
    carry,
    dueDays,
    dueTime,
    stoppedAt,
  ];
}

class PlanSeriesInclude extends _is.IncludeObject {
  PlanSeriesInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PlanSeries.t;
}

class PlanSeriesIncludeList extends _is.IncludeList {
  PlanSeriesIncludeList._({
    _is.WhereExpressionBuilder<PlanSeriesTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PlanSeries.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PlanSeries.t;
}

class PlanSeriesRepository {
  const PlanSeriesRepository._();

  /// Returns a list of [PlanSeries]s matching the given query parameters.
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
  Future<List<PlanSeries>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanSeriesTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PlanSeries>(
      where: where?.call(PlanSeries.t),
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [PlanSeries] matching the given query parameters.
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
  Future<PlanSeries?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanSeriesTable>? where,
    int? offset,
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PlanSeries>(
      where: where?.call(PlanSeries.t),
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PlanSeries] by its [id] or null if no such row exists.
  Future<PlanSeries?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PlanSeries>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PlanSeries]s in the list and returns the inserted rows.
  ///
  /// The returned [PlanSeries]s will have their `id` fields set.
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
  Future<List<PlanSeries>> insert(
    _is.DatabaseSession session,
    List<PlanSeries> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PlanSeries>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PlanSeries] and returns the inserted row.
  ///
  /// The returned [PlanSeries] will have its `id` field set.
  Future<PlanSeries> insertRow(
    _is.DatabaseSession session,
    PlanSeries row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PlanSeries>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PlanSeries]s in the list and returns the resulting rows.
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
  /// The returned [PlanSeries]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanSeries>> upsert(
    _is.DatabaseSession session,
    List<PlanSeries> rows, {
    required _is.ColumnSelections<PlanSeriesTable> conflictColumns,
    _is.ColumnSelections<PlanSeriesTable>? updateColumns,
    _is.WhereExpressionBuilder<PlanSeriesTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PlanSeries>(
      rows,
      conflictColumns: conflictColumns(PlanSeries.t),
      updateColumns: updateColumns?.call(PlanSeries.t),
      updateWhere: updateWhere?.call(PlanSeries.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PlanSeries] and returns the resulting row.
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
  /// The returned [PlanSeries] will have its `id` field set.
  Future<PlanSeries?> upsertRow(
    _is.DatabaseSession session,
    PlanSeries row, {
    required _is.ColumnSelections<PlanSeriesTable> conflictColumns,
    _is.ColumnSelections<PlanSeriesTable>? updateColumns,
    _is.WhereExpressionBuilder<PlanSeriesTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PlanSeries>(
      row,
      conflictColumns: conflictColumns(PlanSeries.t),
      updateColumns: updateColumns?.call(PlanSeries.t),
      updateWhere: updateWhere?.call(PlanSeries.t),
      transaction: transaction,
    );
  }

  /// Updates all [PlanSeries]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanSeries>> update(
    _is.DatabaseSession session,
    List<PlanSeries> rows, {
    _is.ColumnSelections<PlanSeriesTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PlanSeries>(
      rows,
      columns: columns?.call(PlanSeries.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PlanSeries]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PlanSeries> updateRow(
    _is.DatabaseSession session,
    PlanSeries row, {
    _is.ColumnSelections<PlanSeriesTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PlanSeries>(
      row,
      columns: columns?.call(PlanSeries.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PlanSeries] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PlanSeries?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PlanSeriesUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PlanSeries>(
      id,
      columnValues: columnValues(PlanSeries.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PlanSeries]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanSeries>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PlanSeriesUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PlanSeriesTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PlanSeries>(
      columnValues: columnValues(PlanSeries.t.updateTable),
      where: where(PlanSeries.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PlanSeries]s in the list and returns the deleted rows.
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
  Future<List<PlanSeries>> delete(
    _is.DatabaseSession session,
    List<PlanSeries> rows, {
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PlanSeries>(
      rows,
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PlanSeries].
  Future<PlanSeries> deleteRow(
    _is.DatabaseSession session,
    PlanSeries row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PlanSeries>(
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
  Future<List<PlanSeries>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlanSeriesTable> where,
    _is.OrderByBuilder<PlanSeriesTable>? orderBy,
    _is.OrderByListBuilder<PlanSeriesTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PlanSeries>(
      where: where(PlanSeries.t),
      orderBy: orderBy?.call(PlanSeries.t),
      orderByList: orderByList?.call(PlanSeries.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanSeriesTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PlanSeries>(
      where: where?.call(PlanSeries.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PlanSeries] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlanSeriesTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PlanSeries>(
      where: where(PlanSeries.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
