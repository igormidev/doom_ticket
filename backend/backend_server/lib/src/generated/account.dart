/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_null_comparison

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:backend_server/src/generated/protocol.dart' as _ij04tvhs;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;

abstract class Account
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Account._({
    this.id,
    required this.authUserId,
    this.authUser,
    required this.email,
    required this.apiId,
    this.agentKey,
    required this.timezone,
    this.desktopAt,
    this.bonusDay,
    int? bonusPrevious,
    int? bonusEarned,
    this.game,
  }) : bonusPrevious = bonusPrevious ?? 0,
       bonusEarned = bonusEarned ?? 0;

  factory Account({
    int? id,
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
    required String email,
    required String apiId,
    String? agentKey,
    required String timezone,
    DateTime? desktopAt,
    String? bonusDay,
    int? bonusPrevious,
    int? bonusEarned,
    String? game,
  }) = _AccountImpl;

  factory Account.fromJson(Map<String, dynamic> jsonSerialization) {
    return Account(
      id: jsonSerialization['id'] as int?,
      authUserId: _is.UuidValueJsonExtension.fromJson(
        jsonSerialization['authUserId'],
      ),
      authUser: jsonSerialization['authUser'] == null
          ? null
          : _ij04tvhs.Protocol().deserialize<_iacs.AuthUser>(
              jsonSerialization['authUser'],
            ),
      email: jsonSerialization['email'] as String,
      apiId: jsonSerialization['apiId'] as String,
      agentKey: jsonSerialization['agentKey'] as String?,
      timezone: jsonSerialization['timezone'] as String,
      desktopAt: jsonSerialization['desktopAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['desktopAt']),
      bonusDay: jsonSerialization['bonusDay'] as String?,
      bonusPrevious: jsonSerialization['bonusPrevious'] as int?,
      bonusEarned: jsonSerialization['bonusEarned'] as int?,
      game: jsonSerialization['game'] as String?,
    );
  }

  static final t = AccountTable();

  static const db = AccountRepository._();

  @override
  int? id;

  _is.UuidValue authUserId;

  _iacs.AuthUser? authUser;

  String email;

  String apiId;

  String? agentKey;

  String timezone;

  DateTime? desktopAt;

  String? bonusDay;

  int bonusPrevious;

  int bonusEarned;

  String? game;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Account]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Account copyWith({
    int? id,
    _is.UuidValue? authUserId,
    _iacs.AuthUser? authUser,
    String? email,
    String? apiId,
    String? agentKey,
    String? timezone,
    DateTime? desktopAt,
    String? bonusDay,
    int? bonusPrevious,
    int? bonusEarned,
    String? game,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Account',
      if (id != null) 'id': id,
      'authUserId': authUserId.toJson(),
      if (authUser != null) 'authUser': authUser?.toJson(),
      'email': email,
      'apiId': apiId,
      if (agentKey != null) 'agentKey': agentKey,
      'timezone': timezone,
      if (desktopAt != null) 'desktopAt': desktopAt?.toJson(),
      if (bonusDay != null) 'bonusDay': bonusDay,
      'bonusPrevious': bonusPrevious,
      'bonusEarned': bonusEarned,
      if (game != null) 'game': game,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AccountInclude include({_iacs.AuthUserInclude? authUser}) {
    return AccountInclude._(authUser: authUser);
  }

  static AccountIncludeList includeList({
    _is.WhereExpressionBuilder<AccountTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    AccountInclude? include,
  }) {
    return AccountIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccountImpl extends Account {
  _AccountImpl({
    int? id,
    required _is.UuidValue authUserId,
    _iacs.AuthUser? authUser,
    required String email,
    required String apiId,
    String? agentKey,
    required String timezone,
    DateTime? desktopAt,
    String? bonusDay,
    int? bonusPrevious,
    int? bonusEarned,
    String? game,
  }) : super._(
         id: id,
         authUserId: authUserId,
         authUser: authUser,
         email: email,
         apiId: apiId,
         agentKey: agentKey,
         timezone: timezone,
         desktopAt: desktopAt,
         bonusDay: bonusDay,
         bonusPrevious: bonusPrevious,
         bonusEarned: bonusEarned,
         game: game,
       );

  /// Returns a shallow copy of this [Account]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Account copyWith({
    Object? id = _Undefined,
    _is.UuidValue? authUserId,
    Object? authUser = _Undefined,
    String? email,
    String? apiId,
    Object? agentKey = _Undefined,
    String? timezone,
    Object? desktopAt = _Undefined,
    Object? bonusDay = _Undefined,
    int? bonusPrevious,
    int? bonusEarned,
    Object? game = _Undefined,
  }) {
    return Account(
      id: id is int? ? id : this.id,
      authUserId: authUserId ?? this.authUserId,
      authUser: authUser is _iacs.AuthUser?
          ? authUser
          : this.authUser?.copyWith(),
      email: email ?? this.email,
      apiId: apiId ?? this.apiId,
      agentKey: agentKey is String? ? agentKey : this.agentKey,
      timezone: timezone ?? this.timezone,
      desktopAt: desktopAt is DateTime? ? desktopAt : this.desktopAt,
      bonusDay: bonusDay is String? ? bonusDay : this.bonusDay,
      bonusPrevious: bonusPrevious ?? this.bonusPrevious,
      bonusEarned: bonusEarned ?? this.bonusEarned,
      game: game is String? ? game : this.game,
    );
  }
}

class AccountUpdateTable extends _is.UpdateTable<AccountTable> {
  AccountUpdateTable(super.table);

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> authUserId(
    _is.UuidValue value,
  ) => _is.ColumnValue(
    table.authUserId,
    value,
  );

  _is.ColumnValue<String, String> email(String value) => _is.ColumnValue(
    table.email,
    value,
  );

  _is.ColumnValue<String, String> apiId(String value) => _is.ColumnValue(
    table.apiId,
    value,
  );

  _is.ColumnValue<String, String> agentKey(String? value) => _is.ColumnValue(
    table.agentKey,
    value,
  );

  _is.ColumnValue<String, String> timezone(String value) => _is.ColumnValue(
    table.timezone,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> desktopAt(DateTime? value) =>
      _is.ColumnValue(
        table.desktopAt,
        value,
      );

  _is.ColumnValue<String, String> bonusDay(String? value) => _is.ColumnValue(
    table.bonusDay,
    value,
  );

  _is.ColumnValue<int, int> bonusPrevious(int value) => _is.ColumnValue(
    table.bonusPrevious,
    value,
  );

  _is.ColumnValue<int, int> bonusEarned(int value) => _is.ColumnValue(
    table.bonusEarned,
    value,
  );

  _is.ColumnValue<String, String> game(String? value) => _is.ColumnValue(
    table.game,
    value,
  );
}

class AccountTable extends _is.Table<int?> {
  AccountTable({super.tableRelation}) : super(tableName: 'dt_account') {
    updateTable = AccountUpdateTable(this);
    authUserId = _is.ColumnUuid(
      'authUserId',
      this,
    );
    email = _is.ColumnString(
      'email',
      this,
    );
    apiId = _is.ColumnString(
      'apiId',
      this,
    );
    agentKey = _is.ColumnString(
      'agentKey',
      this,
    );
    timezone = _is.ColumnString(
      'timezone',
      this,
    );
    desktopAt = _is.ColumnDateTime(
      'desktopAt',
      this,
    );
    bonusDay = _is.ColumnString(
      'bonusDay',
      this,
    );
    bonusPrevious = _is.ColumnInt(
      'bonusPrevious',
      this,
      hasDefault: true,
    );
    bonusEarned = _is.ColumnInt(
      'bonusEarned',
      this,
      hasDefault: true,
    );
    game = _is.ColumnString(
      'game',
      this,
    );
  }

  late final AccountUpdateTable updateTable;

  late final _is.ColumnUuid authUserId;

  _iacs.AuthUserTable? _authUser;

  late final _is.ColumnString email;

  late final _is.ColumnString apiId;

  late final _is.ColumnString agentKey;

  late final _is.ColumnString timezone;

  late final _is.ColumnDateTime desktopAt;

  late final _is.ColumnString bonusDay;

  late final _is.ColumnInt bonusPrevious;

  late final _is.ColumnInt bonusEarned;

  late final _is.ColumnString game;

  _iacs.AuthUserTable get authUser {
    if (_authUser != null) return _authUser!;
    _authUser = _is.createRelationTable(
      relationFieldName: 'authUser',
      field: Account.t.authUserId,
      foreignField: _iacs.AuthUser.t.id,
      tableRelation: tableRelation,
      createTable: (foreignTableRelation) =>
          _iacs.AuthUserTable(tableRelation: foreignTableRelation),
    );
    return _authUser!;
  }

  @override
  List<_is.Column> get columns => [
    id,
    authUserId,
    email,
    apiId,
    agentKey,
    timezone,
    desktopAt,
    bonusDay,
    bonusPrevious,
    bonusEarned,
    game,
  ];

  @override
  _is.Table? getRelationTable(String relationField) {
    if (relationField == 'authUser') {
      return authUser;
    }
    return null;
  }
}

class AccountInclude extends _is.IncludeObject {
  AccountInclude._({_iacs.AuthUserInclude? authUser}) {
    _authUser = authUser;
  }

  _iacs.AuthUserInclude? _authUser;

  @override
  Map<String, _is.Include?> get includes => {'authUser': _authUser};

  @override
  _is.Table<int?> get table => Account.t;
}

class AccountIncludeList extends _is.IncludeList {
  AccountIncludeList._({
    _is.WhereExpressionBuilder<AccountTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Account.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Account.t;
}

class AccountRepository {
  const AccountRepository._();

  final attachRow = const AccountAttachRowRepository._();

  /// Returns a list of [Account]s matching the given query parameters.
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
  Future<List<Account>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    _is.Transaction? transaction,
    AccountInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Account>(
      where: where?.call(Account.t),
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [Account] matching the given query parameters.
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
  Future<Account?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountTable>? where,
    int? offset,
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    _is.Transaction? transaction,
    AccountInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Account>(
      where: where?.call(Account.t),
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      offset: offset,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Account] by its [id] or null if no such row exists.
  Future<Account?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    AccountInclude? include,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Account>(
      id,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Account]s in the list and returns the inserted rows.
  ///
  /// The returned [Account]s will have their `id` fields set.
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
  Future<List<Account>> insert(
    _is.DatabaseSession session,
    List<Account> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Account>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Account] and returns the inserted row.
  ///
  /// The returned [Account] will have its `id` field set.
  Future<Account> insertRow(
    _is.DatabaseSession session,
    Account row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Account>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Account]s in the list and returns the resulting rows.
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
  /// The returned [Account]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Account>> upsert(
    _is.DatabaseSession session,
    List<Account> rows, {
    required _is.ColumnSelections<AccountTable> conflictColumns,
    _is.ColumnSelections<AccountTable>? updateColumns,
    _is.WhereExpressionBuilder<AccountTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Account>(
      rows,
      conflictColumns: conflictColumns(Account.t),
      updateColumns: updateColumns?.call(Account.t),
      updateWhere: updateWhere?.call(Account.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Account] and returns the resulting row.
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
  /// The returned [Account] will have its `id` field set.
  Future<Account?> upsertRow(
    _is.DatabaseSession session,
    Account row, {
    required _is.ColumnSelections<AccountTable> conflictColumns,
    _is.ColumnSelections<AccountTable>? updateColumns,
    _is.WhereExpressionBuilder<AccountTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Account>(
      row,
      conflictColumns: conflictColumns(Account.t),
      updateColumns: updateColumns?.call(Account.t),
      updateWhere: updateWhere?.call(Account.t),
      transaction: transaction,
    );
  }

  /// Updates all [Account]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Account>> update(
    _is.DatabaseSession session,
    List<Account> rows, {
    _is.ColumnSelections<AccountTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Account>(
      rows,
      columns: columns?.call(Account.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Account]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Account> updateRow(
    _is.DatabaseSession session,
    Account row, {
    _is.ColumnSelections<AccountTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Account>(
      row,
      columns: columns?.call(Account.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Account] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Account?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AccountUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Account>(
      id,
      columnValues: columnValues(Account.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Account]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Account>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AccountUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<AccountTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Account>(
      columnValues: columnValues(Account.t.updateTable),
      where: where(Account.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Account]s in the list and returns the deleted rows.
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
  Future<List<Account>> delete(
    _is.DatabaseSession session,
    List<Account> rows, {
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Account>(
      rows,
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Account].
  Future<Account> deleteRow(
    _is.DatabaseSession session,
    Account row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Account>(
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
  Future<List<Account>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccountTable> where,
    _is.OrderByBuilder<AccountTable>? orderBy,
    _is.OrderByListBuilder<AccountTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Account>(
      where: where(Account.t),
      orderBy: orderBy?.call(Account.t),
      orderByList: orderByList?.call(Account.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccountTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Account>(
      where: where?.call(Account.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Account] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccountTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Account>(
      where: where(Account.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}

class AccountAttachRowRepository {
  const AccountAttachRowRepository._();

  /// Creates a relation between the given [Account] and [AuthUser]
  /// by setting the [Account]'s foreign key `authUserId` to refer to the [AuthUser].
  Future<void> authUser(
    _is.DatabaseSession session,
    Account account,
    _iacs.AuthUser authUser, {
    _is.Transaction? transaction,
  }) async {
    if (account.id == null) {
      throw ArgumentError.notNull('account.id');
    }
    if (authUser.id == null) {
      throw ArgumentError.notNull('authUser.id');
    }

    var $account = account.copyWith(authUserId: authUser.id);
    await session.db.updateRow<Account>(
      $account,
      columns: [Account.t.authUserId],
      transaction: transaction,
    );
  }
}
