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

abstract class Review implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Review._({
    this.id,
    required this.owner,
    required this.uid,
    required this.taskId,
    required this.kind,
    required this.createdAt,
    required this.day,
    required this.platform,
    required this.seconds,
    required this.reserved,
    required this.rewardSeconds,
    this.submittedTitle,
    this.submittedDescription,
    this.submittedQuestion,
    this.evidence,
    bool? hasImage,
    required this.status,
    required this.message,
    this.logPath,
    this.model,
    this.completedAt,
    this.lastRunAt,
    this.leaseHash,
    this.leaseUntil,
    this.deviceId,
  }) : hasImage = hasImage ?? false;

  factory Review({
    int? id,
    required int owner,
    required String uid,
    required String taskId,
    required String kind,
    required DateTime createdAt,
    required String day,
    required String platform,
    required int seconds,
    required int reserved,
    required int rewardSeconds,
    String? submittedTitle,
    String? submittedDescription,
    String? submittedQuestion,
    String? evidence,
    bool? hasImage,
    required String status,
    required String message,
    String? logPath,
    String? model,
    DateTime? completedAt,
    DateTime? lastRunAt,
    String? leaseHash,
    DateTime? leaseUntil,
    int? deviceId,
  }) = _ReviewImpl;

  factory Review.fromJson(Map<String, dynamic> jsonSerialization) {
    return Review(
      id: jsonSerialization['id'] as int?,
      owner: jsonSerialization['owner'] as int,
      uid: jsonSerialization['uid'] as String,
      taskId: jsonSerialization['taskId'] as String,
      kind: jsonSerialization['kind'] as String,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      day: jsonSerialization['day'] as String,
      platform: jsonSerialization['platform'] as String,
      seconds: jsonSerialization['seconds'] as int,
      reserved: jsonSerialization['reserved'] as int,
      rewardSeconds: jsonSerialization['rewardSeconds'] as int,
      submittedTitle: jsonSerialization['submittedTitle'] as String?,
      submittedDescription:
          jsonSerialization['submittedDescription'] as String?,
      submittedQuestion: jsonSerialization['submittedQuestion'] as String?,
      evidence: jsonSerialization['evidence'] as String?,
      hasImage: jsonSerialization['hasImage'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['hasImage']),
      status: jsonSerialization['status'] as String,
      message: jsonSerialization['message'] as String,
      logPath: jsonSerialization['logPath'] as String?,
      model: jsonSerialization['model'] as String?,
      completedAt: jsonSerialization['completedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['completedAt'],
            ),
      lastRunAt: jsonSerialization['lastRunAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastRunAt']),
      leaseHash: jsonSerialization['leaseHash'] as String?,
      leaseUntil: jsonSerialization['leaseUntil'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['leaseUntil']),
      deviceId: jsonSerialization['deviceId'] as int?,
    );
  }

  static final t = ReviewTable();

  static const db = ReviewRepository._();

  @override
  int? id;

  int owner;

  String uid;

  String taskId;

  String kind;

  DateTime createdAt;

  String day;

  String platform;

  int seconds;

  int reserved;

  int rewardSeconds;

  String? submittedTitle;

  String? submittedDescription;

  String? submittedQuestion;

  String? evidence;

  bool hasImage;

  String status;

  String message;

  String? logPath;

  String? model;

  DateTime? completedAt;

  DateTime? lastRunAt;

  String? leaseHash;

  DateTime? leaseUntil;

  int? deviceId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Review]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Review copyWith({
    int? id,
    int? owner,
    String? uid,
    String? taskId,
    String? kind,
    DateTime? createdAt,
    String? day,
    String? platform,
    int? seconds,
    int? reserved,
    int? rewardSeconds,
    String? submittedTitle,
    String? submittedDescription,
    String? submittedQuestion,
    String? evidence,
    bool? hasImage,
    String? status,
    String? message,
    String? logPath,
    String? model,
    DateTime? completedAt,
    DateTime? lastRunAt,
    String? leaseHash,
    DateTime? leaseUntil,
    int? deviceId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Review',
      if (id != null) 'id': id,
      'owner': owner,
      'uid': uid,
      'taskId': taskId,
      'kind': kind,
      'createdAt': createdAt.toJson(),
      'day': day,
      'platform': platform,
      'seconds': seconds,
      'reserved': reserved,
      'rewardSeconds': rewardSeconds,
      if (submittedTitle != null) 'submittedTitle': submittedTitle,
      if (submittedDescription != null)
        'submittedDescription': submittedDescription,
      if (submittedQuestion != null) 'submittedQuestion': submittedQuestion,
      if (evidence != null) 'evidence': evidence,
      'hasImage': hasImage,
      'status': status,
      'message': message,
      if (logPath != null) 'logPath': logPath,
      if (model != null) 'model': model,
      if (completedAt != null) 'completedAt': completedAt?.toJson(),
      if (lastRunAt != null) 'lastRunAt': lastRunAt?.toJson(),
      if (leaseHash != null) 'leaseHash': leaseHash,
      if (leaseUntil != null) 'leaseUntil': leaseUntil?.toJson(),
      if (deviceId != null) 'deviceId': deviceId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewInclude include() {
    return ReviewInclude._();
  }

  static ReviewIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    ReviewInclude? include,
  }) {
    return ReviewIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewImpl extends Review {
  _ReviewImpl({
    int? id,
    required int owner,
    required String uid,
    required String taskId,
    required String kind,
    required DateTime createdAt,
    required String day,
    required String platform,
    required int seconds,
    required int reserved,
    required int rewardSeconds,
    String? submittedTitle,
    String? submittedDescription,
    String? submittedQuestion,
    String? evidence,
    bool? hasImage,
    required String status,
    required String message,
    String? logPath,
    String? model,
    DateTime? completedAt,
    DateTime? lastRunAt,
    String? leaseHash,
    DateTime? leaseUntil,
    int? deviceId,
  }) : super._(
         id: id,
         owner: owner,
         uid: uid,
         taskId: taskId,
         kind: kind,
         createdAt: createdAt,
         day: day,
         platform: platform,
         seconds: seconds,
         reserved: reserved,
         rewardSeconds: rewardSeconds,
         submittedTitle: submittedTitle,
         submittedDescription: submittedDescription,
         submittedQuestion: submittedQuestion,
         evidence: evidence,
         hasImage: hasImage,
         status: status,
         message: message,
         logPath: logPath,
         model: model,
         completedAt: completedAt,
         lastRunAt: lastRunAt,
         leaseHash: leaseHash,
         leaseUntil: leaseUntil,
         deviceId: deviceId,
       );

  /// Returns a shallow copy of this [Review]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Review copyWith({
    Object? id = _Undefined,
    int? owner,
    String? uid,
    String? taskId,
    String? kind,
    DateTime? createdAt,
    String? day,
    String? platform,
    int? seconds,
    int? reserved,
    int? rewardSeconds,
    Object? submittedTitle = _Undefined,
    Object? submittedDescription = _Undefined,
    Object? submittedQuestion = _Undefined,
    Object? evidence = _Undefined,
    bool? hasImage,
    String? status,
    String? message,
    Object? logPath = _Undefined,
    Object? model = _Undefined,
    Object? completedAt = _Undefined,
    Object? lastRunAt = _Undefined,
    Object? leaseHash = _Undefined,
    Object? leaseUntil = _Undefined,
    Object? deviceId = _Undefined,
  }) {
    return Review(
      id: id is int? ? id : this.id,
      owner: owner ?? this.owner,
      uid: uid ?? this.uid,
      taskId: taskId ?? this.taskId,
      kind: kind ?? this.kind,
      createdAt: createdAt ?? this.createdAt,
      day: day ?? this.day,
      platform: platform ?? this.platform,
      seconds: seconds ?? this.seconds,
      reserved: reserved ?? this.reserved,
      rewardSeconds: rewardSeconds ?? this.rewardSeconds,
      submittedTitle: submittedTitle is String?
          ? submittedTitle
          : this.submittedTitle,
      submittedDescription: submittedDescription is String?
          ? submittedDescription
          : this.submittedDescription,
      submittedQuestion: submittedQuestion is String?
          ? submittedQuestion
          : this.submittedQuestion,
      evidence: evidence is String? ? evidence : this.evidence,
      hasImage: hasImage ?? this.hasImage,
      status: status ?? this.status,
      message: message ?? this.message,
      logPath: logPath is String? ? logPath : this.logPath,
      model: model is String? ? model : this.model,
      completedAt: completedAt is DateTime? ? completedAt : this.completedAt,
      lastRunAt: lastRunAt is DateTime? ? lastRunAt : this.lastRunAt,
      leaseHash: leaseHash is String? ? leaseHash : this.leaseHash,
      leaseUntil: leaseUntil is DateTime? ? leaseUntil : this.leaseUntil,
      deviceId: deviceId is int? ? deviceId : this.deviceId,
    );
  }
}

