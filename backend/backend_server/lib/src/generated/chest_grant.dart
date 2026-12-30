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

abstract class ChestGrant
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChestGrant._({
    this.id,
    required this.owner,
    required this.key,
    required this.source,
    required this.target,
    this.habitId,
    this.day,
    this.openedAt,
    this.item,
    this.missions,
  });

  factory ChestGrant({
    int? id,
    required int owner,
    required String key,
    required String source,
    required int target,
    String? habitId,
    String? day,
    DateTime? openedAt,
    String? item,
    String? missions,
  }) = _ChestGrantImpl;

  factory ChestGrant.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChestGrant(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      key: jsonSerialization['key'] as String,
      source: jsonSerialization['source'] as String,
      target: jsonSerialization['target'] as int,
      habitId: jsonSerialization['habitId'] as String?,
      day: jsonSerialization['day'] as String?,
      openedAt: jsonSerialization['openedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['openedAt']),
      item: jsonSerialization['item'] as String?,
      missions: jsonSerialization['missions'] as String?,
    );
  }

  static final t = ChestGrantTable();

  static const db = ChestGrantRepository._();

  @override
  int? id;

  int owner;

  String key;

  String source;

  int target;

  String? habitId;

  String? day;

  DateTime? openedAt;

  String? item;

  String? missions;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChestGrant]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChestGrant copyWith({
    int? id,
    int? owner,
    String? key,
    String? source,
    int? target,
    String? habitId,
    String? day,
    DateTime? openedAt,
    String? item,
    String? missions,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChestGrant',
      if (id != null) 'id': id,
      'owner': owner,
      'key': key,
      'source': source,
      'target': target,
      if (habitId != null) 'habitId': habitId,
      if (day != null) 'day': day,
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      if (item != null) 'item': item,
      if (missions != null) 'missions': missions,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChestGrantInclude include() {
    return ChestGrantInclude._();
  }

  static ChestGrantIncludeList includeList({
    _is.WhereExpressionBuilder<ChestGrantTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    ChestGrantInclude? include,
  }) {
    return ChestGrantIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChestGrantImpl extends ChestGrant {
  _ChestGrantImpl({
    int? id,
    required int owner,
    required String key,
    required String source,
    required int target,
    String? habitId,
    String? day,
    DateTime? openedAt,
    String? item,
    String? missions,
  }) : super._(
         id: id,
         owner: owner,
         key: key,
         source: source,
         target: target,
         habitId: habitId,
         day: day,
         openedAt: openedAt,
         item: item,
         missions: missions,
       );

  /// Returns a shallow copy of this [ChestGrant]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChestGrant copyWith({
    Object? id = _Undefined,
    int? owner,
    String? key,
    String? source,
    int? target,
    Object? habitId = _Undefined,
    Object? day = _Undefined,
    Object? openedAt = _Undefined,
    Object? item = _Undefined,
    Object? missions = _Undefined,
  }) {
    return ChestGrant(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      key: key ?? this.key,
      source: source ?? this.source,
      target: target ?? this.target,
      habitId: habitId is String? ? habitId : this.habitId,
      day: day is String? ? day : this.day,
      openedAt: openedAt is DateTime? ? openedAt : this.openedAt,
      item: item is String? ? item : this.item,
      missions: missions is String? ? missions : this.missions,
    );
  }
}

class ChestGrantUpdateTable extends _is.UpdateTable<ChestGrantTable> {
  ChestGrantUpdateTable(super.table);

  _is.ColumnValue<int, int> owner(int value) => _is.ColumnValue(
    table.owner,
    value,
  );

  _is.ColumnValue<String, String> key(String value) => _is.ColumnValue(
    table.key,
    value,
  );

  _is.ColumnValue<String, String> source(String value) => _is.ColumnValue(
    table.source,
    value,
  );

  _is.ColumnValue<int, int> target(int value) => _is.ColumnValue(
    table.target,
    value,
  );

  _is.ColumnValue<String, String> habitId(String? value) => _is.ColumnValue(
    table.habitId,
    value,
  );

  _is.ColumnValue<String, String> day(String? value) => _is.ColumnValue(
    table.day,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime? value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<String, String> item(String? value) => _is.ColumnValue(
    table.item,
    value,
  );

  _is.ColumnValue<String, String> missions(String? value) => _is.ColumnValue(
    table.missions,
    value,
  );
}

class ChestGrantTable extends _is.Table<int?> {
  ChestGrantTable({super.tableRelation}) : super(tableName: 'dt_chest_grant') {
    updateTable = ChestGrantUpdateTable(this);
    owner = _is.ColumnInt(
      'owner',
      this,
    );
    key = _is.ColumnString(
      'key',
      this,
    );
    source = _is.ColumnString(
      'source',
      this,
    );
    target = _is.ColumnInt(
      'target',
      this,
    );
    habitId = _is.ColumnString(
      'habitId',
      this,
    );
    day = _is.ColumnString(
      'day',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    item = _is.ColumnString(
      'item',
      this,
    );
    missions = _is.ColumnString(
      'missions',
      this,
    );
  }

  late final ChestGrantUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnString key;

  late final _is.ColumnString source;

  late final _is.ColumnInt target;

  late final _is.ColumnString habitId;

  late final _is.ColumnString day;

  late final _is.ColumnDateTime openedAt;

  late final _is.ColumnString item;

  late final _is.ColumnString missions;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    key,
    source,
    target,
    habitId,
    day,
    openedAt,
    item,
    missions,
  ];
}

class ChestGrantInclude extends _is.IncludeObject {
  ChestGrantInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChestGrant.t;
}

class ChestGrantIncludeList extends _is.IncludeList {
  ChestGrantIncludeList._({
    _is.WhereExpressionBuilder<ChestGrantTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChestGrant.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChestGrant.t;
}

class ChestGrantRepository {
  const ChestGrantRepository._();

  /// Returns a list of [ChestGrant]s matching the given query parameters.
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
  Future<List<ChestGrant>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChestGrantTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChestGrant>(
      where: where?.call(ChestGrant.t),
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [ChestGrant] matching the given query parameters.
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
  Future<ChestGrant?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChestGrantTable>? where,
    int? offset,
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChestGrant>(
      where: where?.call(ChestGrant.t),
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChestGrant] by its [id] or null if no such row exists.
  Future<ChestGrant?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChestGrant>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChestGrant]s in the list and returns the inserted rows.
  ///
  /// The returned [ChestGrant]s will have their `id` fields set.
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
  Future<List<ChestGrant>> insert(
    _is.DatabaseSession session,
    List<ChestGrant> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChestGrant>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChestGrant] and returns the inserted row.
  ///
  /// The returned [ChestGrant] will have its `id` field set.
  Future<ChestGrant> insertRow(
    _is.DatabaseSession session,
    ChestGrant row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChestGrant>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChestGrant]s in the list and returns the resulting rows.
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
  /// The returned [ChestGrant]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChestGrant>> upsert(
    _is.DatabaseSession session,
    List<ChestGrant> rows, {
    required _is.ColumnSelections<ChestGrantTable> conflictColumns,
    _is.ColumnSelections<ChestGrantTable>? updateColumns,
    _is.WhereExpressionBuilder<ChestGrantTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChestGrant>(
      rows,
      conflictColumns: conflictColumns(ChestGrant.t),
      updateColumns: updateColumns?.call(ChestGrant.t),
      updateWhere: updateWhere?.call(ChestGrant.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChestGrant] and returns the resulting row.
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
  /// The returned [ChestGrant] will have its `id` field set.
  Future<ChestGrant?> upsertRow(
    _is.DatabaseSession session,
    ChestGrant row, {
    required _is.ColumnSelections<ChestGrantTable> conflictColumns,
    _is.ColumnSelections<ChestGrantTable>? updateColumns,
    _is.WhereExpressionBuilder<ChestGrantTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChestGrant>(
      row,
      conflictColumns: conflictColumns(ChestGrant.t),
      updateColumns: updateColumns?.call(ChestGrant.t),
      updateWhere: updateWhere?.call(ChestGrant.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChestGrant]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChestGrant>> update(
    _is.DatabaseSession session,
    List<ChestGrant> rows, {
    _is.ColumnSelections<ChestGrantTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChestGrant>(
      rows,
      columns: columns?.call(ChestGrant.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChestGrant]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChestGrant> updateRow(
    _is.DatabaseSession session,
    ChestGrant row, {
    _is.ColumnSelections<ChestGrantTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChestGrant>(
      row,
      columns: columns?.call(ChestGrant.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChestGrant] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChestGrant?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChestGrantUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChestGrant>(
      id,
      columnValues: columnValues(ChestGrant.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChestGrant]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChestGrant>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChestGrantUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChestGrantTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChestGrant>(
      columnValues: columnValues(ChestGrant.t.updateTable),
      where: where(ChestGrant.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChestGrant]s in the list and returns the deleted rows.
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
  Future<List<ChestGrant>> delete(
    _is.DatabaseSession session,
    List<ChestGrant> rows, {
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChestGrant>(
      rows,
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChestGrant].
  Future<ChestGrant> deleteRow(
    _is.DatabaseSession session,
    ChestGrant row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChestGrant>(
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
  Future<List<ChestGrant>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChestGrantTable> where,
    _is.OrderByBuilder<ChestGrantTable>? orderBy,
    _is.OrderByListBuilder<ChestGrantTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChestGrant>(
      where: where(ChestGrant.t),
      orderBy: orderBy?.call(ChestGrant.t),
      orderByList: orderByList?.call(ChestGrant.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChestGrantTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChestGrant>(
      where: where?.call(ChestGrant.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChestGrant] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChestGrantTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChestGrant>(
      where: where(ChestGrant.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
