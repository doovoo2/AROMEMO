// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'diary_database.dart';

// ignore_for_file: type=lint
class $LogRowsTable extends LogRows with TableInfo<$LogRowsTable, LogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LogRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _perfumeIdMeta = const VerificationMeta('perfumeId');
  @override
  late final GeneratedColumn<String> perfumeId = GeneratedColumn<String>(
    'perfume_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sprayedAtMeta = const VerificationMeta('sprayedAt');
  @override
  late final GeneratedColumn<int> sprayedAt = GeneratedColumn<int>(
    'sprayed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _photoFileMeta = const VerificationMeta('photoFile');
  @override
  late final GeneratedColumn<String> photoFile = GeneratedColumn<String>(
    'photo_file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, perfumeId, sprayedAt, body, photoFile];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'log_rows';
  @override
  VerificationContext validateIntegrity(Insertable<LogRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('perfume_id')) {
      context.handle(
        _perfumeIdMeta,
        perfumeId.isAcceptableOrUnknown(data['perfume_id']!, _perfumeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_perfumeIdMeta);
    }
    if (data.containsKey('sprayed_at')) {
      context.handle(
        _sprayedAtMeta,
        sprayedAt.isAcceptableOrUnknown(data['sprayed_at']!, _sprayedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_sprayedAtMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('photo_file')) {
      context.handle(
        _photoFileMeta,
        photoFile.isAcceptableOrUnknown(data['photo_file']!, _photoFileMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LogRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      perfumeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}perfume_id'],
      )!,
      sprayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sprayed_at'],
      )!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      photoFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_file'],
      ),
    );
  }

  @override
  $LogRowsTable createAlias(String alias) {
    return $LogRowsTable(attachedDatabase, alias);
  }
}

class LogRow extends DataClass implements Insertable<LogRow> {
  final String id;
  final String perfumeId;

  /// 뿌린 시각(1970년부터의 밀리초).
  final int sprayedAt;
  final String body;
  final String? photoFile;
  const LogRow({
    required this.id,
    required this.perfumeId,
    required this.sprayedAt,
    required this.body,
    this.photoFile,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['perfume_id'] = Variable<String>(perfumeId);
    map['sprayed_at'] = Variable<int>(sprayedAt);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || photoFile != null) {
      map['photo_file'] = Variable<String>(photoFile);
    }
    return map;
  }

  LogRowsCompanion toCompanion(bool nullToAbsent) {
    return LogRowsCompanion(
      id: Value(id),
      perfumeId: Value(perfumeId),
      sprayedAt: Value(sprayedAt),
      body: Value(body),
      photoFile: photoFile == null && nullToAbsent ? const Value.absent() : Value(photoFile),
    );
  }

  factory LogRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LogRow(
      id: serializer.fromJson<String>(json['id']),
      perfumeId: serializer.fromJson<String>(json['perfumeId']),
      sprayedAt: serializer.fromJson<int>(json['sprayedAt']),
      body: serializer.fromJson<String>(json['body']),
      photoFile: serializer.fromJson<String?>(json['photoFile']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'perfumeId': serializer.toJson<String>(perfumeId),
      'sprayedAt': serializer.toJson<int>(sprayedAt),
      'body': serializer.toJson<String>(body),
      'photoFile': serializer.toJson<String?>(photoFile),
    };
  }

  LogRow copyWith({
    String? id,
    String? perfumeId,
    int? sprayedAt,
    String? body,
    Value<String?> photoFile = const Value.absent(),
  }) => LogRow(
    id: id ?? this.id,
    perfumeId: perfumeId ?? this.perfumeId,
    sprayedAt: sprayedAt ?? this.sprayedAt,
    body: body ?? this.body,
    photoFile: photoFile.present ? photoFile.value : this.photoFile,
  );
  LogRow copyWithCompanion(LogRowsCompanion data) {
    return LogRow(
      id: data.id.present ? data.id.value : this.id,
      perfumeId: data.perfumeId.present ? data.perfumeId.value : this.perfumeId,
      sprayedAt: data.sprayedAt.present ? data.sprayedAt.value : this.sprayedAt,
      body: data.body.present ? data.body.value : this.body,
      photoFile: data.photoFile.present ? data.photoFile.value : this.photoFile,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LogRow(')
          ..write('id: $id, ')
          ..write('perfumeId: $perfumeId, ')
          ..write('sprayedAt: $sprayedAt, ')
          ..write('body: $body, ')
          ..write('photoFile: $photoFile')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, perfumeId, sprayedAt, body, photoFile);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LogRow &&
          other.id == this.id &&
          other.perfumeId == this.perfumeId &&
          other.sprayedAt == this.sprayedAt &&
          other.body == this.body &&
          other.photoFile == this.photoFile);
}

class LogRowsCompanion extends UpdateCompanion<LogRow> {
  final Value<String> id;
  final Value<String> perfumeId;
  final Value<int> sprayedAt;
  final Value<String> body;
  final Value<String?> photoFile;
  final Value<int> rowid;
  const LogRowsCompanion({
    this.id = const Value.absent(),
    this.perfumeId = const Value.absent(),
    this.sprayedAt = const Value.absent(),
    this.body = const Value.absent(),
    this.photoFile = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LogRowsCompanion.insert({
    required String id,
    required String perfumeId,
    required int sprayedAt,
    required String body,
    this.photoFile = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       perfumeId = Value(perfumeId),
       sprayedAt = Value(sprayedAt),
       body = Value(body);
  static Insertable<LogRow> custom({
    Expression<String>? id,
    Expression<String>? perfumeId,
    Expression<int>? sprayedAt,
    Expression<String>? body,
    Expression<String>? photoFile,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (perfumeId != null) 'perfume_id': perfumeId,
      if (sprayedAt != null) 'sprayed_at': sprayedAt,
      if (body != null) 'body': body,
      if (photoFile != null) 'photo_file': photoFile,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LogRowsCompanion copyWith({
    Value<String>? id,
    Value<String>? perfumeId,
    Value<int>? sprayedAt,
    Value<String>? body,
    Value<String?>? photoFile,
    Value<int>? rowid,
  }) {
    return LogRowsCompanion(
      id: id ?? this.id,
      perfumeId: perfumeId ?? this.perfumeId,
      sprayedAt: sprayedAt ?? this.sprayedAt,
      body: body ?? this.body,
      photoFile: photoFile ?? this.photoFile,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (perfumeId.present) {
      map['perfume_id'] = Variable<String>(perfumeId.value);
    }
    if (sprayedAt.present) {
      map['sprayed_at'] = Variable<int>(sprayedAt.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (photoFile.present) {
      map['photo_file'] = Variable<String>(photoFile.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LogRowsCompanion(')
          ..write('id: $id, ')
          ..write('perfumeId: $perfumeId, ')
          ..write('sprayedAt: $sprayedAt, ')
          ..write('body: $body, ')
          ..write('photoFile: $photoFile, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PerfumeRowsTable extends PerfumeRows with TableInfo<$PerfumeRowsTable, PerfumeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PerfumeRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, archived, position, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'perfume_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<PerfumeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    } else if (isInserting) {
      context.missing(_archivedMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, archived};
  @override
  PerfumeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PerfumeRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
    );
  }

  @override
  $PerfumeRowsTable createAlias(String alias) {
    return $PerfumeRowsTable(attachedDatabase, alias);
  }
}

class PerfumeRow extends DataClass implements Insertable<PerfumeRow> {
  final String id;
  final bool archived;
  final int position;
  final String body;
  const PerfumeRow({
    required this.id,
    required this.archived,
    required this.position,
    required this.body,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['archived'] = Variable<bool>(archived);
    map['position'] = Variable<int>(position);
    map['body'] = Variable<String>(body);
    return map;
  }

  PerfumeRowsCompanion toCompanion(bool nullToAbsent) {
    return PerfumeRowsCompanion(
      id: Value(id),
      archived: Value(archived),
      position: Value(position),
      body: Value(body),
    );
  }

  factory PerfumeRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PerfumeRow(
      id: serializer.fromJson<String>(json['id']),
      archived: serializer.fromJson<bool>(json['archived']),
      position: serializer.fromJson<int>(json['position']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'archived': serializer.toJson<bool>(archived),
      'position': serializer.toJson<int>(position),
      'body': serializer.toJson<String>(body),
    };
  }

  PerfumeRow copyWith({String? id, bool? archived, int? position, String? body}) => PerfumeRow(
    id: id ?? this.id,
    archived: archived ?? this.archived,
    position: position ?? this.position,
    body: body ?? this.body,
  );
  PerfumeRow copyWithCompanion(PerfumeRowsCompanion data) {
    return PerfumeRow(
      id: data.id.present ? data.id.value : this.id,
      archived: data.archived.present ? data.archived.value : this.archived,
      position: data.position.present ? data.position.value : this.position,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PerfumeRow(')
          ..write('id: $id, ')
          ..write('archived: $archived, ')
          ..write('position: $position, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, archived, position, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PerfumeRow &&
          other.id == this.id &&
          other.archived == this.archived &&
          other.position == this.position &&
          other.body == this.body);
}

class PerfumeRowsCompanion extends UpdateCompanion<PerfumeRow> {
  final Value<String> id;
  final Value<bool> archived;
  final Value<int> position;
  final Value<String> body;
  final Value<int> rowid;
  const PerfumeRowsCompanion({
    this.id = const Value.absent(),
    this.archived = const Value.absent(),
    this.position = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PerfumeRowsCompanion.insert({
    required String id,
    required bool archived,
    required int position,
    required String body,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       archived = Value(archived),
       position = Value(position),
       body = Value(body);
  static Insertable<PerfumeRow> custom({
    Expression<String>? id,
    Expression<bool>? archived,
    Expression<int>? position,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (archived != null) 'archived': archived,
      if (position != null) 'position': position,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PerfumeRowsCompanion copyWith({
    Value<String>? id,
    Value<bool>? archived,
    Value<int>? position,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return PerfumeRowsCompanion(
      id: id ?? this.id,
      archived: archived ?? this.archived,
      position: position ?? this.position,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PerfumeRowsCompanion(')
          ..write('id: $id, ')
          ..write('archived: $archived, ')
          ..write('position: $position, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ComboRowsTable extends ComboRows with TableInfo<$ComboRowsTable, ComboRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ComboRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, position, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'combo_rows';
  @override
  VerificationContext validateIntegrity(Insertable<ComboRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ComboRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ComboRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
    );
  }

  @override
  $ComboRowsTable createAlias(String alias) {
    return $ComboRowsTable(attachedDatabase, alias);
  }
}

class ComboRow extends DataClass implements Insertable<ComboRow> {
  final String id;
  final int position;
  final String body;
  const ComboRow({required this.id, required this.position, required this.body});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['position'] = Variable<int>(position);
    map['body'] = Variable<String>(body);
    return map;
  }

  ComboRowsCompanion toCompanion(bool nullToAbsent) {
    return ComboRowsCompanion(id: Value(id), position: Value(position), body: Value(body));
  }

  factory ComboRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ComboRow(
      id: serializer.fromJson<String>(json['id']),
      position: serializer.fromJson<int>(json['position']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'position': serializer.toJson<int>(position),
      'body': serializer.toJson<String>(body),
    };
  }

  ComboRow copyWith({String? id, int? position, String? body}) =>
      ComboRow(id: id ?? this.id, position: position ?? this.position, body: body ?? this.body);
  ComboRow copyWithCompanion(ComboRowsCompanion data) {
    return ComboRow(
      id: data.id.present ? data.id.value : this.id,
      position: data.position.present ? data.position.value : this.position,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ComboRow(')
          ..write('id: $id, ')
          ..write('position: $position, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, position, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ComboRow &&
          other.id == this.id &&
          other.position == this.position &&
          other.body == this.body);
}

class ComboRowsCompanion extends UpdateCompanion<ComboRow> {
  final Value<String> id;
  final Value<int> position;
  final Value<String> body;
  final Value<int> rowid;
  const ComboRowsCompanion({
    this.id = const Value.absent(),
    this.position = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ComboRowsCompanion.insert({
    required String id,
    required int position,
    required String body,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       position = Value(position),
       body = Value(body);
  static Insertable<ComboRow> custom({
    Expression<String>? id,
    Expression<int>? position,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (position != null) 'position': position,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ComboRowsCompanion copyWith({
    Value<String>? id,
    Value<int>? position,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return ComboRowsCompanion(
      id: id ?? this.id,
      position: position ?? this.position,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ComboRowsCompanion(')
          ..write('id: $id, ')
          ..write('position: $position, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionRowsTable extends CollectionRows
    with TableInfo<$CollectionRowsTable, CollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _perfumeIdMeta = const VerificationMeta('perfumeId');
  @override
  late final GeneratedColumn<String> perfumeId = GeneratedColumn<String>(
    'perfume_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta('position');
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [perfumeId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collection_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('perfume_id')) {
      context.handle(
        _perfumeIdMeta,
        perfumeId.isAcceptableOrUnknown(data['perfume_id']!, _perfumeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_perfumeIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {perfumeId};
  @override
  CollectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionRow(
      perfumeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}perfume_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $CollectionRowsTable createAlias(String alias) {
    return $CollectionRowsTable(attachedDatabase, alias);
  }
}

class CollectionRow extends DataClass implements Insertable<CollectionRow> {
  final String perfumeId;
  final int position;
  const CollectionRow({required this.perfumeId, required this.position});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['perfume_id'] = Variable<String>(perfumeId);
    map['position'] = Variable<int>(position);
    return map;
  }

  CollectionRowsCompanion toCompanion(bool nullToAbsent) {
    return CollectionRowsCompanion(perfumeId: Value(perfumeId), position: Value(position));
  }

  factory CollectionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionRow(
      perfumeId: serializer.fromJson<String>(json['perfumeId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'perfumeId': serializer.toJson<String>(perfumeId),
      'position': serializer.toJson<int>(position),
    };
  }

  CollectionRow copyWith({String? perfumeId, int? position}) =>
      CollectionRow(perfumeId: perfumeId ?? this.perfumeId, position: position ?? this.position);
  CollectionRow copyWithCompanion(CollectionRowsCompanion data) {
    return CollectionRow(
      perfumeId: data.perfumeId.present ? data.perfumeId.value : this.perfumeId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRow(')
          ..write('perfumeId: $perfumeId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(perfumeId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionRow &&
          other.perfumeId == this.perfumeId &&
          other.position == this.position);
}

class CollectionRowsCompanion extends UpdateCompanion<CollectionRow> {
  final Value<String> perfumeId;
  final Value<int> position;
  final Value<int> rowid;
  const CollectionRowsCompanion({
    this.perfumeId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionRowsCompanion.insert({
    required String perfumeId,
    required int position,
    this.rowid = const Value.absent(),
  }) : perfumeId = Value(perfumeId),
       position = Value(position);
  static Insertable<CollectionRow> custom({
    Expression<String>? perfumeId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (perfumeId != null) 'perfume_id': perfumeId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionRowsCompanion copyWith({
    Value<String>? perfumeId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return CollectionRowsCompanion(
      perfumeId: perfumeId ?? this.perfumeId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (perfumeId.present) {
      map['perfume_id'] = Variable<String>(perfumeId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRowsCompanion(')
          ..write('perfumeId: $perfumeId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BottleRowsTable extends BottleRows with TableInfo<$BottleRowsTable, BottleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BottleRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _perfumeIdMeta = const VerificationMeta('perfumeId');
  @override
  late final GeneratedColumn<String> perfumeId = GeneratedColumn<String>(
    'perfume_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [perfumeId, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bottle_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<BottleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('perfume_id')) {
      context.handle(
        _perfumeIdMeta,
        perfumeId.isAcceptableOrUnknown(data['perfume_id']!, _perfumeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_perfumeIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {perfumeId};
  @override
  BottleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BottleRow(
      perfumeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}perfume_id'],
      )!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
    );
  }

  @override
  $BottleRowsTable createAlias(String alias) {
    return $BottleRowsTable(attachedDatabase, alias);
  }
}

class BottleRow extends DataClass implements Insertable<BottleRow> {
  final String perfumeId;
  final String body;
  const BottleRow({required this.perfumeId, required this.body});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['perfume_id'] = Variable<String>(perfumeId);
    map['body'] = Variable<String>(body);
    return map;
  }

  BottleRowsCompanion toCompanion(bool nullToAbsent) {
    return BottleRowsCompanion(perfumeId: Value(perfumeId), body: Value(body));
  }

  factory BottleRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BottleRow(
      perfumeId: serializer.fromJson<String>(json['perfumeId']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'perfumeId': serializer.toJson<String>(perfumeId),
      'body': serializer.toJson<String>(body),
    };
  }

  BottleRow copyWith({String? perfumeId, String? body}) =>
      BottleRow(perfumeId: perfumeId ?? this.perfumeId, body: body ?? this.body);
  BottleRow copyWithCompanion(BottleRowsCompanion data) {
    return BottleRow(
      perfumeId: data.perfumeId.present ? data.perfumeId.value : this.perfumeId,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BottleRow(')
          ..write('perfumeId: $perfumeId, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(perfumeId, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BottleRow && other.perfumeId == this.perfumeId && other.body == this.body);
}

class BottleRowsCompanion extends UpdateCompanion<BottleRow> {
  final Value<String> perfumeId;
  final Value<String> body;
  final Value<int> rowid;
  const BottleRowsCompanion({
    this.perfumeId = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BottleRowsCompanion.insert({
    required String perfumeId,
    required String body,
    this.rowid = const Value.absent(),
  }) : perfumeId = Value(perfumeId),
       body = Value(body);
  static Insertable<BottleRow> custom({
    Expression<String>? perfumeId,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (perfumeId != null) 'perfume_id': perfumeId,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BottleRowsCompanion copyWith({Value<String>? perfumeId, Value<String>? body, Value<int>? rowid}) {
    return BottleRowsCompanion(
      perfumeId: perfumeId ?? this.perfumeId,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (perfumeId.present) {
      map['perfume_id'] = Variable<String>(perfumeId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BottleRowsCompanion(')
          ..write('perfumeId: $perfumeId, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PerfumePhotoRowsTable extends PerfumePhotoRows
    with TableInfo<$PerfumePhotoRowsTable, PerfumePhotoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PerfumePhotoRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _perfumeIdMeta = const VerificationMeta('perfumeId');
  @override
  late final GeneratedColumn<String> perfumeId = GeneratedColumn<String>(
    'perfume_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileMeta = const VerificationMeta('file');
  @override
  late final GeneratedColumn<String> file = GeneratedColumn<String>(
    'file',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [perfumeId, file];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'perfume_photo_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<PerfumePhotoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('perfume_id')) {
      context.handle(
        _perfumeIdMeta,
        perfumeId.isAcceptableOrUnknown(data['perfume_id']!, _perfumeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_perfumeIdMeta);
    }
    if (data.containsKey('file')) {
      context.handle(_fileMeta, file.isAcceptableOrUnknown(data['file']!, _fileMeta));
    } else if (isInserting) {
      context.missing(_fileMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {perfumeId};
  @override
  PerfumePhotoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PerfumePhotoRow(
      perfumeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}perfume_id'],
      )!,
      file: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}file'])!,
    );
  }

  @override
  $PerfumePhotoRowsTable createAlias(String alias) {
    return $PerfumePhotoRowsTable(attachedDatabase, alias);
  }
}

class PerfumePhotoRow extends DataClass implements Insertable<PerfumePhotoRow> {
  final String perfumeId;
  final String file;
  const PerfumePhotoRow({required this.perfumeId, required this.file});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['perfume_id'] = Variable<String>(perfumeId);
    map['file'] = Variable<String>(file);
    return map;
  }

  PerfumePhotoRowsCompanion toCompanion(bool nullToAbsent) {
    return PerfumePhotoRowsCompanion(perfumeId: Value(perfumeId), file: Value(file));
  }

  factory PerfumePhotoRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PerfumePhotoRow(
      perfumeId: serializer.fromJson<String>(json['perfumeId']),
      file: serializer.fromJson<String>(json['file']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'perfumeId': serializer.toJson<String>(perfumeId),
      'file': serializer.toJson<String>(file),
    };
  }

  PerfumePhotoRow copyWith({String? perfumeId, String? file}) =>
      PerfumePhotoRow(perfumeId: perfumeId ?? this.perfumeId, file: file ?? this.file);
  PerfumePhotoRow copyWithCompanion(PerfumePhotoRowsCompanion data) {
    return PerfumePhotoRow(
      perfumeId: data.perfumeId.present ? data.perfumeId.value : this.perfumeId,
      file: data.file.present ? data.file.value : this.file,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PerfumePhotoRow(')
          ..write('perfumeId: $perfumeId, ')
          ..write('file: $file')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(perfumeId, file);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PerfumePhotoRow && other.perfumeId == this.perfumeId && other.file == this.file);
}

class PerfumePhotoRowsCompanion extends UpdateCompanion<PerfumePhotoRow> {
  final Value<String> perfumeId;
  final Value<String> file;
  final Value<int> rowid;
  const PerfumePhotoRowsCompanion({
    this.perfumeId = const Value.absent(),
    this.file = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PerfumePhotoRowsCompanion.insert({
    required String perfumeId,
    required String file,
    this.rowid = const Value.absent(),
  }) : perfumeId = Value(perfumeId),
       file = Value(file);
  static Insertable<PerfumePhotoRow> custom({
    Expression<String>? perfumeId,
    Expression<String>? file,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (perfumeId != null) 'perfume_id': perfumeId,
      if (file != null) 'file': file,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PerfumePhotoRowsCompanion copyWith({
    Value<String>? perfumeId,
    Value<String>? file,
    Value<int>? rowid,
  }) {
    return PerfumePhotoRowsCompanion(
      perfumeId: perfumeId ?? this.perfumeId,
      file: file ?? this.file,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (perfumeId.present) {
      map['perfume_id'] = Variable<String>(perfumeId.value);
    }
    if (file.present) {
      map['file'] = Variable<String>(file.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PerfumePhotoRowsCompanion(')
          ..write('perfumeId: $perfumeId, ')
          ..write('file: $file, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MetaRowsTable extends MetaRows with TableInfo<$MetaRowsTable, MetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetaRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meta_rows';
  @override
  VerificationContext validateIntegrity(Insertable<MetaRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  MetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetaRow(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $MetaRowsTable createAlias(String alias) {
    return $MetaRowsTable(attachedDatabase, alias);
  }
}

class MetaRow extends DataClass implements Insertable<MetaRow> {
  final String key;
  final String value;
  const MetaRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  MetaRowsCompanion toCompanion(bool nullToAbsent) {
    return MetaRowsCompanion(key: Value(key), value: Value(value));
  }

  factory MetaRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetaRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  MetaRow copyWith({String? key, String? value}) =>
      MetaRow(key: key ?? this.key, value: value ?? this.value);
  MetaRow copyWithCompanion(MetaRowsCompanion data) {
    return MetaRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetaRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetaRow && other.key == this.key && other.value == this.value);
}

class MetaRowsCompanion extends UpdateCompanion<MetaRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const MetaRowsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetaRowsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<MetaRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetaRowsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return MetaRowsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetaRowsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$DiaryDatabase extends GeneratedDatabase {
  _$DiaryDatabase(QueryExecutor e) : super(e);
  $DiaryDatabaseManager get managers => $DiaryDatabaseManager(this);
  late final $LogRowsTable logRows = $LogRowsTable(this);
  late final $PerfumeRowsTable perfumeRows = $PerfumeRowsTable(this);
  late final $ComboRowsTable comboRows = $ComboRowsTable(this);
  late final $CollectionRowsTable collectionRows = $CollectionRowsTable(this);
  late final $BottleRowsTable bottleRows = $BottleRowsTable(this);
  late final $PerfumePhotoRowsTable perfumePhotoRows = $PerfumePhotoRowsTable(this);
  late final $MetaRowsTable metaRows = $MetaRowsTable(this);
  late final Index logRowsSprayedAt = Index(
    'log_rows_sprayed_at',
    'CREATE INDEX log_rows_sprayed_at ON log_rows (sprayed_at)',
  );
  late final Index logRowsPerfume = Index(
    'log_rows_perfume',
    'CREATE INDEX log_rows_perfume ON log_rows (perfume_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    logRows,
    perfumeRows,
    comboRows,
    collectionRows,
    bottleRows,
    perfumePhotoRows,
    metaRows,
    logRowsSprayedAt,
    logRowsPerfume,
  ];
}

typedef $$LogRowsTableCreateCompanionBuilder = LogRowsCompanion Function({
  required String id,
  required String perfumeId,
  required int sprayedAt,
  required String body,
  Value<String?> photoFile,
  Value<int> rowid,
});
typedef $$LogRowsTableUpdateCompanionBuilder = LogRowsCompanion Function({
  Value<String> id,
  Value<String> perfumeId,
  Value<int> sprayedAt,
  Value<String> body,
  Value<String?> photoFile,
  Value<int> rowid,
});

class $$LogRowsTableFilterComposer extends Composer<_$DiaryDatabase, $LogRowsTable> {
  $$LogRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sprayedAt =>
      $composableBuilder(column: $table.sprayedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get photoFile =>
      $composableBuilder(column: $table.photoFile, builder: (column) => ColumnFilters(column));
}

class $$LogRowsTableOrderingComposer extends Composer<_$DiaryDatabase, $LogRowsTable> {
  $$LogRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sprayedAt =>
      $composableBuilder(column: $table.sprayedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get photoFile =>
      $composableBuilder(column: $table.photoFile, builder: (column) => ColumnOrderings(column));
}

class $$LogRowsTableAnnotationComposer extends Composer<_$DiaryDatabase, $LogRowsTable> {
  $$LogRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => column);

  GeneratedColumn<int> get sprayedAt =>
      $composableBuilder(column: $table.sprayedAt, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get photoFile =>
      $composableBuilder(column: $table.photoFile, builder: (column) => column);
}

class $$LogRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $LogRowsTable,
          LogRow,
          $$LogRowsTableFilterComposer,
          $$LogRowsTableOrderingComposer,
          $$LogRowsTableAnnotationComposer,
          $$LogRowsTableCreateCompanionBuilder,
          $$LogRowsTableUpdateCompanionBuilder,
          (LogRow, BaseReferences<_$DiaryDatabase, $LogRowsTable, LogRow>),
          LogRow,
          PrefetchHooks Function()
        > {
  $$LogRowsTableTableManager(_$DiaryDatabase db, $LogRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$LogRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$LogRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LogRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> perfumeId = const Value.absent(),
                Value<int> sprayedAt = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> photoFile = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LogRowsCompanion(
                id: id,
                perfumeId: perfumeId,
                sprayedAt: sprayedAt,
                body: body,
                photoFile: photoFile,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String perfumeId,
                required int sprayedAt,
                required String body,
                Value<String?> photoFile = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LogRowsCompanion.insert(
                id: id,
                perfumeId: perfumeId,
                sprayedAt: sprayedAt,
                body: body,
                photoFile: photoFile,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LogRowsTable, LogRow>(table),
                  BaseReferences<_$DiaryDatabase, $LogRowsTable, LogRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LogRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $LogRowsTable,
      LogRow,
      $$LogRowsTableFilterComposer,
      $$LogRowsTableOrderingComposer,
      $$LogRowsTableAnnotationComposer,
      $$LogRowsTableCreateCompanionBuilder,
      $$LogRowsTableUpdateCompanionBuilder,
      (LogRow, BaseReferences<_$DiaryDatabase, $LogRowsTable, LogRow>),
      LogRow,
      PrefetchHooks Function()
    >;
typedef $$PerfumeRowsTableCreateCompanionBuilder = PerfumeRowsCompanion Function({
  required String id,
  required bool archived,
  required int position,
  required String body,
  Value<int> rowid,
});
typedef $$PerfumeRowsTableUpdateCompanionBuilder = PerfumeRowsCompanion Function({
  Value<String> id,
  Value<bool> archived,
  Value<int> position,
  Value<String> body,
  Value<int> rowid,
});

class $$PerfumeRowsTableFilterComposer extends Composer<_$DiaryDatabase, $PerfumeRowsTable> {
  $$PerfumeRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));
}

class $$PerfumeRowsTableOrderingComposer extends Composer<_$DiaryDatabase, $PerfumeRowsTable> {
  $$PerfumeRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));
}

class $$PerfumeRowsTableAnnotationComposer extends Composer<_$DiaryDatabase, $PerfumeRowsTable> {
  $$PerfumeRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$PerfumeRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $PerfumeRowsTable,
          PerfumeRow,
          $$PerfumeRowsTableFilterComposer,
          $$PerfumeRowsTableOrderingComposer,
          $$PerfumeRowsTableAnnotationComposer,
          $$PerfumeRowsTableCreateCompanionBuilder,
          $$PerfumeRowsTableUpdateCompanionBuilder,
          (PerfumeRow, BaseReferences<_$DiaryDatabase, $PerfumeRowsTable, PerfumeRow>),
          PerfumeRow,
          PrefetchHooks Function()
        > {
  $$PerfumeRowsTableTableManager(_$DiaryDatabase db, $PerfumeRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$PerfumeRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$PerfumeRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PerfumeRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PerfumeRowsCompanion(
                id: id,
                archived: archived,
                position: position,
                body: body,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required bool archived,
                required int position,
                required String body,
                Value<int> rowid = const Value.absent(),
              }) => PerfumeRowsCompanion.insert(
                id: id,
                archived: archived,
                position: position,
                body: body,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PerfumeRowsTable, PerfumeRow>(table),
                  BaseReferences<_$DiaryDatabase, $PerfumeRowsTable, PerfumeRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PerfumeRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $PerfumeRowsTable,
      PerfumeRow,
      $$PerfumeRowsTableFilterComposer,
      $$PerfumeRowsTableOrderingComposer,
      $$PerfumeRowsTableAnnotationComposer,
      $$PerfumeRowsTableCreateCompanionBuilder,
      $$PerfumeRowsTableUpdateCompanionBuilder,
      (PerfumeRow, BaseReferences<_$DiaryDatabase, $PerfumeRowsTable, PerfumeRow>),
      PerfumeRow,
      PrefetchHooks Function()
    >;
typedef $$ComboRowsTableCreateCompanionBuilder = ComboRowsCompanion Function({
  required String id,
  required int position,
  required String body,
  Value<int> rowid,
});
typedef $$ComboRowsTableUpdateCompanionBuilder = ComboRowsCompanion Function({
  Value<String> id,
  Value<int> position,
  Value<String> body,
  Value<int> rowid,
});

class $$ComboRowsTableFilterComposer extends Composer<_$DiaryDatabase, $ComboRowsTable> {
  $$ComboRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));
}

class $$ComboRowsTableOrderingComposer extends Composer<_$DiaryDatabase, $ComboRowsTable> {
  $$ComboRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));
}

class $$ComboRowsTableAnnotationComposer extends Composer<_$DiaryDatabase, $ComboRowsTable> {
  $$ComboRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$ComboRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $ComboRowsTable,
          ComboRow,
          $$ComboRowsTableFilterComposer,
          $$ComboRowsTableOrderingComposer,
          $$ComboRowsTableAnnotationComposer,
          $$ComboRowsTableCreateCompanionBuilder,
          $$ComboRowsTableUpdateCompanionBuilder,
          (ComboRow, BaseReferences<_$DiaryDatabase, $ComboRowsTable, ComboRow>),
          ComboRow,
          PrefetchHooks Function()
        > {
  $$ComboRowsTableTableManager(_$DiaryDatabase db, $ComboRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ComboRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ComboRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ComboRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> position = const Value.absent(),
            Value<String> body = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => ComboRowsCompanion(id: id, position: position, body: body, rowid: rowid),
          createCompanionCallback: ({
            required String id,
            required int position,
            required String body,
            Value<int> rowid = const Value.absent(),
          }) => ComboRowsCompanion.insert(id: id, position: position, body: body, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ComboRowsTable, ComboRow>(table),
                  BaseReferences<_$DiaryDatabase, $ComboRowsTable, ComboRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ComboRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $ComboRowsTable,
      ComboRow,
      $$ComboRowsTableFilterComposer,
      $$ComboRowsTableOrderingComposer,
      $$ComboRowsTableAnnotationComposer,
      $$ComboRowsTableCreateCompanionBuilder,
      $$ComboRowsTableUpdateCompanionBuilder,
      (ComboRow, BaseReferences<_$DiaryDatabase, $ComboRowsTable, ComboRow>),
      ComboRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionRowsTableCreateCompanionBuilder = CollectionRowsCompanion Function({
  required String perfumeId,
  required int position,
  Value<int> rowid,
});
typedef $$CollectionRowsTableUpdateCompanionBuilder = CollectionRowsCompanion Function({
  Value<String> perfumeId,
  Value<int> position,
  Value<int> rowid,
});

class $$CollectionRowsTableFilterComposer extends Composer<_$DiaryDatabase, $CollectionRowsTable> {
  $$CollectionRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnFilters(column));
}

class $$CollectionRowsTableOrderingComposer
    extends Composer<_$DiaryDatabase, $CollectionRowsTable> {
  $$CollectionRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => ColumnOrderings(column));
}

class $$CollectionRowsTableAnnotationComposer
    extends Composer<_$DiaryDatabase, $CollectionRowsTable> {
  $$CollectionRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$CollectionRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $CollectionRowsTable,
          CollectionRow,
          $$CollectionRowsTableFilterComposer,
          $$CollectionRowsTableOrderingComposer,
          $$CollectionRowsTableAnnotationComposer,
          $$CollectionRowsTableCreateCompanionBuilder,
          $$CollectionRowsTableUpdateCompanionBuilder,
          (CollectionRow, BaseReferences<_$DiaryDatabase, $CollectionRowsTable, CollectionRow>),
          CollectionRow,
          PrefetchHooks Function()
        > {
  $$CollectionRowsTableTableManager(_$DiaryDatabase db, $CollectionRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> perfumeId = const Value.absent(),
            Value<int> position = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => CollectionRowsCompanion(perfumeId: perfumeId, position: position, rowid: rowid),
          createCompanionCallback:
              ({
                required String perfumeId,
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => CollectionRowsCompanion.insert(
                perfumeId: perfumeId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionRowsTable, CollectionRow>(table),
                  BaseReferences<_$DiaryDatabase, $CollectionRowsTable, CollectionRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $CollectionRowsTable,
      CollectionRow,
      $$CollectionRowsTableFilterComposer,
      $$CollectionRowsTableOrderingComposer,
      $$CollectionRowsTableAnnotationComposer,
      $$CollectionRowsTableCreateCompanionBuilder,
      $$CollectionRowsTableUpdateCompanionBuilder,
      (CollectionRow, BaseReferences<_$DiaryDatabase, $CollectionRowsTable, CollectionRow>),
      CollectionRow,
      PrefetchHooks Function()
    >;
typedef $$BottleRowsTableCreateCompanionBuilder = BottleRowsCompanion Function({
  required String perfumeId,
  required String body,
  Value<int> rowid,
});
typedef $$BottleRowsTableUpdateCompanionBuilder = BottleRowsCompanion Function({
  Value<String> perfumeId,
  Value<String> body,
  Value<int> rowid,
});

class $$BottleRowsTableFilterComposer extends Composer<_$DiaryDatabase, $BottleRowsTable> {
  $$BottleRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));
}

class $$BottleRowsTableOrderingComposer extends Composer<_$DiaryDatabase, $BottleRowsTable> {
  $$BottleRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));
}

class $$BottleRowsTableAnnotationComposer extends Composer<_$DiaryDatabase, $BottleRowsTable> {
  $$BottleRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$BottleRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $BottleRowsTable,
          BottleRow,
          $$BottleRowsTableFilterComposer,
          $$BottleRowsTableOrderingComposer,
          $$BottleRowsTableAnnotationComposer,
          $$BottleRowsTableCreateCompanionBuilder,
          $$BottleRowsTableUpdateCompanionBuilder,
          (BottleRow, BaseReferences<_$DiaryDatabase, $BottleRowsTable, BottleRow>),
          BottleRow,
          PrefetchHooks Function()
        > {
  $$BottleRowsTableTableManager(_$DiaryDatabase db, $BottleRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$BottleRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$BottleRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BottleRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> perfumeId = const Value.absent(),
            Value<String> body = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => BottleRowsCompanion(perfumeId: perfumeId, body: body, rowid: rowid),
          createCompanionCallback: ({
            required String perfumeId,
            required String body,
            Value<int> rowid = const Value.absent(),
          }) => BottleRowsCompanion.insert(perfumeId: perfumeId, body: body, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BottleRowsTable, BottleRow>(table),
                  BaseReferences<_$DiaryDatabase, $BottleRowsTable, BottleRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BottleRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $BottleRowsTable,
      BottleRow,
      $$BottleRowsTableFilterComposer,
      $$BottleRowsTableOrderingComposer,
      $$BottleRowsTableAnnotationComposer,
      $$BottleRowsTableCreateCompanionBuilder,
      $$BottleRowsTableUpdateCompanionBuilder,
      (BottleRow, BaseReferences<_$DiaryDatabase, $BottleRowsTable, BottleRow>),
      BottleRow,
      PrefetchHooks Function()
    >;
typedef $$PerfumePhotoRowsTableCreateCompanionBuilder = PerfumePhotoRowsCompanion Function({
  required String perfumeId,
  required String file,
  Value<int> rowid,
});
typedef $$PerfumePhotoRowsTableUpdateCompanionBuilder = PerfumePhotoRowsCompanion Function({
  Value<String> perfumeId,
  Value<String> file,
  Value<int> rowid,
});

class $$PerfumePhotoRowsTableFilterComposer
    extends Composer<_$DiaryDatabase, $PerfumePhotoRowsTable> {
  $$PerfumePhotoRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => ColumnFilters(column));
}

class $$PerfumePhotoRowsTableOrderingComposer
    extends Composer<_$DiaryDatabase, $PerfumePhotoRowsTable> {
  $$PerfumePhotoRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => ColumnOrderings(column));
}

class $$PerfumePhotoRowsTableAnnotationComposer
    extends Composer<_$DiaryDatabase, $PerfumePhotoRowsTable> {
  $$PerfumePhotoRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get perfumeId =>
      $composableBuilder(column: $table.perfumeId, builder: (column) => column);

  GeneratedColumn<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => column);
}

class $$PerfumePhotoRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $PerfumePhotoRowsTable,
          PerfumePhotoRow,
          $$PerfumePhotoRowsTableFilterComposer,
          $$PerfumePhotoRowsTableOrderingComposer,
          $$PerfumePhotoRowsTableAnnotationComposer,
          $$PerfumePhotoRowsTableCreateCompanionBuilder,
          $$PerfumePhotoRowsTableUpdateCompanionBuilder,
          (
            PerfumePhotoRow,
            BaseReferences<_$DiaryDatabase, $PerfumePhotoRowsTable, PerfumePhotoRow>,
          ),
          PerfumePhotoRow,
          PrefetchHooks Function()
        > {
  $$PerfumePhotoRowsTableTableManager(_$DiaryDatabase db, $PerfumePhotoRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PerfumePhotoRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PerfumePhotoRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PerfumePhotoRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> perfumeId = const Value.absent(),
            Value<String> file = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => PerfumePhotoRowsCompanion(perfumeId: perfumeId, file: file, rowid: rowid),
          createCompanionCallback: ({
            required String perfumeId,
            required String file,
            Value<int> rowid = const Value.absent(),
          }) => PerfumePhotoRowsCompanion.insert(perfumeId: perfumeId, file: file, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PerfumePhotoRowsTable, PerfumePhotoRow>(table),
                  BaseReferences<_$DiaryDatabase, $PerfumePhotoRowsTable, PerfumePhotoRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PerfumePhotoRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $PerfumePhotoRowsTable,
      PerfumePhotoRow,
      $$PerfumePhotoRowsTableFilterComposer,
      $$PerfumePhotoRowsTableOrderingComposer,
      $$PerfumePhotoRowsTableAnnotationComposer,
      $$PerfumePhotoRowsTableCreateCompanionBuilder,
      $$PerfumePhotoRowsTableUpdateCompanionBuilder,
      (PerfumePhotoRow, BaseReferences<_$DiaryDatabase, $PerfumePhotoRowsTable, PerfumePhotoRow>),
      PerfumePhotoRow,
      PrefetchHooks Function()
    >;
typedef $$MetaRowsTableCreateCompanionBuilder = MetaRowsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$MetaRowsTableUpdateCompanionBuilder = MetaRowsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$MetaRowsTableFilterComposer extends Composer<_$DiaryDatabase, $MetaRowsTable> {
  $$MetaRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$MetaRowsTableOrderingComposer extends Composer<_$DiaryDatabase, $MetaRowsTable> {
  $$MetaRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$MetaRowsTableAnnotationComposer extends Composer<_$DiaryDatabase, $MetaRowsTable> {
  $$MetaRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$MetaRowsTableTableManager
    extends
        RootTableManager<
          _$DiaryDatabase,
          $MetaRowsTable,
          MetaRow,
          $$MetaRowsTableFilterComposer,
          $$MetaRowsTableOrderingComposer,
          $$MetaRowsTableAnnotationComposer,
          $$MetaRowsTableCreateCompanionBuilder,
          $$MetaRowsTableUpdateCompanionBuilder,
          (MetaRow, BaseReferences<_$DiaryDatabase, $MetaRowsTable, MetaRow>),
          MetaRow,
          PrefetchHooks Function()
        > {
  $$MetaRowsTableTableManager(_$DiaryDatabase db, $MetaRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$MetaRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$MetaRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetaRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MetaRowsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => MetaRowsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MetaRowsTable, MetaRow>(table),
                  BaseReferences<_$DiaryDatabase, $MetaRowsTable, MetaRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetaRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$DiaryDatabase,
      $MetaRowsTable,
      MetaRow,
      $$MetaRowsTableFilterComposer,
      $$MetaRowsTableOrderingComposer,
      $$MetaRowsTableAnnotationComposer,
      $$MetaRowsTableCreateCompanionBuilder,
      $$MetaRowsTableUpdateCompanionBuilder,
      (MetaRow, BaseReferences<_$DiaryDatabase, $MetaRowsTable, MetaRow>),
      MetaRow,
      PrefetchHooks Function()
    >;

class $DiaryDatabaseManager {
  final _$DiaryDatabase _db;
  $DiaryDatabaseManager(this._db);
  $$LogRowsTableTableManager get logRows => $$LogRowsTableTableManager(_db, _db.logRows);
  $$PerfumeRowsTableTableManager get perfumeRows =>
      $$PerfumeRowsTableTableManager(_db, _db.perfumeRows);
  $$ComboRowsTableTableManager get comboRows => $$ComboRowsTableTableManager(_db, _db.comboRows);
  $$CollectionRowsTableTableManager get collectionRows =>
      $$CollectionRowsTableTableManager(_db, _db.collectionRows);
  $$BottleRowsTableTableManager get bottleRows =>
      $$BottleRowsTableTableManager(_db, _db.bottleRows);
  $$PerfumePhotoRowsTableTableManager get perfumePhotoRows =>
      $$PerfumePhotoRowsTableTableManager(_db, _db.perfumePhotoRows);
  $$MetaRowsTableTableManager get metaRows => $$MetaRowsTableTableManager(_db, _db.metaRows);
}