class ReviewUpdateTable extends _is.UpdateTable<ReviewTable> {
  ReviewUpdateTable(super.table);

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

  _is.ColumnValue<String, String> kind(String value) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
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

  _is.ColumnValue<int, int> seconds(int value) => _is.ColumnValue(
    table.seconds,
    value,
  );

  _is.ColumnValue<int, int> reserved(int value) => _is.ColumnValue(
    table.reserved,
    value,
  );

  _is.ColumnValue<int, int> rewardSeconds(int value) => _is.ColumnValue(
    table.rewardSeconds,
    value,
  );

  _is.ColumnValue<String, String> submittedTitle(String? value) =>
      _is.ColumnValue(
        table.submittedTitle,
        value,
      );

  _is.ColumnValue<String, String> submittedDescription(String? value) =>
      _is.ColumnValue(
        table.submittedDescription,
        value,
      );

  _is.ColumnValue<String, String> submittedQuestion(String? value) =>
      _is.ColumnValue(
        table.submittedQuestion,
        value,
      );

  _is.ColumnValue<String, String> evidence(String? value) => _is.ColumnValue(
    table.evidence,
    value,
  );

  _is.ColumnValue<bool, bool> hasImage(bool value) => _is.ColumnValue(
    table.hasImage,
    value,
  );

