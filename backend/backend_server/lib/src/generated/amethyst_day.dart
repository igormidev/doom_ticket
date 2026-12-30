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
import 'package:serverpod/serverpod.dart' as _is;

abstract class AmethystDay
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AmethystDay._({
    this.id,
    required this.task,
    required this.day,
    this.dailyTarget,
    required this.dailyLimit,
    required this.prior,
    required this.outcome,
    required this.gross,
    int? priorShields,
    int? multiplier,
    this.targetDone,
    this.limitDone,
    this.chestLimit,
  }) : priorShields = priorShields ?? 0,
       multiplier = multiplier ?? 1;

  factory AmethystDay({
    int? id,
    required int task,
    required String day,
    int? dailyTarget,
    required int dailyLimit,
    required int prior,
    required String outcome,
    required int gross,
    int? priorShields,
    int? multiplier,
    bool? targetDone,
    bool? limitDone,
    int? chestLimit,
  }) = _AmethystDayImpl;

  factory AmethystDay.fromJson(Map<String, dynamic> jsonSerialization) {
    return AmethystDay(
      id: jsonSerialization['id'] as int?,
      task: jsonSerialization['task'] as int,
      day: jsonSerialization['day'] as String,
      dailyTarget: jsonSerialization['dailyTarget'] as int?,
      dailyLimit: jsonSerialization['dailyLimit'] as int,
      prior: jsonSerialization['prior'] as int,
      outcome: jsonSerialization['outcome'] as String,
      gross: jsonSerialization['gross'] as int,
      priorShields: jsonSerialization['priorShields'] as int?,
      multiplier: jsonSerialization['multiplier'] as int?,
      targetDone: jsonSerialization['targetDone'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['targetDone']),
      limitDone: jsonSerialization['limitDone'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['limitDone']),
      chestLimit: jsonSerialization['chestLimit'] as int?,
    );
  }

  static final t = AmethystDayTable();

  static const db = AmethystDayRepository._();

  @override
  int? id;

  int task;

  String day;

  int? dailyTarget;

  int dailyLimit;

  int prior;

  String outcome;

  int gross;

  int priorShields;

  int multiplier;

  bool? targetDone;

  bool? limitDone;

  int? chestLimit;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AmethystDay]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AmethystDay copyWith({
    int? id,
    int? task,
    String? day,
    int? dailyTarget,
    int? dailyLimit,
    int? prior,
    String? outcome,
    int? gross,
    int? priorShields,
    int? multiplier,
    bool? targetDone,
    bool? limitDone,
    int? chestLimit,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AmethystDay',
      if (id != null) 'id': id,
      'task': task,
      'day': day,
      if (dailyTarget != null) 'dailyTarget': dailyTarget,
      'dailyLimit': dailyLimit,
      'prior': prior,
      'outcome': outcome,
      'gross': gross,
      'priorShields': priorShields,
      'multiplier': multiplier,
      if (targetDone != null) 'targetDone': targetDone,
      if (limitDone != null) 'limitDone': limitDone,
      if (chestLimit != null) 'chestLimit': chestLimit,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AmethystDayInclude include() {
    return AmethystDayInclude._();
  }

  static AmethystDayIncludeList includeList({
    _is.WhereExpressionBuilder<AmethystDayTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    AmethystDayInclude? include,
  }) {
    return AmethystDayIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AmethystDayImpl extends AmethystDay {
  _AmethystDayImpl({
    int? id,
    required int task,
    required String day,
    int? dailyTarget,
    required int dailyLimit,
    required int prior,
    required String outcome,
    required int gross,
    int? priorShields,
    int? multiplier,
    bool? targetDone,
    bool? limitDone,
    int? chestLimit,
  }) : super._(
         id: id,
         task: task,
         day: day,
         dailyTarget: dailyTarget,
         dailyLimit: dailyLimit,
         prior: prior,
         outcome: outcome,
         gross: gross,
         priorShields: priorShields,
         multiplier: multiplier,
         targetDone: targetDone,
         limitDone: limitDone,
         chestLimit: chestLimit,
       );

  /// Returns a shallow copy of this [AmethystDay]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AmethystDay copyWith({
    Object? id = _Undefined,
    int? task,
    String? day,
    Object? dailyTarget = _Undefined,
    int? dailyLimit,
    int? prior,
    String? outcome,
    int? gross,
    int? priorShields,
    int? multiplier,
    Object? targetDone = _Undefined,
    Object? limitDone = _Undefined,
    Object? chestLimit = _Undefined,
  }) {
    return AmethystDay(
      id: id is int? ? id : this.id,
      task: task ?? this.task,
      day: day ?? this.day,
      dailyTarget: dailyTarget is int? ? dailyTarget : this.dailyTarget,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      prior: prior ?? this.prior,
      outcome: outcome ?? this.outcome,
      gross: gross ?? this.gross,
      priorShields: priorShields ?? this.priorShields,
      multiplier: multiplier ?? this.multiplier,
      targetDone: targetDone is bool? ? targetDone : this.targetDone,
      limitDone: limitDone is bool? ? limitDone : this.limitDone,
      chestLimit: chestLimit is int? ? chestLimit : this.chestLimit,
    );
  }
}

class AmethystDayUpdateTable extends _is.UpdateTable<AmethystDayTable> {
  AmethystDayUpdateTable(super.table);

  _is.ColumnValue<int, int> task(int value) => _is.ColumnValue(
    table.task,
    value,
  );

  _is.ColumnValue<String, String> day(String value) => _is.ColumnValue(
    table.day,
    value,
  );

  _is.ColumnValue<int, int> dailyTarget(int? value) => _is.ColumnValue(
    table.dailyTarget,
    value,
  );

  _is.ColumnValue<int, int> dailyLimit(int value) => _is.ColumnValue(
    table.dailyLimit,
    value,
  );

  _is.ColumnValue<int, int> prior(int value) => _is.ColumnValue(
    table.prior,
    value,
  );

  _is.ColumnValue<String, String> outcome(String value) => _is.ColumnValue(
    table.outcome,
    value,
  );

  _is.ColumnValue<int, int> gross(int value) => _is.ColumnValue(
    table.gross,
    value,
  );

  _is.ColumnValue<int, int> priorShields(int value) => _is.ColumnValue(
    table.priorShields,
    value,
  );

  _is.ColumnValue<int, int> multiplier(int value) => _is.ColumnValue(
    table.multiplier,
    value,
  );

  _is.ColumnValue<bool, bool> targetDone(bool? value) => _is.ColumnValue(
    table.targetDone,
    value,
  );

  _is.ColumnValue<bool, bool> limitDone(bool? value) => _is.ColumnValue(
    table.limitDone,
    value,
  );

  _is.ColumnValue<int, int> chestLimit(int? value) => _is.ColumnValue(
    table.chestLimit,
    value,
  );
}

class AmethystDayTable extends _is.Table<int?> {
  AmethystDayTable({super.tableRelation})
    : super(tableName: 'dt_amethyst_day') {
    updateTable = AmethystDayUpdateTable(this);
    task = _is.ColumnInt(
      'task',
      this,
    );
    day = _is.ColumnString(
      'day',
      this,
    );
    dailyTarget = _is.ColumnInt(
      'dailyTarget',
      this,
    );
    dailyLimit = _is.ColumnInt(
      'dailyLimit',
      this,
    );
    prior = _is.ColumnInt(
      'prior',
      this,
    );
    outcome = _is.ColumnString(
      'outcome',
      this,
    );
    gross = _is.ColumnInt(
      'gross',
      this,
    );
    priorShields = _is.ColumnInt(
      'priorShields',
      this,
      hasDefault: true,
    );
    multiplier = _is.ColumnInt(
      'multiplier',
      this,
      hasDefault: true,
    );
    targetDone = _is.ColumnBool(
      'targetDone',
      this,
    );
    limitDone = _is.ColumnBool(
      'limitDone',
      this,
    );
    chestLimit = _is.ColumnInt(
      'chestLimit',
      this,
    );
  }

  late final AmethystDayUpdateTable updateTable;

  late final _is.ColumnInt task;

  late final _is.ColumnString day;

  late final _is.ColumnInt dailyTarget;

  late final _is.ColumnInt dailyLimit;

  late final _is.ColumnInt prior;

  late final _is.ColumnString outcome;

  late final _is.ColumnInt gross;

  late final _is.ColumnInt priorShields;

  late final _is.ColumnInt multiplier;

  late final _is.ColumnBool targetDone;

  late final _is.ColumnBool limitDone;

  late final _is.ColumnInt chestLimit;

  @override
  List<_is.Column> get columns => [
    id,
    task,
    day,
    dailyTarget,
    dailyLimit,
    prior,
    outcome,
    gross,
    priorShields,
    multiplier,
    targetDone,
    limitDone,
    chestLimit,
  ];
}

class AmethystDayInclude extends _is.IncludeObject {
  AmethystDayInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AmethystDay.t;
}

class AmethystDayIncludeList extends _is.IncludeList {
  AmethystDayIncludeList._({
    _is.WhereExpressionBuilder<AmethystDayTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AmethystDay.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AmethystDay.t;
}

class AmethystDayRepository {
  const AmethystDayRepository._();

  /// Returns a list of [AmethystDay]s matching the given query parameters.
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
  Future<List<AmethystDay>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AmethystDayTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AmethystDay>(
      where: where?.call(AmethystDay.t),
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [AmethystDay] matching the given query parameters.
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
  Future<AmethystDay?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AmethystDayTable>? where,
    int? offset,
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AmethystDay>(
      where: where?.call(AmethystDay.t),
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AmethystDay] by its [id] or null if no such row exists.
  Future<AmethystDay?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AmethystDay>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AmethystDay]s in the list and returns the inserted rows.
  ///
  /// The returned [AmethystDay]s will have their `id` fields set.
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
  Future<List<AmethystDay>> insert(
    _is.DatabaseSession session,
    List<AmethystDay> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AmethystDay>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AmethystDay] and returns the inserted row.
  ///
  /// The returned [AmethystDay] will have its `id` field set.
  Future<AmethystDay> insertRow(
    _is.DatabaseSession session,
    AmethystDay row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AmethystDay>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AmethystDay]s in the list and returns the resulting rows.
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
  /// The returned [AmethystDay]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AmethystDay>> upsert(
    _is.DatabaseSession session,
    List<AmethystDay> rows, {
    required _is.ColumnSelections<AmethystDayTable> conflictColumns,
    _is.ColumnSelections<AmethystDayTable>? updateColumns,
    _is.WhereExpressionBuilder<AmethystDayTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AmethystDay>(
      rows,
      conflictColumns: conflictColumns(AmethystDay.t),
      updateColumns: updateColumns?.call(AmethystDay.t),
      updateWhere: updateWhere?.call(AmethystDay.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AmethystDay] and returns the resulting row.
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
  /// The returned [AmethystDay] will have its `id` field set.
  Future<AmethystDay?> upsertRow(
    _is.DatabaseSession session,
    AmethystDay row, {
    required _is.ColumnSelections<AmethystDayTable> conflictColumns,
    _is.ColumnSelections<AmethystDayTable>? updateColumns,
    _is.WhereExpressionBuilder<AmethystDayTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AmethystDay>(
      row,
      conflictColumns: conflictColumns(AmethystDay.t),
      updateColumns: updateColumns?.call(AmethystDay.t),
      updateWhere: updateWhere?.call(AmethystDay.t),
      transaction: transaction,
    );
  }

  /// Updates all [AmethystDay]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AmethystDay>> update(
    _is.DatabaseSession session,
    List<AmethystDay> rows, {
    _is.ColumnSelections<AmethystDayTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AmethystDay>(
      rows,
      columns: columns?.call(AmethystDay.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AmethystDay]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AmethystDay> updateRow(
    _is.DatabaseSession session,
    AmethystDay row, {
    _is.ColumnSelections<AmethystDayTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AmethystDay>(
      row,
      columns: columns?.call(AmethystDay.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AmethystDay] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AmethystDay?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AmethystDayUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AmethystDay>(
      id,
      columnValues: columnValues(AmethystDay.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AmethystDay]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AmethystDay>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AmethystDayUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<AmethystDayTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AmethystDay>(
      columnValues: columnValues(AmethystDay.t.updateTable),
      where: where(AmethystDay.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AmethystDay]s in the list and returns the deleted rows.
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
  Future<List<AmethystDay>> delete(
    _is.DatabaseSession session,
    List<AmethystDay> rows, {
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AmethystDay>(
      rows,
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AmethystDay].
  Future<AmethystDay> deleteRow(
    _is.DatabaseSession session,
    AmethystDay row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AmethystDay>(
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
  Future<List<AmethystDay>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AmethystDayTable> where,
    _is.OrderByBuilder<AmethystDayTable>? orderBy,
    _is.OrderByListBuilder<AmethystDayTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AmethystDay>(
      where: where(AmethystDay.t),
      orderBy: orderBy?.call(AmethystDay.t),
      orderByList: orderByList?.call(AmethystDay.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AmethystDayTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AmethystDay>(
      where: where?.call(AmethystDay.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AmethystDay] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AmethystDayTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AmethystDay>(
      where: where(AmethystDay.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
