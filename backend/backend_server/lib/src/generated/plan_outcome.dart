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

abstract class PlanOutcome
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PlanOutcome._({
    this.id,
    required this.owner,
    required this.series,
    required this.day,
    required this.status,
    required this.endedAt,
    this.reviewId,
    this.minutes,
    int? awardedSeconds,
  }) : awardedSeconds = awardedSeconds ?? 0;

  factory PlanOutcome({
    int? id,
    required int owner,
    required int series,
    required String day,
    required String status,
    required DateTime endedAt,
    String? reviewId,
    int? minutes,
    int? awardedSeconds,
  }) = _PlanOutcomeImpl;

  factory PlanOutcome.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlanOutcome(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      series: jsonSerialization['series'] as int,
      day: jsonSerialization['day'] as String,
      status: jsonSerialization['status'] as String,
      endedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      reviewId: jsonSerialization['reviewId'] as String?,
      minutes: jsonSerialization['minutes'] as int?,
      awardedSeconds: jsonSerialization['awardedSeconds'] as int?,
    );
  }

  static final t = PlanOutcomeTable();

  static const db = PlanOutcomeRepository._();

  @override
  int? id;

  int owner;

  int series;

  String day;

  String status;

  DateTime endedAt;

  String? reviewId;

  int? minutes;

  int awardedSeconds;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PlanOutcome]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PlanOutcome copyWith({
    int? id,
    int? owner,
    int? series,
    String? day,
    String? status,
    DateTime? endedAt,
    String? reviewId,
    int? minutes,
    int? awardedSeconds,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlanOutcome',
      if (id != null) 'id': id,
      'owner': owner,
      'series': series,
      'day': day,
      'status': status,
      'endedAt': endedAt.toJson(),
      if (reviewId != null) 'reviewId': reviewId,
      if (minutes != null) 'minutes': minutes,
      'awardedSeconds': awardedSeconds,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PlanOutcomeInclude include() {
    return PlanOutcomeInclude._();
  }

  static PlanOutcomeIncludeList includeList({
    _is.WhereExpressionBuilder<PlanOutcomeTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    PlanOutcomeInclude? include,
  }) {
    return PlanOutcomeIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PlanOutcomeImpl extends PlanOutcome {
  _PlanOutcomeImpl({
    int? id,
    required int owner,
    required int series,
    required String day,
    required String status,
    required DateTime endedAt,
    String? reviewId,
    int? minutes,
    int? awardedSeconds,
  }) : super._(
         id: id,
         owner: owner,
         series: series,
         day: day,
         status: status,
         endedAt: endedAt,
         reviewId: reviewId,
         minutes: minutes,
         awardedSeconds: awardedSeconds,
       );

  /// Returns a shallow copy of this [PlanOutcome]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PlanOutcome copyWith({
    Object? id = _Undefined,
    int? owner,
    int? series,
    String? day,
    String? status,
    DateTime? endedAt,
    Object? reviewId = _Undefined,
    Object? minutes = _Undefined,
    int? awardedSeconds,
  }) {
    return PlanOutcome(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      series: series ?? this.series,
      day: day ?? this.day,
      status: status ?? this.status,
      endedAt: endedAt ?? this.endedAt,
      reviewId: reviewId is String? ? reviewId : this.reviewId,
      minutes: minutes is int? ? minutes : this.minutes,
      awardedSeconds: awardedSeconds ?? this.awardedSeconds,
    );
  }
}

class PlanOutcomeUpdateTable extends _is.UpdateTable<PlanOutcomeTable> {
  PlanOutcomeUpdateTable(super.table);

  _is.ColumnValue<int, int> owner(int value) => _is.ColumnValue(
    table.owner,
    value,
  );

  _is.ColumnValue<int, int> series(int value) => _is.ColumnValue(
    table.series,
    value,
  );

  _is.ColumnValue<String, String> day(String value) => _is.ColumnValue(
    table.day,
    value,
  );

  _is.ColumnValue<String, String> status(String value) => _is.ColumnValue(
    table.status,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<String, String> reviewId(String? value) => _is.ColumnValue(
    table.reviewId,
    value,
  );

  _is.ColumnValue<int, int> minutes(int? value) => _is.ColumnValue(
    table.minutes,
    value,
  );

  _is.ColumnValue<int, int> awardedSeconds(int value) => _is.ColumnValue(
    table.awardedSeconds,
    value,
  );
}

class PlanOutcomeTable extends _is.Table<int?> {
  PlanOutcomeTable({super.tableRelation})
    : super(tableName: 'dt_plan_outcome') {
    updateTable = PlanOutcomeUpdateTable(this);
    owner = _is.ColumnInt(
      'owner',
      this,
    );
    series = _is.ColumnInt(
      'series',
      this,
    );
    day = _is.ColumnString(
      'day',
      this,
    );
    status = _is.ColumnString(
      'status',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    reviewId = _is.ColumnString(
      'reviewId',
      this,
    );
    minutes = _is.ColumnInt(
      'minutes',
      this,
    );
    awardedSeconds = _is.ColumnInt(
      'awardedSeconds',
      this,
      hasDefault: true,
    );
  }

  late final PlanOutcomeUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnInt series;

  late final _is.ColumnString day;

  late final _is.ColumnString status;

  late final _is.ColumnDateTime endedAt;

  late final _is.ColumnString reviewId;

  late final _is.ColumnInt minutes;

  late final _is.ColumnInt awardedSeconds;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    series,
    day,
    status,
    endedAt,
    reviewId,
    minutes,
    awardedSeconds,
  ];
}

class PlanOutcomeInclude extends _is.IncludeObject {
  PlanOutcomeInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PlanOutcome.t;
}

class PlanOutcomeIncludeList extends _is.IncludeList {
  PlanOutcomeIncludeList._({
    _is.WhereExpressionBuilder<PlanOutcomeTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PlanOutcome.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PlanOutcome.t;
}

class PlanOutcomeRepository {
  const PlanOutcomeRepository._();

  /// Returns a list of [PlanOutcome]s matching the given query parameters.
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
  Future<List<PlanOutcome>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanOutcomeTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PlanOutcome>(
      where: where?.call(PlanOutcome.t),
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [PlanOutcome] matching the given query parameters.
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
  Future<PlanOutcome?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanOutcomeTable>? where,
    int? offset,
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PlanOutcome>(
      where: where?.call(PlanOutcome.t),
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PlanOutcome] by its [id] or null if no such row exists.
  Future<PlanOutcome?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PlanOutcome>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PlanOutcome]s in the list and returns the inserted rows.
  ///
  /// The returned [PlanOutcome]s will have their `id` fields set.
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
  Future<List<PlanOutcome>> insert(
    _is.DatabaseSession session,
    List<PlanOutcome> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PlanOutcome>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PlanOutcome] and returns the inserted row.
  ///
  /// The returned [PlanOutcome] will have its `id` field set.
  Future<PlanOutcome> insertRow(
    _is.DatabaseSession session,
    PlanOutcome row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PlanOutcome>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PlanOutcome]s in the list and returns the resulting rows.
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
  /// The returned [PlanOutcome]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanOutcome>> upsert(
    _is.DatabaseSession session,
    List<PlanOutcome> rows, {
    required _is.ColumnSelections<PlanOutcomeTable> conflictColumns,
    _is.ColumnSelections<PlanOutcomeTable>? updateColumns,
    _is.WhereExpressionBuilder<PlanOutcomeTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PlanOutcome>(
      rows,
      conflictColumns: conflictColumns(PlanOutcome.t),
      updateColumns: updateColumns?.call(PlanOutcome.t),
      updateWhere: updateWhere?.call(PlanOutcome.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PlanOutcome] and returns the resulting row.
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
  /// The returned [PlanOutcome] will have its `id` field set.
  Future<PlanOutcome?> upsertRow(
    _is.DatabaseSession session,
    PlanOutcome row, {
    required _is.ColumnSelections<PlanOutcomeTable> conflictColumns,
    _is.ColumnSelections<PlanOutcomeTable>? updateColumns,
    _is.WhereExpressionBuilder<PlanOutcomeTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PlanOutcome>(
      row,
      conflictColumns: conflictColumns(PlanOutcome.t),
      updateColumns: updateColumns?.call(PlanOutcome.t),
      updateWhere: updateWhere?.call(PlanOutcome.t),
      transaction: transaction,
    );
  }

  /// Updates all [PlanOutcome]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanOutcome>> update(
    _is.DatabaseSession session,
    List<PlanOutcome> rows, {
    _is.ColumnSelections<PlanOutcomeTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PlanOutcome>(
      rows,
      columns: columns?.call(PlanOutcome.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PlanOutcome]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PlanOutcome> updateRow(
    _is.DatabaseSession session,
    PlanOutcome row, {
    _is.ColumnSelections<PlanOutcomeTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PlanOutcome>(
      row,
      columns: columns?.call(PlanOutcome.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PlanOutcome] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PlanOutcome?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PlanOutcomeUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PlanOutcome>(
      id,
      columnValues: columnValues(PlanOutcome.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PlanOutcome]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlanOutcome>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PlanOutcomeUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PlanOutcomeTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PlanOutcome>(
      columnValues: columnValues(PlanOutcome.t.updateTable),
      where: where(PlanOutcome.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PlanOutcome]s in the list and returns the deleted rows.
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
  Future<List<PlanOutcome>> delete(
    _is.DatabaseSession session,
    List<PlanOutcome> rows, {
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PlanOutcome>(
      rows,
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PlanOutcome].
  Future<PlanOutcome> deleteRow(
    _is.DatabaseSession session,
    PlanOutcome row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PlanOutcome>(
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
  Future<List<PlanOutcome>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlanOutcomeTable> where,
    _is.OrderByBuilder<PlanOutcomeTable>? orderBy,
    _is.OrderByListBuilder<PlanOutcomeTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PlanOutcome>(
      where: where(PlanOutcome.t),
      orderBy: orderBy?.call(PlanOutcome.t),
      orderByList: orderByList?.call(PlanOutcome.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlanOutcomeTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PlanOutcome>(
      where: where?.call(PlanOutcome.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PlanOutcome] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlanOutcomeTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PlanOutcome>(
      where: where(PlanOutcome.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