  _is.ColumnValue<String, String> status(String value) => _is.ColumnValue(
    table.status,
    value,
  );

  _is.ColumnValue<String, String> message(String value) => _is.ColumnValue(
    table.message,
    value,
  );

  _is.ColumnValue<String, String> logPath(String? value) => _is.ColumnValue(
    table.logPath,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> completedAt(DateTime? value) =>
      _is.ColumnValue(
        table.completedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> lastRunAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastRunAt,
        value,
      );

  _is.ColumnValue<String, String> leaseHash(String? value) => _is.ColumnValue(
    table.leaseHash,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> leaseUntil(DateTime? value) =>
      _is.ColumnValue(
        table.leaseUntil,
        value,
      );

  _is.ColumnValue<int, int> deviceId(int? value) => _is.ColumnValue(
    table.deviceId,
    value,
  );
}

class ReviewTable extends _is.Table<int?> {
  ReviewTable({super.tableRelation}) : super(tableName: 'dt_review') {
    updateTable = ReviewUpdateTable(this);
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
    kind = _is.ColumnString(
      'kind',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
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
    seconds = _is.ColumnInt(
      'seconds',
      this,
    );
    reserved = _is.ColumnInt(
      'reserved',
      this,
    );
    rewardSeconds = _is.ColumnInt(
      'rewardSeconds',
      this,
    );
    submittedTitle = _is.ColumnString(
      'submittedTitle',
      this,
    );
    submittedDescription = _is.ColumnString(
      'submittedDescription',
      this,
    );
    submittedQuestion = _is.ColumnString(
      'submittedQuestion',
      this,
    );
    evidence = _is.ColumnString(
      'evidence',
      this,
    );
    hasImage = _is.ColumnBool(
      'hasImage',
      this,
      hasDefault: true,
    );
    status = _is.ColumnString(
      'status',
      this,
    );
    message = _is.ColumnString(
      'message',
      this,
    );
    logPath = _is.ColumnString(
      'logPath',
      this,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    completedAt = _is.ColumnDateTime(
      'completedAt',
      this,
    );
    lastRunAt = _is.ColumnDateTime(
      'lastRunAt',
      this,
    );
    leaseHash = _is.ColumnString(
      'leaseHash',
      this,
    );
    leaseUntil = _is.ColumnDateTime(
      'leaseUntil',
      this,
    );
    deviceId = _is.ColumnInt(
      'deviceId',
      this,
    );
  }

  late final ReviewUpdateTable updateTable;

  late final _is.ColumnInt owner;

  late final _is.ColumnString uid;

  late final _is.ColumnString taskId;

  late final _is.ColumnString kind;

  late final _is.ColumnDateTime createdAt;

  late final _is.ColumnString day;

  late final _is.ColumnString platform;

  late final _is.ColumnInt seconds;

  late final _is.ColumnInt reserved;

  late final _is.ColumnInt rewardSeconds;

  late final _is.ColumnString submittedTitle;

  late final _is.ColumnString submittedDescription;

  late final _is.ColumnString submittedQuestion;

  late final _is.ColumnString evidence;

  late final _is.ColumnBool hasImage;

  late final _is.ColumnString status;

  late final _is.ColumnString message;

  late final _is.ColumnString logPath;

  late final _is.ColumnString model;

  late final _is.ColumnDateTime completedAt;

  late final _is.ColumnDateTime lastRunAt;

  late final _is.ColumnString leaseHash;

  late final _is.ColumnDateTime leaseUntil;

  late final _is.ColumnInt deviceId;

  @override
  List<_is.Column> get columns => [
    id,
    owner,
    uid,
    taskId,
    kind,
    createdAt,
    day,
    platform,
    seconds,
    reserved,
    rewardSeconds,
    submittedTitle,
    submittedDescription,
    submittedQuestion,
    evidence,
    hasImage,
    status,
    message,
    logPath,
    model,
    completedAt,
    lastRunAt,
    leaseHash,
    leaseUntil,
    deviceId,
  ];
}

class ReviewInclude extends _is.IncludeObject {
  ReviewInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Review.t;
}

class ReviewIncludeList extends _is.IncludeList {
  ReviewIncludeList._({
    _is.WhereExpressionBuilder<ReviewTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Review.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Review.t;
}

class ReviewRepository {
  const ReviewRepository._();

  /// Returns a list of [Review]s matching the given query parameters.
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
  Future<List<Review>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Review>(
      where: where?.call(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Returns the first matching [Review] matching the given query parameters.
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
  Future<Review?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Review>(
      where: where?.call(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Review] by its [id] or null if no such row exists.
  Future<Review?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Review>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Review]s in the list and returns the inserted rows.
  ///
  /// The returned [Review]s will have their `id` fields set.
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
  Future<List<Review>> insert(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Review>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Review] and returns the inserted row.
  ///
  /// The returned [Review] will have its `id` field set.
  Future<Review> insertRow(
    _is.DatabaseSession session,
    Review row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Review>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Review]s in the list and returns the resulting rows.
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
  /// The returned [Review]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> upsert(
    _is.DatabaseSession session,
    List<Review> rows, {
    required _is.ColumnSelections<ReviewTable> conflictColumns,
    _is.ColumnSelections<ReviewTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Review>(
      rows,
      conflictColumns: conflictColumns(Review.t),
      updateColumns: updateColumns?.call(Review.t),
      updateWhere: updateWhere?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Review] and returns the resulting row.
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
  /// The returned [Review] will have its `id` field set.
  Future<Review?> upsertRow(
    _is.DatabaseSession session,
    Review row, {
    required _is.ColumnSelections<ReviewTable> conflictColumns,
    _is.ColumnSelections<ReviewTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Review>(
      row,
      conflictColumns: conflictColumns(Review.t),
      updateColumns: updateColumns?.call(Review.t),
      updateWhere: updateWhere?.call(Review.t),
      transaction: transaction,
    );
  }

  /// Updates all [Review]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> update(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.ColumnSelections<ReviewTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Review>(
      rows,
      columns: columns?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Review]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Review> updateRow(
    _is.DatabaseSession session,
    Review row, {
    _is.ColumnSelections<ReviewTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Review>(
      row,
      columns: columns?.call(Review.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Review] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Review?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Review>(
      id,
      columnValues: columnValues(Review.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Review]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Review>(
      columnValues: columnValues(Review.t.updateTable),
      where: where(Review.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Review]s in the list and returns the deleted rows.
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
  Future<List<Review>> delete(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Review>(
      rows,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Review].
  Future<Review> deleteRow(
    _is.DatabaseSession session,
    Review row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Review>(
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
  Future<List<Review>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewTable> where,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Review>(
      where: where(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Review>(
      where: where?.call(Review.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Review] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Review>(
      where: where(Review.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
