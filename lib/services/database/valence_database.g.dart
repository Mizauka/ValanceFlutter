// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'valence_database.dart';

// ignore_for_file: type=lint
class $DbUserProfilesTable extends DbUserProfiles
    with TableInfo<$DbUserProfilesTable, DbUserProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbUserProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weightKgMeta = const VerificationMeta(
    'weightKg',
  );
  @override
  late final GeneratedColumn<double> weightKg = GeneratedColumn<double>(
    'weight_kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _calibrationModelMeta = const VerificationMeta(
    'calibrationModel',
  );
  @override
  late final GeneratedColumn<String> calibrationModel = GeneratedColumn<String>(
    'calibration_model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    weightKg,
    calibrationModel,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_user_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbUserProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('weight_kg')) {
      context.handle(
        _weightKgMeta,
        weightKg.isAcceptableOrUnknown(data['weight_kg']!, _weightKgMeta),
      );
    } else if (isInserting) {
      context.missing(_weightKgMeta);
    }
    if (data.containsKey('calibration_model')) {
      context.handle(
        _calibrationModelMeta,
        calibrationModel.isAcceptableOrUnknown(
          data['calibration_model']!,
          _calibrationModelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_calibrationModelMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbUserProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbUserProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      weightKg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight_kg'],
      )!,
      calibrationModel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}calibration_model'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $DbUserProfilesTable createAlias(String alias) {
    return $DbUserProfilesTable(attachedDatabase, alias);
  }
}

class DbUserProfileRow extends DataClass
    implements Insertable<DbUserProfileRow> {
  final int id;
  final double weightKg;
  final String calibrationModel;
  final int updatedAtMs;
  const DbUserProfileRow({
    required this.id,
    required this.weightKg,
    required this.calibrationModel,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['weight_kg'] = Variable<double>(weightKg);
    map['calibration_model'] = Variable<String>(calibrationModel);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  DbUserProfilesCompanion toCompanion(bool nullToAbsent) {
    return DbUserProfilesCompanion(
      id: Value(id),
      weightKg: Value(weightKg),
      calibrationModel: Value(calibrationModel),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory DbUserProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbUserProfileRow(
      id: serializer.fromJson<int>(json['id']),
      weightKg: serializer.fromJson<double>(json['weightKg']),
      calibrationModel: serializer.fromJson<String>(json['calibrationModel']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'weightKg': serializer.toJson<double>(weightKg),
      'calibrationModel': serializer.toJson<String>(calibrationModel),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  DbUserProfileRow copyWith({
    int? id,
    double? weightKg,
    String? calibrationModel,
    int? updatedAtMs,
  }) => DbUserProfileRow(
    id: id ?? this.id,
    weightKg: weightKg ?? this.weightKg,
    calibrationModel: calibrationModel ?? this.calibrationModel,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  DbUserProfileRow copyWithCompanion(DbUserProfilesCompanion data) {
    return DbUserProfileRow(
      id: data.id.present ? data.id.value : this.id,
      weightKg: data.weightKg.present ? data.weightKg.value : this.weightKg,
      calibrationModel: data.calibrationModel.present
          ? data.calibrationModel.value
          : this.calibrationModel,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbUserProfileRow(')
          ..write('id: $id, ')
          ..write('weightKg: $weightKg, ')
          ..write('calibrationModel: $calibrationModel, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, weightKg, calibrationModel, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbUserProfileRow &&
          other.id == this.id &&
          other.weightKg == this.weightKg &&
          other.calibrationModel == this.calibrationModel &&
          other.updatedAtMs == this.updatedAtMs);
}

class DbUserProfilesCompanion extends UpdateCompanion<DbUserProfileRow> {
  final Value<int> id;
  final Value<double> weightKg;
  final Value<String> calibrationModel;
  final Value<int> updatedAtMs;
  const DbUserProfilesCompanion({
    this.id = const Value.absent(),
    this.weightKg = const Value.absent(),
    this.calibrationModel = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  DbUserProfilesCompanion.insert({
    this.id = const Value.absent(),
    required double weightKg,
    required String calibrationModel,
    required int updatedAtMs,
  }) : weightKg = Value(weightKg),
       calibrationModel = Value(calibrationModel),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<DbUserProfileRow> custom({
    Expression<int>? id,
    Expression<double>? weightKg,
    Expression<String>? calibrationModel,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (weightKg != null) 'weight_kg': weightKg,
      if (calibrationModel != null) 'calibration_model': calibrationModel,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  DbUserProfilesCompanion copyWith({
    Value<int>? id,
    Value<double>? weightKg,
    Value<String>? calibrationModel,
    Value<int>? updatedAtMs,
  }) {
    return DbUserProfilesCompanion(
      id: id ?? this.id,
      weightKg: weightKg ?? this.weightKg,
      calibrationModel: calibrationModel ?? this.calibrationModel,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (weightKg.present) {
      map['weight_kg'] = Variable<double>(weightKg.value);
    }
    if (calibrationModel.present) {
      map['calibration_model'] = Variable<String>(calibrationModel.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbUserProfilesCompanion(')
          ..write('id: $id, ')
          ..write('weightKg: $weightKg, ')
          ..write('calibrationModel: $calibrationModel, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $DbLabResultsTable extends DbLabResults
    with TableInfo<$DbLabResultsTable, DbLabResultRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbLabResultsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drugIdMeta = const VerificationMeta('drugId');
  @override
  late final GeneratedColumn<String> drugId = GeneratedColumn<String>(
    'drug_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeHMeta = const VerificationMeta('timeH');
  @override
  late final GeneratedColumn<double> timeH = GeneratedColumn<double>(
    'time_h',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _concValueMeta = const VerificationMeta(
    'concValue',
  );
  @override
  late final GeneratedColumn<double> concValue = GeneratedColumn<double>(
    'conc_value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    drugId,
    timeH,
    concValue,
    unit,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_lab_results';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbLabResultRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('drug_id')) {
      context.handle(
        _drugIdMeta,
        drugId.isAcceptableOrUnknown(data['drug_id']!, _drugIdMeta),
      );
    } else if (isInserting) {
      context.missing(_drugIdMeta);
    }
    if (data.containsKey('time_h')) {
      context.handle(
        _timeHMeta,
        timeH.isAcceptableOrUnknown(data['time_h']!, _timeHMeta),
      );
    } else if (isInserting) {
      context.missing(_timeHMeta);
    }
    if (data.containsKey('conc_value')) {
      context.handle(
        _concValueMeta,
        concValue.isAcceptableOrUnknown(data['conc_value']!, _concValueMeta),
      );
    } else if (isInserting) {
      context.missing(_concValueMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbLabResultRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbLabResultRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      drugId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_id'],
      )!,
      timeH: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}time_h'],
      )!,
      concValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}conc_value'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbLabResultsTable createAlias(String alias) {
    return $DbLabResultsTable(attachedDatabase, alias);
  }
}

class DbLabResultRow extends DataClass implements Insertable<DbLabResultRow> {
  final String id;
  final String drugId;
  final double timeH;
  final double concValue;
  final String unit;
  final String payloadJson;
  const DbLabResultRow({
    required this.id,
    required this.drugId,
    required this.timeH,
    required this.concValue,
    required this.unit,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['drug_id'] = Variable<String>(drugId);
    map['time_h'] = Variable<double>(timeH);
    map['conc_value'] = Variable<double>(concValue);
    map['unit'] = Variable<String>(unit);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbLabResultsCompanion toCompanion(bool nullToAbsent) {
    return DbLabResultsCompanion(
      id: Value(id),
      drugId: Value(drugId),
      timeH: Value(timeH),
      concValue: Value(concValue),
      unit: Value(unit),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbLabResultRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbLabResultRow(
      id: serializer.fromJson<String>(json['id']),
      drugId: serializer.fromJson<String>(json['drugId']),
      timeH: serializer.fromJson<double>(json['timeH']),
      concValue: serializer.fromJson<double>(json['concValue']),
      unit: serializer.fromJson<String>(json['unit']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'drugId': serializer.toJson<String>(drugId),
      'timeH': serializer.toJson<double>(timeH),
      'concValue': serializer.toJson<double>(concValue),
      'unit': serializer.toJson<String>(unit),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbLabResultRow copyWith({
    String? id,
    String? drugId,
    double? timeH,
    double? concValue,
    String? unit,
    String? payloadJson,
  }) => DbLabResultRow(
    id: id ?? this.id,
    drugId: drugId ?? this.drugId,
    timeH: timeH ?? this.timeH,
    concValue: concValue ?? this.concValue,
    unit: unit ?? this.unit,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DbLabResultRow copyWithCompanion(DbLabResultsCompanion data) {
    return DbLabResultRow(
      id: data.id.present ? data.id.value : this.id,
      drugId: data.drugId.present ? data.drugId.value : this.drugId,
      timeH: data.timeH.present ? data.timeH.value : this.timeH,
      concValue: data.concValue.present ? data.concValue.value : this.concValue,
      unit: data.unit.present ? data.unit.value : this.unit,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbLabResultRow(')
          ..write('id: $id, ')
          ..write('drugId: $drugId, ')
          ..write('timeH: $timeH, ')
          ..write('concValue: $concValue, ')
          ..write('unit: $unit, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, drugId, timeH, concValue, unit, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbLabResultRow &&
          other.id == this.id &&
          other.drugId == this.drugId &&
          other.timeH == this.timeH &&
          other.concValue == this.concValue &&
          other.unit == this.unit &&
          other.payloadJson == this.payloadJson);
}

class DbLabResultsCompanion extends UpdateCompanion<DbLabResultRow> {
  final Value<String> id;
  final Value<String> drugId;
  final Value<double> timeH;
  final Value<double> concValue;
  final Value<String> unit;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbLabResultsCompanion({
    this.id = const Value.absent(),
    this.drugId = const Value.absent(),
    this.timeH = const Value.absent(),
    this.concValue = const Value.absent(),
    this.unit = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbLabResultsCompanion.insert({
    required String id,
    required String drugId,
    required double timeH,
    required double concValue,
    required String unit,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       drugId = Value(drugId),
       timeH = Value(timeH),
       concValue = Value(concValue),
       unit = Value(unit),
       payloadJson = Value(payloadJson);
  static Insertable<DbLabResultRow> custom({
    Expression<String>? id,
    Expression<String>? drugId,
    Expression<double>? timeH,
    Expression<double>? concValue,
    Expression<String>? unit,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (drugId != null) 'drug_id': drugId,
      if (timeH != null) 'time_h': timeH,
      if (concValue != null) 'conc_value': concValue,
      if (unit != null) 'unit': unit,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbLabResultsCompanion copyWith({
    Value<String>? id,
    Value<String>? drugId,
    Value<double>? timeH,
    Value<double>? concValue,
    Value<String>? unit,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbLabResultsCompanion(
      id: id ?? this.id,
      drugId: drugId ?? this.drugId,
      timeH: timeH ?? this.timeH,
      concValue: concValue ?? this.concValue,
      unit: unit ?? this.unit,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (drugId.present) {
      map['drug_id'] = Variable<String>(drugId.value);
    }
    if (timeH.present) {
      map['time_h'] = Variable<double>(timeH.value);
    }
    if (concValue.present) {
      map['conc_value'] = Variable<double>(concValue.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbLabResultsCompanion(')
          ..write('id: $id, ')
          ..write('drugId: $drugId, ')
          ..write('timeH: $timeH, ')
          ..write('concValue: $concValue, ')
          ..write('unit: $unit, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbDosesTable extends DbDoses with TableInfo<$DbDosesTable, DbDoseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbDosesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _doseIdMeta = const VerificationMeta('doseId');
  @override
  late final GeneratedColumn<String> doseId = GeneratedColumn<String>(
    'dose_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drugIdMeta = const VerificationMeta('drugId');
  @override
  late final GeneratedColumn<String> drugId = GeneratedColumn<String>(
    'drug_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doseAmountMgMeta = const VerificationMeta(
    'doseAmountMg',
  );
  @override
  late final GeneratedColumn<double> doseAmountMg = GeneratedColumn<double>(
    'dose_amount_mg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampHMeta = const VerificationMeta(
    'timestampH',
  );
  @override
  late final GeneratedColumn<double> timestampH = GeneratedColumn<double>(
    'timestamp_h',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routeMeta = const VerificationMeta('route');
  @override
  late final GeneratedColumn<String> route = GeneratedColumn<String>(
    'route',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inputUnitMeta = const VerificationMeta(
    'inputUnit',
  );
  @override
  late final GeneratedColumn<String> inputUnit = GeneratedColumn<String>(
    'input_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _memberIdMeta = const VerificationMeta(
    'memberId',
  );
  @override
  late final GeneratedColumn<String> memberId = GeneratedColumn<String>(
    'member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extrasJsonMeta = const VerificationMeta(
    'extrasJson',
  );
  @override
  late final GeneratedColumn<String> extrasJson = GeneratedColumn<String>(
    'extras_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    doseId,
    drugId,
    doseAmountMg,
    timestampH,
    route,
    inputUnit,
    memberId,
    extrasJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_doses';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbDoseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('dose_id')) {
      context.handle(
        _doseIdMeta,
        doseId.isAcceptableOrUnknown(data['dose_id']!, _doseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_doseIdMeta);
    }
    if (data.containsKey('drug_id')) {
      context.handle(
        _drugIdMeta,
        drugId.isAcceptableOrUnknown(data['drug_id']!, _drugIdMeta),
      );
    } else if (isInserting) {
      context.missing(_drugIdMeta);
    }
    if (data.containsKey('dose_amount_mg')) {
      context.handle(
        _doseAmountMgMeta,
        doseAmountMg.isAcceptableOrUnknown(
          data['dose_amount_mg']!,
          _doseAmountMgMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_doseAmountMgMeta);
    }
    if (data.containsKey('timestamp_h')) {
      context.handle(
        _timestampHMeta,
        timestampH.isAcceptableOrUnknown(data['timestamp_h']!, _timestampHMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampHMeta);
    }
    if (data.containsKey('route')) {
      context.handle(
        _routeMeta,
        route.isAcceptableOrUnknown(data['route']!, _routeMeta),
      );
    } else if (isInserting) {
      context.missing(_routeMeta);
    }
    if (data.containsKey('input_unit')) {
      context.handle(
        _inputUnitMeta,
        inputUnit.isAcceptableOrUnknown(data['input_unit']!, _inputUnitMeta),
      );
    }
    if (data.containsKey('member_id')) {
      context.handle(
        _memberIdMeta,
        memberId.isAcceptableOrUnknown(data['member_id']!, _memberIdMeta),
      );
    }
    if (data.containsKey('extras_json')) {
      context.handle(
        _extrasJsonMeta,
        extrasJson.isAcceptableOrUnknown(data['extras_json']!, _extrasJsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {doseId};
  @override
  DbDoseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbDoseRow(
      doseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dose_id'],
      )!,
      drugId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_id'],
      )!,
      doseAmountMg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}dose_amount_mg'],
      )!,
      timestampH: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}timestamp_h'],
      )!,
      route: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}route'],
      )!,
      inputUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}input_unit'],
      ),
      memberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}member_id'],
      ),
      extrasJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extras_json'],
      ),
    );
  }

  @override
  $DbDosesTable createAlias(String alias) {
    return $DbDosesTable(attachedDatabase, alias);
  }
}

class DbDoseRow extends DataClass implements Insertable<DbDoseRow> {
  final String doseId;
  final String drugId;
  final double doseAmountMg;
  final double timestampH;
  final String route;
  final String? inputUnit;
  final String? memberId;
  final String? extrasJson;
  const DbDoseRow({
    required this.doseId,
    required this.drugId,
    required this.doseAmountMg,
    required this.timestampH,
    required this.route,
    this.inputUnit,
    this.memberId,
    this.extrasJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['dose_id'] = Variable<String>(doseId);
    map['drug_id'] = Variable<String>(drugId);
    map['dose_amount_mg'] = Variable<double>(doseAmountMg);
    map['timestamp_h'] = Variable<double>(timestampH);
    map['route'] = Variable<String>(route);
    if (!nullToAbsent || inputUnit != null) {
      map['input_unit'] = Variable<String>(inputUnit);
    }
    if (!nullToAbsent || memberId != null) {
      map['member_id'] = Variable<String>(memberId);
    }
    if (!nullToAbsent || extrasJson != null) {
      map['extras_json'] = Variable<String>(extrasJson);
    }
    return map;
  }

  DbDosesCompanion toCompanion(bool nullToAbsent) {
    return DbDosesCompanion(
      doseId: Value(doseId),
      drugId: Value(drugId),
      doseAmountMg: Value(doseAmountMg),
      timestampH: Value(timestampH),
      route: Value(route),
      inputUnit: inputUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(inputUnit),
      memberId: memberId == null && nullToAbsent
          ? const Value.absent()
          : Value(memberId),
      extrasJson: extrasJson == null && nullToAbsent
          ? const Value.absent()
          : Value(extrasJson),
    );
  }

  factory DbDoseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbDoseRow(
      doseId: serializer.fromJson<String>(json['doseId']),
      drugId: serializer.fromJson<String>(json['drugId']),
      doseAmountMg: serializer.fromJson<double>(json['doseAmountMg']),
      timestampH: serializer.fromJson<double>(json['timestampH']),
      route: serializer.fromJson<String>(json['route']),
      inputUnit: serializer.fromJson<String?>(json['inputUnit']),
      memberId: serializer.fromJson<String?>(json['memberId']),
      extrasJson: serializer.fromJson<String?>(json['extrasJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'doseId': serializer.toJson<String>(doseId),
      'drugId': serializer.toJson<String>(drugId),
      'doseAmountMg': serializer.toJson<double>(doseAmountMg),
      'timestampH': serializer.toJson<double>(timestampH),
      'route': serializer.toJson<String>(route),
      'inputUnit': serializer.toJson<String?>(inputUnit),
      'memberId': serializer.toJson<String?>(memberId),
      'extrasJson': serializer.toJson<String?>(extrasJson),
    };
  }

  DbDoseRow copyWith({
    String? doseId,
    String? drugId,
    double? doseAmountMg,
    double? timestampH,
    String? route,
    Value<String?> inputUnit = const Value.absent(),
    Value<String?> memberId = const Value.absent(),
    Value<String?> extrasJson = const Value.absent(),
  }) => DbDoseRow(
    doseId: doseId ?? this.doseId,
    drugId: drugId ?? this.drugId,
    doseAmountMg: doseAmountMg ?? this.doseAmountMg,
    timestampH: timestampH ?? this.timestampH,
    route: route ?? this.route,
    inputUnit: inputUnit.present ? inputUnit.value : this.inputUnit,
    memberId: memberId.present ? memberId.value : this.memberId,
    extrasJson: extrasJson.present ? extrasJson.value : this.extrasJson,
  );
  DbDoseRow copyWithCompanion(DbDosesCompanion data) {
    return DbDoseRow(
      doseId: data.doseId.present ? data.doseId.value : this.doseId,
      drugId: data.drugId.present ? data.drugId.value : this.drugId,
      doseAmountMg: data.doseAmountMg.present
          ? data.doseAmountMg.value
          : this.doseAmountMg,
      timestampH: data.timestampH.present
          ? data.timestampH.value
          : this.timestampH,
      route: data.route.present ? data.route.value : this.route,
      inputUnit: data.inputUnit.present ? data.inputUnit.value : this.inputUnit,
      memberId: data.memberId.present ? data.memberId.value : this.memberId,
      extrasJson: data.extrasJson.present
          ? data.extrasJson.value
          : this.extrasJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbDoseRow(')
          ..write('doseId: $doseId, ')
          ..write('drugId: $drugId, ')
          ..write('doseAmountMg: $doseAmountMg, ')
          ..write('timestampH: $timestampH, ')
          ..write('route: $route, ')
          ..write('inputUnit: $inputUnit, ')
          ..write('memberId: $memberId, ')
          ..write('extrasJson: $extrasJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    doseId,
    drugId,
    doseAmountMg,
    timestampH,
    route,
    inputUnit,
    memberId,
    extrasJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbDoseRow &&
          other.doseId == this.doseId &&
          other.drugId == this.drugId &&
          other.doseAmountMg == this.doseAmountMg &&
          other.timestampH == this.timestampH &&
          other.route == this.route &&
          other.inputUnit == this.inputUnit &&
          other.memberId == this.memberId &&
          other.extrasJson == this.extrasJson);
}

class DbDosesCompanion extends UpdateCompanion<DbDoseRow> {
  final Value<String> doseId;
  final Value<String> drugId;
  final Value<double> doseAmountMg;
  final Value<double> timestampH;
  final Value<String> route;
  final Value<String?> inputUnit;
  final Value<String?> memberId;
  final Value<String?> extrasJson;
  final Value<int> rowid;
  const DbDosesCompanion({
    this.doseId = const Value.absent(),
    this.drugId = const Value.absent(),
    this.doseAmountMg = const Value.absent(),
    this.timestampH = const Value.absent(),
    this.route = const Value.absent(),
    this.inputUnit = const Value.absent(),
    this.memberId = const Value.absent(),
    this.extrasJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbDosesCompanion.insert({
    required String doseId,
    required String drugId,
    required double doseAmountMg,
    required double timestampH,
    required String route,
    this.inputUnit = const Value.absent(),
    this.memberId = const Value.absent(),
    this.extrasJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : doseId = Value(doseId),
       drugId = Value(drugId),
       doseAmountMg = Value(doseAmountMg),
       timestampH = Value(timestampH),
       route = Value(route);
  static Insertable<DbDoseRow> custom({
    Expression<String>? doseId,
    Expression<String>? drugId,
    Expression<double>? doseAmountMg,
    Expression<double>? timestampH,
    Expression<String>? route,
    Expression<String>? inputUnit,
    Expression<String>? memberId,
    Expression<String>? extrasJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (doseId != null) 'dose_id': doseId,
      if (drugId != null) 'drug_id': drugId,
      if (doseAmountMg != null) 'dose_amount_mg': doseAmountMg,
      if (timestampH != null) 'timestamp_h': timestampH,
      if (route != null) 'route': route,
      if (inputUnit != null) 'input_unit': inputUnit,
      if (memberId != null) 'member_id': memberId,
      if (extrasJson != null) 'extras_json': extrasJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbDosesCompanion copyWith({
    Value<String>? doseId,
    Value<String>? drugId,
    Value<double>? doseAmountMg,
    Value<double>? timestampH,
    Value<String>? route,
    Value<String?>? inputUnit,
    Value<String?>? memberId,
    Value<String?>? extrasJson,
    Value<int>? rowid,
  }) {
    return DbDosesCompanion(
      doseId: doseId ?? this.doseId,
      drugId: drugId ?? this.drugId,
      doseAmountMg: doseAmountMg ?? this.doseAmountMg,
      timestampH: timestampH ?? this.timestampH,
      route: route ?? this.route,
      inputUnit: inputUnit ?? this.inputUnit,
      memberId: memberId ?? this.memberId,
      extrasJson: extrasJson ?? this.extrasJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (doseId.present) {
      map['dose_id'] = Variable<String>(doseId.value);
    }
    if (drugId.present) {
      map['drug_id'] = Variable<String>(drugId.value);
    }
    if (doseAmountMg.present) {
      map['dose_amount_mg'] = Variable<double>(doseAmountMg.value);
    }
    if (timestampH.present) {
      map['timestamp_h'] = Variable<double>(timestampH.value);
    }
    if (route.present) {
      map['route'] = Variable<String>(route.value);
    }
    if (inputUnit.present) {
      map['input_unit'] = Variable<String>(inputUnit.value);
    }
    if (memberId.present) {
      map['member_id'] = Variable<String>(memberId.value);
    }
    if (extrasJson.present) {
      map['extras_json'] = Variable<String>(extrasJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbDosesCompanion(')
          ..write('doseId: $doseId, ')
          ..write('drugId: $drugId, ')
          ..write('doseAmountMg: $doseAmountMg, ')
          ..write('timestampH: $timestampH, ')
          ..write('route: $route, ')
          ..write('inputUnit: $inputUnit, ')
          ..write('memberId: $memberId, ')
          ..write('extrasJson: $extrasJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbCustomDrugsTable extends DbCustomDrugs
    with TableInfo<$DbCustomDrugsTable, DbCustomDrugRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbCustomDrugsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _drugIdMeta = const VerificationMeta('drugId');
  @override
  late final GeneratedColumn<String> drugId = GeneratedColumn<String>(
    'drug_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _zhNameMeta = const VerificationMeta('zhName');
  @override
  late final GeneratedColumn<String> zhName = GeneratedColumn<String>(
    'zh_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [drugId, name, zhName, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_custom_drugs';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbCustomDrugRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('drug_id')) {
      context.handle(
        _drugIdMeta,
        drugId.isAcceptableOrUnknown(data['drug_id']!, _drugIdMeta),
      );
    } else if (isInserting) {
      context.missing(_drugIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('zh_name')) {
      context.handle(
        _zhNameMeta,
        zhName.isAcceptableOrUnknown(data['zh_name']!, _zhNameMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {drugId};
  @override
  DbCustomDrugRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbCustomDrugRow(
      drugId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      zhName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}zh_name'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbCustomDrugsTable createAlias(String alias) {
    return $DbCustomDrugsTable(attachedDatabase, alias);
  }
}

class DbCustomDrugRow extends DataClass implements Insertable<DbCustomDrugRow> {
  final String drugId;
  final String name;
  final String? zhName;
  final String payloadJson;
  const DbCustomDrugRow({
    required this.drugId,
    required this.name,
    this.zhName,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['drug_id'] = Variable<String>(drugId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || zhName != null) {
      map['zh_name'] = Variable<String>(zhName);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbCustomDrugsCompanion toCompanion(bool nullToAbsent) {
    return DbCustomDrugsCompanion(
      drugId: Value(drugId),
      name: Value(name),
      zhName: zhName == null && nullToAbsent
          ? const Value.absent()
          : Value(zhName),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbCustomDrugRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbCustomDrugRow(
      drugId: serializer.fromJson<String>(json['drugId']),
      name: serializer.fromJson<String>(json['name']),
      zhName: serializer.fromJson<String?>(json['zhName']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'drugId': serializer.toJson<String>(drugId),
      'name': serializer.toJson<String>(name),
      'zhName': serializer.toJson<String?>(zhName),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbCustomDrugRow copyWith({
    String? drugId,
    String? name,
    Value<String?> zhName = const Value.absent(),
    String? payloadJson,
  }) => DbCustomDrugRow(
    drugId: drugId ?? this.drugId,
    name: name ?? this.name,
    zhName: zhName.present ? zhName.value : this.zhName,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DbCustomDrugRow copyWithCompanion(DbCustomDrugsCompanion data) {
    return DbCustomDrugRow(
      drugId: data.drugId.present ? data.drugId.value : this.drugId,
      name: data.name.present ? data.name.value : this.name,
      zhName: data.zhName.present ? data.zhName.value : this.zhName,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbCustomDrugRow(')
          ..write('drugId: $drugId, ')
          ..write('name: $name, ')
          ..write('zhName: $zhName, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(drugId, name, zhName, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbCustomDrugRow &&
          other.drugId == this.drugId &&
          other.name == this.name &&
          other.zhName == this.zhName &&
          other.payloadJson == this.payloadJson);
}

class DbCustomDrugsCompanion extends UpdateCompanion<DbCustomDrugRow> {
  final Value<String> drugId;
  final Value<String> name;
  final Value<String?> zhName;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbCustomDrugsCompanion({
    this.drugId = const Value.absent(),
    this.name = const Value.absent(),
    this.zhName = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbCustomDrugsCompanion.insert({
    required String drugId,
    required String name,
    this.zhName = const Value.absent(),
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : drugId = Value(drugId),
       name = Value(name),
       payloadJson = Value(payloadJson);
  static Insertable<DbCustomDrugRow> custom({
    Expression<String>? drugId,
    Expression<String>? name,
    Expression<String>? zhName,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (drugId != null) 'drug_id': drugId,
      if (name != null) 'name': name,
      if (zhName != null) 'zh_name': zhName,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbCustomDrugsCompanion copyWith({
    Value<String>? drugId,
    Value<String>? name,
    Value<String?>? zhName,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbCustomDrugsCompanion(
      drugId: drugId ?? this.drugId,
      name: name ?? this.name,
      zhName: zhName ?? this.zhName,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (drugId.present) {
      map['drug_id'] = Variable<String>(drugId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (zhName.present) {
      map['zh_name'] = Variable<String>(zhName.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbCustomDrugsCompanion(')
          ..write('drugId: $drugId, ')
          ..write('name: $name, ')
          ..write('zhName: $zhName, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbCustomDrugSetsTable extends DbCustomDrugSets
    with TableInfo<$DbCustomDrugSetsTable, DbCustomDrugSetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbCustomDrugSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _setNameMeta = const VerificationMeta(
    'setName',
  );
  @override
  late final GeneratedColumn<String> setName = GeneratedColumn<String>(
    'set_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [setName, payloadJson];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_custom_drug_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbCustomDrugSetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('set_name')) {
      context.handle(
        _setNameMeta,
        setName.isAcceptableOrUnknown(data['set_name']!, _setNameMeta),
      );
    } else if (isInserting) {
      context.missing(_setNameMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {setName};
  @override
  DbCustomDrugSetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbCustomDrugSetRow(
      setName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_name'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbCustomDrugSetsTable createAlias(String alias) {
    return $DbCustomDrugSetsTable(attachedDatabase, alias);
  }
}

class DbCustomDrugSetRow extends DataClass
    implements Insertable<DbCustomDrugSetRow> {
  final String setName;
  final String payloadJson;
  const DbCustomDrugSetRow({required this.setName, required this.payloadJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['set_name'] = Variable<String>(setName);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbCustomDrugSetsCompanion toCompanion(bool nullToAbsent) {
    return DbCustomDrugSetsCompanion(
      setName: Value(setName),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbCustomDrugSetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbCustomDrugSetRow(
      setName: serializer.fromJson<String>(json['setName']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'setName': serializer.toJson<String>(setName),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbCustomDrugSetRow copyWith({String? setName, String? payloadJson}) =>
      DbCustomDrugSetRow(
        setName: setName ?? this.setName,
        payloadJson: payloadJson ?? this.payloadJson,
      );
  DbCustomDrugSetRow copyWithCompanion(DbCustomDrugSetsCompanion data) {
    return DbCustomDrugSetRow(
      setName: data.setName.present ? data.setName.value : this.setName,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbCustomDrugSetRow(')
          ..write('setName: $setName, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(setName, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbCustomDrugSetRow &&
          other.setName == this.setName &&
          other.payloadJson == this.payloadJson);
}

class DbCustomDrugSetsCompanion extends UpdateCompanion<DbCustomDrugSetRow> {
  final Value<String> setName;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbCustomDrugSetsCompanion({
    this.setName = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbCustomDrugSetsCompanion.insert({
    required String setName,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : setName = Value(setName),
       payloadJson = Value(payloadJson);
  static Insertable<DbCustomDrugSetRow> custom({
    Expression<String>? setName,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (setName != null) 'set_name': setName,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbCustomDrugSetsCompanion copyWith({
    Value<String>? setName,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbCustomDrugSetsCompanion(
      setName: setName ?? this.setName,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (setName.present) {
      map['set_name'] = Variable<String>(setName.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbCustomDrugSetsCompanion(')
          ..write('setName: $setName, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbPlansTable extends DbPlans with TableInfo<$DbPlansTable, DbPlanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbPlansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drugIdMeta = const VerificationMeta('drugId');
  @override
  late final GeneratedColumn<String> drugId = GeneratedColumn<String>(
    'drug_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reminderEnabledMeta = const VerificationMeta(
    'reminderEnabled',
  );
  @override
  late final GeneratedColumn<bool> reminderEnabled = GeneratedColumn<bool>(
    'reminder_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reminder_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    drugId,
    reminderEnabled,
    updatedAt,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_plans';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbPlanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('drug_id')) {
      context.handle(
        _drugIdMeta,
        drugId.isAcceptableOrUnknown(data['drug_id']!, _drugIdMeta),
      );
    } else if (isInserting) {
      context.missing(_drugIdMeta);
    }
    if (data.containsKey('reminder_enabled')) {
      context.handle(
        _reminderEnabledMeta,
        reminderEnabled.isAcceptableOrUnknown(
          data['reminder_enabled']!,
          _reminderEnabledMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbPlanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbPlanRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      drugId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_id'],
      )!,
      reminderEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reminder_enabled'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbPlansTable createAlias(String alias) {
    return $DbPlansTable(attachedDatabase, alias);
  }
}

class DbPlanRow extends DataClass implements Insertable<DbPlanRow> {
  final String id;
  final String name;
  final String drugId;
  final bool reminderEnabled;
  final String updatedAt;
  final String payloadJson;
  const DbPlanRow({
    required this.id,
    required this.name,
    required this.drugId,
    required this.reminderEnabled,
    required this.updatedAt,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['drug_id'] = Variable<String>(drugId);
    map['reminder_enabled'] = Variable<bool>(reminderEnabled);
    map['updated_at'] = Variable<String>(updatedAt);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbPlansCompanion toCompanion(bool nullToAbsent) {
    return DbPlansCompanion(
      id: Value(id),
      name: Value(name),
      drugId: Value(drugId),
      reminderEnabled: Value(reminderEnabled),
      updatedAt: Value(updatedAt),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbPlanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbPlanRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      drugId: serializer.fromJson<String>(json['drugId']),
      reminderEnabled: serializer.fromJson<bool>(json['reminderEnabled']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'drugId': serializer.toJson<String>(drugId),
      'reminderEnabled': serializer.toJson<bool>(reminderEnabled),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbPlanRow copyWith({
    String? id,
    String? name,
    String? drugId,
    bool? reminderEnabled,
    String? updatedAt,
    String? payloadJson,
  }) => DbPlanRow(
    id: id ?? this.id,
    name: name ?? this.name,
    drugId: drugId ?? this.drugId,
    reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    updatedAt: updatedAt ?? this.updatedAt,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DbPlanRow copyWithCompanion(DbPlansCompanion data) {
    return DbPlanRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      drugId: data.drugId.present ? data.drugId.value : this.drugId,
      reminderEnabled: data.reminderEnabled.present
          ? data.reminderEnabled.value
          : this.reminderEnabled,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbPlanRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('drugId: $drugId, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, drugId, reminderEnabled, updatedAt, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbPlanRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.drugId == this.drugId &&
          other.reminderEnabled == this.reminderEnabled &&
          other.updatedAt == this.updatedAt &&
          other.payloadJson == this.payloadJson);
}

class DbPlansCompanion extends UpdateCompanion<DbPlanRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> drugId;
  final Value<bool> reminderEnabled;
  final Value<String> updatedAt;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbPlansCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.drugId = const Value.absent(),
    this.reminderEnabled = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbPlansCompanion.insert({
    required String id,
    required String name,
    required String drugId,
    this.reminderEnabled = const Value.absent(),
    required String updatedAt,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       drugId = Value(drugId),
       updatedAt = Value(updatedAt),
       payloadJson = Value(payloadJson);
  static Insertable<DbPlanRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? drugId,
    Expression<bool>? reminderEnabled,
    Expression<String>? updatedAt,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (drugId != null) 'drug_id': drugId,
      if (reminderEnabled != null) 'reminder_enabled': reminderEnabled,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbPlansCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? drugId,
    Value<bool>? reminderEnabled,
    Value<String>? updatedAt,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbPlansCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      drugId: drugId ?? this.drugId,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      updatedAt: updatedAt ?? this.updatedAt,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (drugId.present) {
      map['drug_id'] = Variable<String>(drugId.value);
    }
    if (reminderEnabled.present) {
      map['reminder_enabled'] = Variable<bool>(reminderEnabled.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbPlansCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('drugId: $drugId, ')
          ..write('reminderEnabled: $reminderEnabled, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbFeelingsTable extends DbFeelings
    with TableInfo<$DbFeelingsTable, DbFeelingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbFeelingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeHMeta = const VerificationMeta('timeH');
  @override
  late final GeneratedColumn<double> timeH = GeneratedColumn<double>(
    'time_h',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valenceMeta = const VerificationMeta(
    'valence',
  );
  @override
  late final GeneratedColumn<double> valence = GeneratedColumn<double>(
    'valence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _arousalMeta = const VerificationMeta(
    'arousal',
  );
  @override
  late final GeneratedColumn<double> arousal = GeneratedColumn<double>(
    'arousal',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spreadMeta = const VerificationMeta('spread');
  @override
  late final GeneratedColumn<double> spread = GeneratedColumn<double>(
    'spread',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _memberIdMeta = const VerificationMeta(
    'memberId',
  );
  @override
  late final GeneratedColumn<String> memberId = GeneratedColumn<String>(
    'member_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    timeH,
    valence,
    arousal,
    spread,
    memberId,
    note,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_feelings';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbFeelingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('time_h')) {
      context.handle(
        _timeHMeta,
        timeH.isAcceptableOrUnknown(data['time_h']!, _timeHMeta),
      );
    } else if (isInserting) {
      context.missing(_timeHMeta);
    }
    if (data.containsKey('valence')) {
      context.handle(
        _valenceMeta,
        valence.isAcceptableOrUnknown(data['valence']!, _valenceMeta),
      );
    } else if (isInserting) {
      context.missing(_valenceMeta);
    }
    if (data.containsKey('arousal')) {
      context.handle(
        _arousalMeta,
        arousal.isAcceptableOrUnknown(data['arousal']!, _arousalMeta),
      );
    } else if (isInserting) {
      context.missing(_arousalMeta);
    }
    if (data.containsKey('spread')) {
      context.handle(
        _spreadMeta,
        spread.isAcceptableOrUnknown(data['spread']!, _spreadMeta),
      );
    } else if (isInserting) {
      context.missing(_spreadMeta);
    }
    if (data.containsKey('member_id')) {
      context.handle(
        _memberIdMeta,
        memberId.isAcceptableOrUnknown(data['member_id']!, _memberIdMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbFeelingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbFeelingRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      timeH: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}time_h'],
      )!,
      valence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}valence'],
      )!,
      arousal: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}arousal'],
      )!,
      spread: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}spread'],
      )!,
      memberId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}member_id'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbFeelingsTable createAlias(String alias) {
    return $DbFeelingsTable(attachedDatabase, alias);
  }
}

class DbFeelingRow extends DataClass implements Insertable<DbFeelingRow> {
  final String id;
  final double timeH;
  final double valence;
  final double arousal;
  final double spread;
  final String? memberId;
  final String note;
  final String payloadJson;
  const DbFeelingRow({
    required this.id,
    required this.timeH,
    required this.valence,
    required this.arousal,
    required this.spread,
    this.memberId,
    required this.note,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['time_h'] = Variable<double>(timeH);
    map['valence'] = Variable<double>(valence);
    map['arousal'] = Variable<double>(arousal);
    map['spread'] = Variable<double>(spread);
    if (!nullToAbsent || memberId != null) {
      map['member_id'] = Variable<String>(memberId);
    }
    map['note'] = Variable<String>(note);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbFeelingsCompanion toCompanion(bool nullToAbsent) {
    return DbFeelingsCompanion(
      id: Value(id),
      timeH: Value(timeH),
      valence: Value(valence),
      arousal: Value(arousal),
      spread: Value(spread),
      memberId: memberId == null && nullToAbsent
          ? const Value.absent()
          : Value(memberId),
      note: Value(note),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbFeelingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbFeelingRow(
      id: serializer.fromJson<String>(json['id']),
      timeH: serializer.fromJson<double>(json['timeH']),
      valence: serializer.fromJson<double>(json['valence']),
      arousal: serializer.fromJson<double>(json['arousal']),
      spread: serializer.fromJson<double>(json['spread']),
      memberId: serializer.fromJson<String?>(json['memberId']),
      note: serializer.fromJson<String>(json['note']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'timeH': serializer.toJson<double>(timeH),
      'valence': serializer.toJson<double>(valence),
      'arousal': serializer.toJson<double>(arousal),
      'spread': serializer.toJson<double>(spread),
      'memberId': serializer.toJson<String?>(memberId),
      'note': serializer.toJson<String>(note),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbFeelingRow copyWith({
    String? id,
    double? timeH,
    double? valence,
    double? arousal,
    double? spread,
    Value<String?> memberId = const Value.absent(),
    String? note,
    String? payloadJson,
  }) => DbFeelingRow(
    id: id ?? this.id,
    timeH: timeH ?? this.timeH,
    valence: valence ?? this.valence,
    arousal: arousal ?? this.arousal,
    spread: spread ?? this.spread,
    memberId: memberId.present ? memberId.value : this.memberId,
    note: note ?? this.note,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DbFeelingRow copyWithCompanion(DbFeelingsCompanion data) {
    return DbFeelingRow(
      id: data.id.present ? data.id.value : this.id,
      timeH: data.timeH.present ? data.timeH.value : this.timeH,
      valence: data.valence.present ? data.valence.value : this.valence,
      arousal: data.arousal.present ? data.arousal.value : this.arousal,
      spread: data.spread.present ? data.spread.value : this.spread,
      memberId: data.memberId.present ? data.memberId.value : this.memberId,
      note: data.note.present ? data.note.value : this.note,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbFeelingRow(')
          ..write('id: $id, ')
          ..write('timeH: $timeH, ')
          ..write('valence: $valence, ')
          ..write('arousal: $arousal, ')
          ..write('spread: $spread, ')
          ..write('memberId: $memberId, ')
          ..write('note: $note, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    timeH,
    valence,
    arousal,
    spread,
    memberId,
    note,
    payloadJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbFeelingRow &&
          other.id == this.id &&
          other.timeH == this.timeH &&
          other.valence == this.valence &&
          other.arousal == this.arousal &&
          other.spread == this.spread &&
          other.memberId == this.memberId &&
          other.note == this.note &&
          other.payloadJson == this.payloadJson);
}

class DbFeelingsCompanion extends UpdateCompanion<DbFeelingRow> {
  final Value<String> id;
  final Value<double> timeH;
  final Value<double> valence;
  final Value<double> arousal;
  final Value<double> spread;
  final Value<String?> memberId;
  final Value<String> note;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbFeelingsCompanion({
    this.id = const Value.absent(),
    this.timeH = const Value.absent(),
    this.valence = const Value.absent(),
    this.arousal = const Value.absent(),
    this.spread = const Value.absent(),
    this.memberId = const Value.absent(),
    this.note = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbFeelingsCompanion.insert({
    required String id,
    required double timeH,
    required double valence,
    required double arousal,
    required double spread,
    this.memberId = const Value.absent(),
    this.note = const Value.absent(),
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       timeH = Value(timeH),
       valence = Value(valence),
       arousal = Value(arousal),
       spread = Value(spread),
       payloadJson = Value(payloadJson);
  static Insertable<DbFeelingRow> custom({
    Expression<String>? id,
    Expression<double>? timeH,
    Expression<double>? valence,
    Expression<double>? arousal,
    Expression<double>? spread,
    Expression<String>? memberId,
    Expression<String>? note,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (timeH != null) 'time_h': timeH,
      if (valence != null) 'valence': valence,
      if (arousal != null) 'arousal': arousal,
      if (spread != null) 'spread': spread,
      if (memberId != null) 'member_id': memberId,
      if (note != null) 'note': note,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbFeelingsCompanion copyWith({
    Value<String>? id,
    Value<double>? timeH,
    Value<double>? valence,
    Value<double>? arousal,
    Value<double>? spread,
    Value<String?>? memberId,
    Value<String>? note,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbFeelingsCompanion(
      id: id ?? this.id,
      timeH: timeH ?? this.timeH,
      valence: valence ?? this.valence,
      arousal: arousal ?? this.arousal,
      spread: spread ?? this.spread,
      memberId: memberId ?? this.memberId,
      note: note ?? this.note,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (timeH.present) {
      map['time_h'] = Variable<double>(timeH.value);
    }
    if (valence.present) {
      map['valence'] = Variable<double>(valence.value);
    }
    if (arousal.present) {
      map['arousal'] = Variable<double>(arousal.value);
    }
    if (spread.present) {
      map['spread'] = Variable<double>(spread.value);
    }
    if (memberId.present) {
      map['member_id'] = Variable<String>(memberId.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbFeelingsCompanion(')
          ..write('id: $id, ')
          ..write('timeH: $timeH, ')
          ..write('valence: $valence, ')
          ..write('arousal: $arousal, ')
          ..write('spread: $spread, ')
          ..write('memberId: $memberId, ')
          ..write('note: $note, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbInventoryItemsTable extends DbInventoryItems
    with TableInfo<$DbInventoryItemsTable, DbInventoryItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbInventoryItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drugIdMeta = const VerificationMeta('drugId');
  @override
  late final GeneratedColumn<String> drugId = GeneratedColumn<String>(
    'drug_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _drugNameMeta = const VerificationMeta(
    'drugName',
  );
  @override
  late final GeneratedColumn<String> drugName = GeneratedColumn<String>(
    'drug_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<double> quantity = GeneratedColumn<double>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    drugId,
    drugName,
    quantity,
    unit,
    updatedAt,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_inventory_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbInventoryItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('drug_id')) {
      context.handle(
        _drugIdMeta,
        drugId.isAcceptableOrUnknown(data['drug_id']!, _drugIdMeta),
      );
    } else if (isInserting) {
      context.missing(_drugIdMeta);
    }
    if (data.containsKey('drug_name')) {
      context.handle(
        _drugNameMeta,
        drugName.isAcceptableOrUnknown(data['drug_name']!, _drugNameMeta),
      );
    } else if (isInserting) {
      context.missing(_drugNameMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbInventoryItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbInventoryItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      drugId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_id'],
      )!,
      drugName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drug_name'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}quantity'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
    );
  }

  @override
  $DbInventoryItemsTable createAlias(String alias) {
    return $DbInventoryItemsTable(attachedDatabase, alias);
  }
}

class DbInventoryItemRow extends DataClass
    implements Insertable<DbInventoryItemRow> {
  final String id;
  final String drugId;
  final String drugName;
  final double quantity;
  final String unit;
  final String updatedAt;
  final String payloadJson;
  const DbInventoryItemRow({
    required this.id,
    required this.drugId,
    required this.drugName,
    required this.quantity,
    required this.unit,
    required this.updatedAt,
    required this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['drug_id'] = Variable<String>(drugId);
    map['drug_name'] = Variable<String>(drugName);
    map['quantity'] = Variable<double>(quantity);
    map['unit'] = Variable<String>(unit);
    map['updated_at'] = Variable<String>(updatedAt);
    map['payload_json'] = Variable<String>(payloadJson);
    return map;
  }

  DbInventoryItemsCompanion toCompanion(bool nullToAbsent) {
    return DbInventoryItemsCompanion(
      id: Value(id),
      drugId: Value(drugId),
      drugName: Value(drugName),
      quantity: Value(quantity),
      unit: Value(unit),
      updatedAt: Value(updatedAt),
      payloadJson: Value(payloadJson),
    );
  }

  factory DbInventoryItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbInventoryItemRow(
      id: serializer.fromJson<String>(json['id']),
      drugId: serializer.fromJson<String>(json['drugId']),
      drugName: serializer.fromJson<String>(json['drugName']),
      quantity: serializer.fromJson<double>(json['quantity']),
      unit: serializer.fromJson<String>(json['unit']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'drugId': serializer.toJson<String>(drugId),
      'drugName': serializer.toJson<String>(drugName),
      'quantity': serializer.toJson<double>(quantity),
      'unit': serializer.toJson<String>(unit),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'payloadJson': serializer.toJson<String>(payloadJson),
    };
  }

  DbInventoryItemRow copyWith({
    String? id,
    String? drugId,
    String? drugName,
    double? quantity,
    String? unit,
    String? updatedAt,
    String? payloadJson,
  }) => DbInventoryItemRow(
    id: id ?? this.id,
    drugId: drugId ?? this.drugId,
    drugName: drugName ?? this.drugName,
    quantity: quantity ?? this.quantity,
    unit: unit ?? this.unit,
    updatedAt: updatedAt ?? this.updatedAt,
    payloadJson: payloadJson ?? this.payloadJson,
  );
  DbInventoryItemRow copyWithCompanion(DbInventoryItemsCompanion data) {
    return DbInventoryItemRow(
      id: data.id.present ? data.id.value : this.id,
      drugId: data.drugId.present ? data.drugId.value : this.drugId,
      drugName: data.drugName.present ? data.drugName.value : this.drugName,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      unit: data.unit.present ? data.unit.value : this.unit,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbInventoryItemRow(')
          ..write('id: $id, ')
          ..write('drugId: $drugId, ')
          ..write('drugName: $drugName, ')
          ..write('quantity: $quantity, ')
          ..write('unit: $unit, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, drugId, drugName, quantity, unit, updatedAt, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbInventoryItemRow &&
          other.id == this.id &&
          other.drugId == this.drugId &&
          other.drugName == this.drugName &&
          other.quantity == this.quantity &&
          other.unit == this.unit &&
          other.updatedAt == this.updatedAt &&
          other.payloadJson == this.payloadJson);
}

class DbInventoryItemsCompanion extends UpdateCompanion<DbInventoryItemRow> {
  final Value<String> id;
  final Value<String> drugId;
  final Value<String> drugName;
  final Value<double> quantity;
  final Value<String> unit;
  final Value<String> updatedAt;
  final Value<String> payloadJson;
  final Value<int> rowid;
  const DbInventoryItemsCompanion({
    this.id = const Value.absent(),
    this.drugId = const Value.absent(),
    this.drugName = const Value.absent(),
    this.quantity = const Value.absent(),
    this.unit = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbInventoryItemsCompanion.insert({
    required String id,
    required String drugId,
    required String drugName,
    required double quantity,
    required String unit,
    required String updatedAt,
    required String payloadJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       drugId = Value(drugId),
       drugName = Value(drugName),
       quantity = Value(quantity),
       unit = Value(unit),
       updatedAt = Value(updatedAt),
       payloadJson = Value(payloadJson);
  static Insertable<DbInventoryItemRow> custom({
    Expression<String>? id,
    Expression<String>? drugId,
    Expression<String>? drugName,
    Expression<double>? quantity,
    Expression<String>? unit,
    Expression<String>? updatedAt,
    Expression<String>? payloadJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (drugId != null) 'drug_id': drugId,
      if (drugName != null) 'drug_name': drugName,
      if (quantity != null) 'quantity': quantity,
      if (unit != null) 'unit': unit,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbInventoryItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? drugId,
    Value<String>? drugName,
    Value<double>? quantity,
    Value<String>? unit,
    Value<String>? updatedAt,
    Value<String>? payloadJson,
    Value<int>? rowid,
  }) {
    return DbInventoryItemsCompanion(
      id: id ?? this.id,
      drugId: drugId ?? this.drugId,
      drugName: drugName ?? this.drugName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      updatedAt: updatedAt ?? this.updatedAt,
      payloadJson: payloadJson ?? this.payloadJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (drugId.present) {
      map['drug_id'] = Variable<String>(drugId.value);
    }
    if (drugName.present) {
      map['drug_name'] = Variable<String>(drugName.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<double>(quantity.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbInventoryItemsCompanion(')
          ..write('id: $id, ')
          ..write('drugId: $drugId, ')
          ..write('drugName: $drugName, ')
          ..write('quantity: $quantity, ')
          ..write('unit: $unit, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbSubstanceColorsTable extends DbSubstanceColors
    with TableInfo<$DbSubstanceColorsTable, DbSubstanceColorRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbSubstanceColorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _substanceKeyMeta = const VerificationMeta(
    'substanceKey',
  );
  @override
  late final GeneratedColumn<String> substanceKey = GeneratedColumn<String>(
    'substance_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hexColorMeta = const VerificationMeta(
    'hexColor',
  );
  @override
  late final GeneratedColumn<String> hexColor = GeneratedColumn<String>(
    'hex_color',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [substanceKey, hexColor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_substance_colors';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbSubstanceColorRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('substance_key')) {
      context.handle(
        _substanceKeyMeta,
        substanceKey.isAcceptableOrUnknown(
          data['substance_key']!,
          _substanceKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_substanceKeyMeta);
    }
    if (data.containsKey('hex_color')) {
      context.handle(
        _hexColorMeta,
        hexColor.isAcceptableOrUnknown(data['hex_color']!, _hexColorMeta),
      );
    } else if (isInserting) {
      context.missing(_hexColorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {substanceKey};
  @override
  DbSubstanceColorRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbSubstanceColorRow(
      substanceKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}substance_key'],
      )!,
      hexColor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hex_color'],
      )!,
    );
  }

  @override
  $DbSubstanceColorsTable createAlias(String alias) {
    return $DbSubstanceColorsTable(attachedDatabase, alias);
  }
}

class DbSubstanceColorRow extends DataClass
    implements Insertable<DbSubstanceColorRow> {
  final String substanceKey;
  final String hexColor;
  const DbSubstanceColorRow({
    required this.substanceKey,
    required this.hexColor,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['substance_key'] = Variable<String>(substanceKey);
    map['hex_color'] = Variable<String>(hexColor);
    return map;
  }

  DbSubstanceColorsCompanion toCompanion(bool nullToAbsent) {
    return DbSubstanceColorsCompanion(
      substanceKey: Value(substanceKey),
      hexColor: Value(hexColor),
    );
  }

  factory DbSubstanceColorRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbSubstanceColorRow(
      substanceKey: serializer.fromJson<String>(json['substanceKey']),
      hexColor: serializer.fromJson<String>(json['hexColor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'substanceKey': serializer.toJson<String>(substanceKey),
      'hexColor': serializer.toJson<String>(hexColor),
    };
  }

  DbSubstanceColorRow copyWith({String? substanceKey, String? hexColor}) =>
      DbSubstanceColorRow(
        substanceKey: substanceKey ?? this.substanceKey,
        hexColor: hexColor ?? this.hexColor,
      );
  DbSubstanceColorRow copyWithCompanion(DbSubstanceColorsCompanion data) {
    return DbSubstanceColorRow(
      substanceKey: data.substanceKey.present
          ? data.substanceKey.value
          : this.substanceKey,
      hexColor: data.hexColor.present ? data.hexColor.value : this.hexColor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbSubstanceColorRow(')
          ..write('substanceKey: $substanceKey, ')
          ..write('hexColor: $hexColor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(substanceKey, hexColor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbSubstanceColorRow &&
          other.substanceKey == this.substanceKey &&
          other.hexColor == this.hexColor);
}

class DbSubstanceColorsCompanion extends UpdateCompanion<DbSubstanceColorRow> {
  final Value<String> substanceKey;
  final Value<String> hexColor;
  final Value<int> rowid;
  const DbSubstanceColorsCompanion({
    this.substanceKey = const Value.absent(),
    this.hexColor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbSubstanceColorsCompanion.insert({
    required String substanceKey,
    required String hexColor,
    this.rowid = const Value.absent(),
  }) : substanceKey = Value(substanceKey),
       hexColor = Value(hexColor);
  static Insertable<DbSubstanceColorRow> custom({
    Expression<String>? substanceKey,
    Expression<String>? hexColor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (substanceKey != null) 'substance_key': substanceKey,
      if (hexColor != null) 'hex_color': hexColor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbSubstanceColorsCompanion copyWith({
    Value<String>? substanceKey,
    Value<String>? hexColor,
    Value<int>? rowid,
  }) {
    return DbSubstanceColorsCompanion(
      substanceKey: substanceKey ?? this.substanceKey,
      hexColor: hexColor ?? this.hexColor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (substanceKey.present) {
      map['substance_key'] = Variable<String>(substanceKey.value);
    }
    if (hexColor.present) {
      map['hex_color'] = Variable<String>(hexColor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbSubstanceColorsCompanion(')
          ..write('substanceKey: $substanceKey, ')
          ..write('hexColor: $hexColor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbReminderNotifiedSlotsTable extends DbReminderNotifiedSlots
    with TableInfo<$DbReminderNotifiedSlotsTable, DbReminderNotifiedSlotRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbReminderNotifiedSlotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _slotKeyMeta = const VerificationMeta(
    'slotKey',
  );
  @override
  late final GeneratedColumn<String> slotKey = GeneratedColumn<String>(
    'slot_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notifiedAtMsMeta = const VerificationMeta(
    'notifiedAtMs',
  );
  @override
  late final GeneratedColumn<int> notifiedAtMs = GeneratedColumn<int>(
    'notified_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [slotKey, notifiedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_reminder_notified_slots';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbReminderNotifiedSlotRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('slot_key')) {
      context.handle(
        _slotKeyMeta,
        slotKey.isAcceptableOrUnknown(data['slot_key']!, _slotKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_slotKeyMeta);
    }
    if (data.containsKey('notified_at_ms')) {
      context.handle(
        _notifiedAtMsMeta,
        notifiedAtMs.isAcceptableOrUnknown(
          data['notified_at_ms']!,
          _notifiedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_notifiedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {slotKey};
  @override
  DbReminderNotifiedSlotRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbReminderNotifiedSlotRow(
      slotKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slot_key'],
      )!,
      notifiedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}notified_at_ms'],
      )!,
    );
  }

  @override
  $DbReminderNotifiedSlotsTable createAlias(String alias) {
    return $DbReminderNotifiedSlotsTable(attachedDatabase, alias);
  }
}

class DbReminderNotifiedSlotRow extends DataClass
    implements Insertable<DbReminderNotifiedSlotRow> {
  final String slotKey;
  final int notifiedAtMs;
  const DbReminderNotifiedSlotRow({
    required this.slotKey,
    required this.notifiedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['slot_key'] = Variable<String>(slotKey);
    map['notified_at_ms'] = Variable<int>(notifiedAtMs);
    return map;
  }

  DbReminderNotifiedSlotsCompanion toCompanion(bool nullToAbsent) {
    return DbReminderNotifiedSlotsCompanion(
      slotKey: Value(slotKey),
      notifiedAtMs: Value(notifiedAtMs),
    );
  }

  factory DbReminderNotifiedSlotRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbReminderNotifiedSlotRow(
      slotKey: serializer.fromJson<String>(json['slotKey']),
      notifiedAtMs: serializer.fromJson<int>(json['notifiedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'slotKey': serializer.toJson<String>(slotKey),
      'notifiedAtMs': serializer.toJson<int>(notifiedAtMs),
    };
  }

  DbReminderNotifiedSlotRow copyWith({String? slotKey, int? notifiedAtMs}) =>
      DbReminderNotifiedSlotRow(
        slotKey: slotKey ?? this.slotKey,
        notifiedAtMs: notifiedAtMs ?? this.notifiedAtMs,
      );
  DbReminderNotifiedSlotRow copyWithCompanion(
    DbReminderNotifiedSlotsCompanion data,
  ) {
    return DbReminderNotifiedSlotRow(
      slotKey: data.slotKey.present ? data.slotKey.value : this.slotKey,
      notifiedAtMs: data.notifiedAtMs.present
          ? data.notifiedAtMs.value
          : this.notifiedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbReminderNotifiedSlotRow(')
          ..write('slotKey: $slotKey, ')
          ..write('notifiedAtMs: $notifiedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(slotKey, notifiedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbReminderNotifiedSlotRow &&
          other.slotKey == this.slotKey &&
          other.notifiedAtMs == this.notifiedAtMs);
}

class DbReminderNotifiedSlotsCompanion
    extends UpdateCompanion<DbReminderNotifiedSlotRow> {
  final Value<String> slotKey;
  final Value<int> notifiedAtMs;
  final Value<int> rowid;
  const DbReminderNotifiedSlotsCompanion({
    this.slotKey = const Value.absent(),
    this.notifiedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbReminderNotifiedSlotsCompanion.insert({
    required String slotKey,
    required int notifiedAtMs,
    this.rowid = const Value.absent(),
  }) : slotKey = Value(slotKey),
       notifiedAtMs = Value(notifiedAtMs);
  static Insertable<DbReminderNotifiedSlotRow> custom({
    Expression<String>? slotKey,
    Expression<int>? notifiedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (slotKey != null) 'slot_key': slotKey,
      if (notifiedAtMs != null) 'notified_at_ms': notifiedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbReminderNotifiedSlotsCompanion copyWith({
    Value<String>? slotKey,
    Value<int>? notifiedAtMs,
    Value<int>? rowid,
  }) {
    return DbReminderNotifiedSlotsCompanion(
      slotKey: slotKey ?? this.slotKey,
      notifiedAtMs: notifiedAtMs ?? this.notifiedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (slotKey.present) {
      map['slot_key'] = Variable<String>(slotKey.value);
    }
    if (notifiedAtMs.present) {
      map['notified_at_ms'] = Variable<int>(notifiedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbReminderNotifiedSlotsCompanion(')
          ..write('slotKey: $slotKey, ')
          ..write('notifiedAtMs: $notifiedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DbEncryptedKvTable extends DbEncryptedKv
    with TableInfo<$DbEncryptedKvTable, DbEncryptedKvRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DbEncryptedKvTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'db_encrypted_kv';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbEncryptedKvRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  DbEncryptedKvRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbEncryptedKvRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $DbEncryptedKvTable createAlias(String alias) {
    return $DbEncryptedKvTable(attachedDatabase, alias);
  }
}

class DbEncryptedKvRow extends DataClass
    implements Insertable<DbEncryptedKvRow> {
  final String key;
  final String value;
  final int updatedAtMs;
  const DbEncryptedKvRow({
    required this.key,
    required this.value,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  DbEncryptedKvCompanion toCompanion(bool nullToAbsent) {
    return DbEncryptedKvCompanion(
      key: Value(key),
      value: Value(value),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory DbEncryptedKvRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbEncryptedKvRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  DbEncryptedKvRow copyWith({String? key, String? value, int? updatedAtMs}) =>
      DbEncryptedKvRow(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      );
  DbEncryptedKvRow copyWithCompanion(DbEncryptedKvCompanion data) {
    return DbEncryptedKvRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbEncryptedKvRow(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbEncryptedKvRow &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAtMs == this.updatedAtMs);
}

class DbEncryptedKvCompanion extends UpdateCompanion<DbEncryptedKvRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const DbEncryptedKvCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DbEncryptedKvCompanion.insert({
    required String key,
    required String value,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<DbEncryptedKvRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DbEncryptedKvCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return DbEncryptedKvCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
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
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DbEncryptedKvCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ValenceDatabase extends GeneratedDatabase {
  _$ValenceDatabase(QueryExecutor e) : super(e);
  $ValenceDatabaseManager get managers => $ValenceDatabaseManager(this);
  late final $DbUserProfilesTable dbUserProfiles = $DbUserProfilesTable(this);
  late final $DbLabResultsTable dbLabResults = $DbLabResultsTable(this);
  late final $DbDosesTable dbDoses = $DbDosesTable(this);
  late final $DbCustomDrugsTable dbCustomDrugs = $DbCustomDrugsTable(this);
  late final $DbCustomDrugSetsTable dbCustomDrugSets = $DbCustomDrugSetsTable(
    this,
  );
  late final $DbPlansTable dbPlans = $DbPlansTable(this);
  late final $DbFeelingsTable dbFeelings = $DbFeelingsTable(this);
  late final $DbInventoryItemsTable dbInventoryItems = $DbInventoryItemsTable(
    this,
  );
  late final $DbSubstanceColorsTable dbSubstanceColors =
      $DbSubstanceColorsTable(this);
  late final $DbReminderNotifiedSlotsTable dbReminderNotifiedSlots =
      $DbReminderNotifiedSlotsTable(this);
  late final $DbEncryptedKvTable dbEncryptedKv = $DbEncryptedKvTable(this);
  late final Index idxLabResultsDrugTime = Index(
    'idx_lab_results_drug_time',
    'CREATE INDEX idx_lab_results_drug_time ON db_lab_results (drug_id, time_h)',
  );
  late final Index idxDosesTimestamp = Index(
    'idx_doses_timestamp',
    'CREATE INDEX idx_doses_timestamp ON db_doses (timestamp_h)',
  );
  late final Index idxDosesDrug = Index(
    'idx_doses_drug',
    'CREATE INDEX idx_doses_drug ON db_doses (drug_id)',
  );
  late final Index idxPlansDrug = Index(
    'idx_plans_drug',
    'CREATE INDEX idx_plans_drug ON db_plans (drug_id)',
  );
  late final Index idxFeelingsTime = Index(
    'idx_feelings_time',
    'CREATE INDEX idx_feelings_time ON db_feelings (time_h)',
  );
  late final Index idxInventoryDrug = Index(
    'idx_inventory_drug',
    'CREATE INDEX idx_inventory_drug ON db_inventory_items (drug_id)',
  );
  late final Index idxNotifiedSlotsTime = Index(
    'idx_notified_slots_time',
    'CREATE INDEX idx_notified_slots_time ON db_reminder_notified_slots (notified_at_ms)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    dbUserProfiles,
    dbLabResults,
    dbDoses,
    dbCustomDrugs,
    dbCustomDrugSets,
    dbPlans,
    dbFeelings,
    dbInventoryItems,
    dbSubstanceColors,
    dbReminderNotifiedSlots,
    dbEncryptedKv,
    idxLabResultsDrugTime,
    idxDosesTimestamp,
    idxDosesDrug,
    idxPlansDrug,
    idxFeelingsTime,
    idxInventoryDrug,
    idxNotifiedSlotsTime,
  ];
}

typedef $$DbUserProfilesTableCreateCompanionBuilder =
    DbUserProfilesCompanion Function({
      Value<int> id,
      required double weightKg,
      required String calibrationModel,
      required int updatedAtMs,
    });
typedef $$DbUserProfilesTableUpdateCompanionBuilder =
    DbUserProfilesCompanion Function({
      Value<int> id,
      Value<double> weightKg,
      Value<String> calibrationModel,
      Value<int> updatedAtMs,
    });

class $$DbUserProfilesTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbUserProfilesTable> {
  $$DbUserProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get calibrationModel => $composableBuilder(
    column: $table.calibrationModel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbUserProfilesTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbUserProfilesTable> {
  $$DbUserProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weightKg => $composableBuilder(
    column: $table.weightKg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get calibrationModel => $composableBuilder(
    column: $table.calibrationModel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbUserProfilesTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbUserProfilesTable> {
  $$DbUserProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get weightKg =>
      $composableBuilder(column: $table.weightKg, builder: (column) => column);

  GeneratedColumn<String> get calibrationModel => $composableBuilder(
    column: $table.calibrationModel,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$DbUserProfilesTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbUserProfilesTable,
          DbUserProfileRow,
          $$DbUserProfilesTableFilterComposer,
          $$DbUserProfilesTableOrderingComposer,
          $$DbUserProfilesTableAnnotationComposer,
          $$DbUserProfilesTableCreateCompanionBuilder,
          $$DbUserProfilesTableUpdateCompanionBuilder,
          (
            DbUserProfileRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbUserProfilesTable,
              DbUserProfileRow
            >,
          ),
          DbUserProfileRow,
          PrefetchHooks Function()
        > {
  $$DbUserProfilesTableTableManager(
    _$ValenceDatabase db,
    $DbUserProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbUserProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbUserProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbUserProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<double> weightKg = const Value.absent(),
                Value<String> calibrationModel = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => DbUserProfilesCompanion(
                id: id,
                weightKg: weightKg,
                calibrationModel: calibrationModel,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required double weightKg,
                required String calibrationModel,
                required int updatedAtMs,
              }) => DbUserProfilesCompanion.insert(
                id: id,
                weightKg: weightKg,
                calibrationModel: calibrationModel,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbUserProfilesTable, DbUserProfileRow>(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbUserProfilesTable,
                    DbUserProfileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbUserProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbUserProfilesTable,
      DbUserProfileRow,
      $$DbUserProfilesTableFilterComposer,
      $$DbUserProfilesTableOrderingComposer,
      $$DbUserProfilesTableAnnotationComposer,
      $$DbUserProfilesTableCreateCompanionBuilder,
      $$DbUserProfilesTableUpdateCompanionBuilder,
      (
        DbUserProfileRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbUserProfilesTable,
          DbUserProfileRow
        >,
      ),
      DbUserProfileRow,
      PrefetchHooks Function()
    >;
typedef $$DbLabResultsTableCreateCompanionBuilder =
    DbLabResultsCompanion Function({
      required String id,
      required String drugId,
      required double timeH,
      required double concValue,
      required String unit,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$DbLabResultsTableUpdateCompanionBuilder =
    DbLabResultsCompanion Function({
      Value<String> id,
      Value<String> drugId,
      Value<double> timeH,
      Value<double> concValue,
      Value<String> unit,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$DbLabResultsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbLabResultsTable> {
  $$DbLabResultsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get timeH => $composableBuilder(
    column: $table.timeH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get concValue => $composableBuilder(
    column: $table.concValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbLabResultsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbLabResultsTable> {
  $$DbLabResultsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get timeH => $composableBuilder(
    column: $table.timeH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get concValue => $composableBuilder(
    column: $table.concValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbLabResultsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbLabResultsTable> {
  $$DbLabResultsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get drugId =>
      $composableBuilder(column: $table.drugId, builder: (column) => column);

  GeneratedColumn<double> get timeH =>
      $composableBuilder(column: $table.timeH, builder: (column) => column);

  GeneratedColumn<double> get concValue =>
      $composableBuilder(column: $table.concValue, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbLabResultsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbLabResultsTable,
          DbLabResultRow,
          $$DbLabResultsTableFilterComposer,
          $$DbLabResultsTableOrderingComposer,
          $$DbLabResultsTableAnnotationComposer,
          $$DbLabResultsTableCreateCompanionBuilder,
          $$DbLabResultsTableUpdateCompanionBuilder,
          (
            DbLabResultRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbLabResultsTable,
              DbLabResultRow
            >,
          ),
          DbLabResultRow,
          PrefetchHooks Function()
        > {
  $$DbLabResultsTableTableManager(
    _$ValenceDatabase db,
    $DbLabResultsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbLabResultsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbLabResultsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbLabResultsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> drugId = const Value.absent(),
                Value<double> timeH = const Value.absent(),
                Value<double> concValue = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbLabResultsCompanion(
                id: id,
                drugId: drugId,
                timeH: timeH,
                concValue: concValue,
                unit: unit,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String drugId,
                required double timeH,
                required double concValue,
                required String unit,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbLabResultsCompanion.insert(
                id: id,
                drugId: drugId,
                timeH: timeH,
                concValue: concValue,
                unit: unit,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbLabResultsTable, DbLabResultRow>(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbLabResultsTable,
                    DbLabResultRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbLabResultsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbLabResultsTable,
      DbLabResultRow,
      $$DbLabResultsTableFilterComposer,
      $$DbLabResultsTableOrderingComposer,
      $$DbLabResultsTableAnnotationComposer,
      $$DbLabResultsTableCreateCompanionBuilder,
      $$DbLabResultsTableUpdateCompanionBuilder,
      (
        DbLabResultRow,
        BaseReferences<_$ValenceDatabase, $DbLabResultsTable, DbLabResultRow>,
      ),
      DbLabResultRow,
      PrefetchHooks Function()
    >;
typedef $$DbDosesTableCreateCompanionBuilder = DbDosesCompanion Function({
  required String doseId,
  required String drugId,
  required double doseAmountMg,
  required double timestampH,
  required String route,
  Value<String?> inputUnit,
  Value<String?> memberId,
  Value<String?> extrasJson,
  Value<int> rowid,
});
typedef $$DbDosesTableUpdateCompanionBuilder = DbDosesCompanion Function({
  Value<String> doseId,
  Value<String> drugId,
  Value<double> doseAmountMg,
  Value<double> timestampH,
  Value<String> route,
  Value<String?> inputUnit,
  Value<String?> memberId,
  Value<String?> extrasJson,
  Value<int> rowid,
});

class $$DbDosesTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbDosesTable> {
  $$DbDosesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get doseId => $composableBuilder(
    column: $table.doseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get doseAmountMg => $composableBuilder(
    column: $table.doseAmountMg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get timestampH => $composableBuilder(
    column: $table.timestampH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get route => $composableBuilder(
    column: $table.route,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get inputUnit => $composableBuilder(
    column: $table.inputUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memberId => $composableBuilder(
    column: $table.memberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extrasJson => $composableBuilder(
    column: $table.extrasJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbDosesTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbDosesTable> {
  $$DbDosesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get doseId => $composableBuilder(
    column: $table.doseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get doseAmountMg => $composableBuilder(
    column: $table.doseAmountMg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get timestampH => $composableBuilder(
    column: $table.timestampH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get route => $composableBuilder(
    column: $table.route,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get inputUnit => $composableBuilder(
    column: $table.inputUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memberId => $composableBuilder(
    column: $table.memberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extrasJson => $composableBuilder(
    column: $table.extrasJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbDosesTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbDosesTable> {
  $$DbDosesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get doseId =>
      $composableBuilder(column: $table.doseId, builder: (column) => column);

  GeneratedColumn<String> get drugId =>
      $composableBuilder(column: $table.drugId, builder: (column) => column);

  GeneratedColumn<double> get doseAmountMg => $composableBuilder(
    column: $table.doseAmountMg,
    builder: (column) => column,
  );

  GeneratedColumn<double> get timestampH => $composableBuilder(
    column: $table.timestampH,
    builder: (column) => column,
  );

  GeneratedColumn<String> get route =>
      $composableBuilder(column: $table.route, builder: (column) => column);

  GeneratedColumn<String> get inputUnit =>
      $composableBuilder(column: $table.inputUnit, builder: (column) => column);

  GeneratedColumn<String> get memberId =>
      $composableBuilder(column: $table.memberId, builder: (column) => column);

  GeneratedColumn<String> get extrasJson => $composableBuilder(
    column: $table.extrasJson,
    builder: (column) => column,
  );
}

class $$DbDosesTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbDosesTable,
          DbDoseRow,
          $$DbDosesTableFilterComposer,
          $$DbDosesTableOrderingComposer,
          $$DbDosesTableAnnotationComposer,
          $$DbDosesTableCreateCompanionBuilder,
          $$DbDosesTableUpdateCompanionBuilder,
          (
            DbDoseRow,
            BaseReferences<_$ValenceDatabase, $DbDosesTable, DbDoseRow>,
          ),
          DbDoseRow,
          PrefetchHooks Function()
        > {
  $$DbDosesTableTableManager(_$ValenceDatabase db, $DbDosesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbDosesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbDosesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbDosesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> doseId = const Value.absent(),
                Value<String> drugId = const Value.absent(),
                Value<double> doseAmountMg = const Value.absent(),
                Value<double> timestampH = const Value.absent(),
                Value<String> route = const Value.absent(),
                Value<String?> inputUnit = const Value.absent(),
                Value<String?> memberId = const Value.absent(),
                Value<String?> extrasJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbDosesCompanion(
                doseId: doseId,
                drugId: drugId,
                doseAmountMg: doseAmountMg,
                timestampH: timestampH,
                route: route,
                inputUnit: inputUnit,
                memberId: memberId,
                extrasJson: extrasJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String doseId,
                required String drugId,
                required double doseAmountMg,
                required double timestampH,
                required String route,
                Value<String?> inputUnit = const Value.absent(),
                Value<String?> memberId = const Value.absent(),
                Value<String?> extrasJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbDosesCompanion.insert(
                doseId: doseId,
                drugId: drugId,
                doseAmountMg: doseAmountMg,
                timestampH: timestampH,
                route: route,
                inputUnit: inputUnit,
                memberId: memberId,
                extrasJson: extrasJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbDosesTable, DbDoseRow>(table),
                  BaseReferences<_$ValenceDatabase, $DbDosesTable, DbDoseRow>(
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

typedef $$DbDosesTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbDosesTable,
      DbDoseRow,
      $$DbDosesTableFilterComposer,
      $$DbDosesTableOrderingComposer,
      $$DbDosesTableAnnotationComposer,
      $$DbDosesTableCreateCompanionBuilder,
      $$DbDosesTableUpdateCompanionBuilder,
      (DbDoseRow, BaseReferences<_$ValenceDatabase, $DbDosesTable, DbDoseRow>),
      DbDoseRow,
      PrefetchHooks Function()
    >;
typedef $$DbCustomDrugsTableCreateCompanionBuilder =
    DbCustomDrugsCompanion Function({
      required String drugId,
      required String name,
      Value<String?> zhName,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$DbCustomDrugsTableUpdateCompanionBuilder =
    DbCustomDrugsCompanion Function({
      Value<String> drugId,
      Value<String> name,
      Value<String?> zhName,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$DbCustomDrugsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugsTable> {
  $$DbCustomDrugsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get zhName => $composableBuilder(
    column: $table.zhName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbCustomDrugsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugsTable> {
  $$DbCustomDrugsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get zhName => $composableBuilder(
    column: $table.zhName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbCustomDrugsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugsTable> {
  $$DbCustomDrugsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get drugId =>
      $composableBuilder(column: $table.drugId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get zhName =>
      $composableBuilder(column: $table.zhName, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbCustomDrugsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbCustomDrugsTable,
          DbCustomDrugRow,
          $$DbCustomDrugsTableFilterComposer,
          $$DbCustomDrugsTableOrderingComposer,
          $$DbCustomDrugsTableAnnotationComposer,
          $$DbCustomDrugsTableCreateCompanionBuilder,
          $$DbCustomDrugsTableUpdateCompanionBuilder,
          (
            DbCustomDrugRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbCustomDrugsTable,
              DbCustomDrugRow
            >,
          ),
          DbCustomDrugRow,
          PrefetchHooks Function()
        > {
  $$DbCustomDrugsTableTableManager(
    _$ValenceDatabase db,
    $DbCustomDrugsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbCustomDrugsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbCustomDrugsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbCustomDrugsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> drugId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> zhName = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbCustomDrugsCompanion(
                drugId: drugId,
                name: name,
                zhName: zhName,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String drugId,
                required String name,
                Value<String?> zhName = const Value.absent(),
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbCustomDrugsCompanion.insert(
                drugId: drugId,
                name: name,
                zhName: zhName,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbCustomDrugsTable, DbCustomDrugRow>(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbCustomDrugsTable,
                    DbCustomDrugRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbCustomDrugsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbCustomDrugsTable,
      DbCustomDrugRow,
      $$DbCustomDrugsTableFilterComposer,
      $$DbCustomDrugsTableOrderingComposer,
      $$DbCustomDrugsTableAnnotationComposer,
      $$DbCustomDrugsTableCreateCompanionBuilder,
      $$DbCustomDrugsTableUpdateCompanionBuilder,
      (
        DbCustomDrugRow,
        BaseReferences<_$ValenceDatabase, $DbCustomDrugsTable, DbCustomDrugRow>,
      ),
      DbCustomDrugRow,
      PrefetchHooks Function()
    >;
typedef $$DbCustomDrugSetsTableCreateCompanionBuilder =
    DbCustomDrugSetsCompanion Function({
      required String setName,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$DbCustomDrugSetsTableUpdateCompanionBuilder =
    DbCustomDrugSetsCompanion Function({
      Value<String> setName,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$DbCustomDrugSetsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugSetsTable> {
  $$DbCustomDrugSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get setName => $composableBuilder(
    column: $table.setName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbCustomDrugSetsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugSetsTable> {
  $$DbCustomDrugSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get setName => $composableBuilder(
    column: $table.setName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbCustomDrugSetsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbCustomDrugSetsTable> {
  $$DbCustomDrugSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get setName =>
      $composableBuilder(column: $table.setName, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbCustomDrugSetsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbCustomDrugSetsTable,
          DbCustomDrugSetRow,
          $$DbCustomDrugSetsTableFilterComposer,
          $$DbCustomDrugSetsTableOrderingComposer,
          $$DbCustomDrugSetsTableAnnotationComposer,
          $$DbCustomDrugSetsTableCreateCompanionBuilder,
          $$DbCustomDrugSetsTableUpdateCompanionBuilder,
          (
            DbCustomDrugSetRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbCustomDrugSetsTable,
              DbCustomDrugSetRow
            >,
          ),
          DbCustomDrugSetRow,
          PrefetchHooks Function()
        > {
  $$DbCustomDrugSetsTableTableManager(
    _$ValenceDatabase db,
    $DbCustomDrugSetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbCustomDrugSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbCustomDrugSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbCustomDrugSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> setName = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbCustomDrugSetsCompanion(
                setName: setName,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String setName,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbCustomDrugSetsCompanion.insert(
                setName: setName,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbCustomDrugSetsTable, DbCustomDrugSetRow>(
                    table,
                  ),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbCustomDrugSetsTable,
                    DbCustomDrugSetRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbCustomDrugSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbCustomDrugSetsTable,
      DbCustomDrugSetRow,
      $$DbCustomDrugSetsTableFilterComposer,
      $$DbCustomDrugSetsTableOrderingComposer,
      $$DbCustomDrugSetsTableAnnotationComposer,
      $$DbCustomDrugSetsTableCreateCompanionBuilder,
      $$DbCustomDrugSetsTableUpdateCompanionBuilder,
      (
        DbCustomDrugSetRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbCustomDrugSetsTable,
          DbCustomDrugSetRow
        >,
      ),
      DbCustomDrugSetRow,
      PrefetchHooks Function()
    >;
typedef $$DbPlansTableCreateCompanionBuilder = DbPlansCompanion Function({
  required String id,
  required String name,
  required String drugId,
  Value<bool> reminderEnabled,
  required String updatedAt,
  required String payloadJson,
  Value<int> rowid,
});
typedef $$DbPlansTableUpdateCompanionBuilder = DbPlansCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> drugId,
  Value<bool> reminderEnabled,
  Value<String> updatedAt,
  Value<String> payloadJson,
  Value<int> rowid,
});

class $$DbPlansTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbPlansTable> {
  $$DbPlansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reminderEnabled => $composableBuilder(
    column: $table.reminderEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbPlansTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbPlansTable> {
  $$DbPlansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reminderEnabled => $composableBuilder(
    column: $table.reminderEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbPlansTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbPlansTable> {
  $$DbPlansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get drugId =>
      $composableBuilder(column: $table.drugId, builder: (column) => column);

  GeneratedColumn<bool> get reminderEnabled => $composableBuilder(
    column: $table.reminderEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbPlansTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbPlansTable,
          DbPlanRow,
          $$DbPlansTableFilterComposer,
          $$DbPlansTableOrderingComposer,
          $$DbPlansTableAnnotationComposer,
          $$DbPlansTableCreateCompanionBuilder,
          $$DbPlansTableUpdateCompanionBuilder,
          (
            DbPlanRow,
            BaseReferences<_$ValenceDatabase, $DbPlansTable, DbPlanRow>,
          ),
          DbPlanRow,
          PrefetchHooks Function()
        > {
  $$DbPlansTableTableManager(_$ValenceDatabase db, $DbPlansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbPlansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbPlansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbPlansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> drugId = const Value.absent(),
                Value<bool> reminderEnabled = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbPlansCompanion(
                id: id,
                name: name,
                drugId: drugId,
                reminderEnabled: reminderEnabled,
                updatedAt: updatedAt,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String drugId,
                Value<bool> reminderEnabled = const Value.absent(),
                required String updatedAt,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbPlansCompanion.insert(
                id: id,
                name: name,
                drugId: drugId,
                reminderEnabled: reminderEnabled,
                updatedAt: updatedAt,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbPlansTable, DbPlanRow>(table),
                  BaseReferences<_$ValenceDatabase, $DbPlansTable, DbPlanRow>(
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

typedef $$DbPlansTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbPlansTable,
      DbPlanRow,
      $$DbPlansTableFilterComposer,
      $$DbPlansTableOrderingComposer,
      $$DbPlansTableAnnotationComposer,
      $$DbPlansTableCreateCompanionBuilder,
      $$DbPlansTableUpdateCompanionBuilder,
      (DbPlanRow, BaseReferences<_$ValenceDatabase, $DbPlansTable, DbPlanRow>),
      DbPlanRow,
      PrefetchHooks Function()
    >;
typedef $$DbFeelingsTableCreateCompanionBuilder = DbFeelingsCompanion Function({
  required String id,
  required double timeH,
  required double valence,
  required double arousal,
  required double spread,
  Value<String?> memberId,
  Value<String> note,
  required String payloadJson,
  Value<int> rowid,
});
typedef $$DbFeelingsTableUpdateCompanionBuilder = DbFeelingsCompanion Function({
  Value<String> id,
  Value<double> timeH,
  Value<double> valence,
  Value<double> arousal,
  Value<double> spread,
  Value<String?> memberId,
  Value<String> note,
  Value<String> payloadJson,
  Value<int> rowid,
});

class $$DbFeelingsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbFeelingsTable> {
  $$DbFeelingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get timeH => $composableBuilder(
    column: $table.timeH,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get valence => $composableBuilder(
    column: $table.valence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get arousal => $composableBuilder(
    column: $table.arousal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get spread => $composableBuilder(
    column: $table.spread,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memberId => $composableBuilder(
    column: $table.memberId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbFeelingsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbFeelingsTable> {
  $$DbFeelingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get timeH => $composableBuilder(
    column: $table.timeH,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get valence => $composableBuilder(
    column: $table.valence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get arousal => $composableBuilder(
    column: $table.arousal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get spread => $composableBuilder(
    column: $table.spread,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memberId => $composableBuilder(
    column: $table.memberId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbFeelingsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbFeelingsTable> {
  $$DbFeelingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get timeH =>
      $composableBuilder(column: $table.timeH, builder: (column) => column);

  GeneratedColumn<double> get valence =>
      $composableBuilder(column: $table.valence, builder: (column) => column);

  GeneratedColumn<double> get arousal =>
      $composableBuilder(column: $table.arousal, builder: (column) => column);

  GeneratedColumn<double> get spread =>
      $composableBuilder(column: $table.spread, builder: (column) => column);

  GeneratedColumn<String> get memberId =>
      $composableBuilder(column: $table.memberId, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbFeelingsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbFeelingsTable,
          DbFeelingRow,
          $$DbFeelingsTableFilterComposer,
          $$DbFeelingsTableOrderingComposer,
          $$DbFeelingsTableAnnotationComposer,
          $$DbFeelingsTableCreateCompanionBuilder,
          $$DbFeelingsTableUpdateCompanionBuilder,
          (
            DbFeelingRow,
            BaseReferences<_$ValenceDatabase, $DbFeelingsTable, DbFeelingRow>,
          ),
          DbFeelingRow,
          PrefetchHooks Function()
        > {
  $$DbFeelingsTableTableManager(_$ValenceDatabase db, $DbFeelingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbFeelingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbFeelingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbFeelingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<double> timeH = const Value.absent(),
                Value<double> valence = const Value.absent(),
                Value<double> arousal = const Value.absent(),
                Value<double> spread = const Value.absent(),
                Value<String?> memberId = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbFeelingsCompanion(
                id: id,
                timeH: timeH,
                valence: valence,
                arousal: arousal,
                spread: spread,
                memberId: memberId,
                note: note,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required double timeH,
                required double valence,
                required double arousal,
                required double spread,
                Value<String?> memberId = const Value.absent(),
                Value<String> note = const Value.absent(),
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbFeelingsCompanion.insert(
                id: id,
                timeH: timeH,
                valence: valence,
                arousal: arousal,
                spread: spread,
                memberId: memberId,
                note: note,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbFeelingsTable, DbFeelingRow>(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbFeelingsTable,
                    DbFeelingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbFeelingsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbFeelingsTable,
      DbFeelingRow,
      $$DbFeelingsTableFilterComposer,
      $$DbFeelingsTableOrderingComposer,
      $$DbFeelingsTableAnnotationComposer,
      $$DbFeelingsTableCreateCompanionBuilder,
      $$DbFeelingsTableUpdateCompanionBuilder,
      (
        DbFeelingRow,
        BaseReferences<_$ValenceDatabase, $DbFeelingsTable, DbFeelingRow>,
      ),
      DbFeelingRow,
      PrefetchHooks Function()
    >;
typedef $$DbInventoryItemsTableCreateCompanionBuilder =
    DbInventoryItemsCompanion Function({
      required String id,
      required String drugId,
      required String drugName,
      required double quantity,
      required String unit,
      required String updatedAt,
      required String payloadJson,
      Value<int> rowid,
    });
typedef $$DbInventoryItemsTableUpdateCompanionBuilder =
    DbInventoryItemsCompanion Function({
      Value<String> id,
      Value<String> drugId,
      Value<String> drugName,
      Value<double> quantity,
      Value<String> unit,
      Value<String> updatedAt,
      Value<String> payloadJson,
      Value<int> rowid,
    });

class $$DbInventoryItemsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbInventoryItemsTable> {
  $$DbInventoryItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get drugName => $composableBuilder(
    column: $table.drugName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbInventoryItemsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbInventoryItemsTable> {
  $$DbInventoryItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drugId => $composableBuilder(
    column: $table.drugId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get drugName => $composableBuilder(
    column: $table.drugName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbInventoryItemsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbInventoryItemsTable> {
  $$DbInventoryItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get drugId =>
      $composableBuilder(column: $table.drugId, builder: (column) => column);

  GeneratedColumn<String> get drugName =>
      $composableBuilder(column: $table.drugName, builder: (column) => column);

  GeneratedColumn<double> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$DbInventoryItemsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbInventoryItemsTable,
          DbInventoryItemRow,
          $$DbInventoryItemsTableFilterComposer,
          $$DbInventoryItemsTableOrderingComposer,
          $$DbInventoryItemsTableAnnotationComposer,
          $$DbInventoryItemsTableCreateCompanionBuilder,
          $$DbInventoryItemsTableUpdateCompanionBuilder,
          (
            DbInventoryItemRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbInventoryItemsTable,
              DbInventoryItemRow
            >,
          ),
          DbInventoryItemRow,
          PrefetchHooks Function()
        > {
  $$DbInventoryItemsTableTableManager(
    _$ValenceDatabase db,
    $DbInventoryItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbInventoryItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbInventoryItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbInventoryItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> drugId = const Value.absent(),
                Value<String> drugName = const Value.absent(),
                Value<double> quantity = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbInventoryItemsCompanion(
                id: id,
                drugId: drugId,
                drugName: drugName,
                quantity: quantity,
                unit: unit,
                updatedAt: updatedAt,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String drugId,
                required String drugName,
                required double quantity,
                required String unit,
                required String updatedAt,
                required String payloadJson,
                Value<int> rowid = const Value.absent(),
              }) => DbInventoryItemsCompanion.insert(
                id: id,
                drugId: drugId,
                drugName: drugName,
                quantity: quantity,
                unit: unit,
                updatedAt: updatedAt,
                payloadJson: payloadJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbInventoryItemsTable, DbInventoryItemRow>(
                    table,
                  ),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbInventoryItemsTable,
                    DbInventoryItemRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbInventoryItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbInventoryItemsTable,
      DbInventoryItemRow,
      $$DbInventoryItemsTableFilterComposer,
      $$DbInventoryItemsTableOrderingComposer,
      $$DbInventoryItemsTableAnnotationComposer,
      $$DbInventoryItemsTableCreateCompanionBuilder,
      $$DbInventoryItemsTableUpdateCompanionBuilder,
      (
        DbInventoryItemRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbInventoryItemsTable,
          DbInventoryItemRow
        >,
      ),
      DbInventoryItemRow,
      PrefetchHooks Function()
    >;
typedef $$DbSubstanceColorsTableCreateCompanionBuilder =
    DbSubstanceColorsCompanion Function({
      required String substanceKey,
      required String hexColor,
      Value<int> rowid,
    });
typedef $$DbSubstanceColorsTableUpdateCompanionBuilder =
    DbSubstanceColorsCompanion Function({
      Value<String> substanceKey,
      Value<String> hexColor,
      Value<int> rowid,
    });

class $$DbSubstanceColorsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbSubstanceColorsTable> {
  $$DbSubstanceColorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get substanceKey => $composableBuilder(
    column: $table.substanceKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hexColor => $composableBuilder(
    column: $table.hexColor,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbSubstanceColorsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbSubstanceColorsTable> {
  $$DbSubstanceColorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get substanceKey => $composableBuilder(
    column: $table.substanceKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hexColor => $composableBuilder(
    column: $table.hexColor,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbSubstanceColorsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbSubstanceColorsTable> {
  $$DbSubstanceColorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get substanceKey => $composableBuilder(
    column: $table.substanceKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hexColor =>
      $composableBuilder(column: $table.hexColor, builder: (column) => column);
}

class $$DbSubstanceColorsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbSubstanceColorsTable,
          DbSubstanceColorRow,
          $$DbSubstanceColorsTableFilterComposer,
          $$DbSubstanceColorsTableOrderingComposer,
          $$DbSubstanceColorsTableAnnotationComposer,
          $$DbSubstanceColorsTableCreateCompanionBuilder,
          $$DbSubstanceColorsTableUpdateCompanionBuilder,
          (
            DbSubstanceColorRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbSubstanceColorsTable,
              DbSubstanceColorRow
            >,
          ),
          DbSubstanceColorRow,
          PrefetchHooks Function()
        > {
  $$DbSubstanceColorsTableTableManager(
    _$ValenceDatabase db,
    $DbSubstanceColorsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbSubstanceColorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbSubstanceColorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbSubstanceColorsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> substanceKey = const Value.absent(),
                Value<String> hexColor = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbSubstanceColorsCompanion(
                substanceKey: substanceKey,
                hexColor: hexColor,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String substanceKey,
                required String hexColor,
                Value<int> rowid = const Value.absent(),
              }) => DbSubstanceColorsCompanion.insert(
                substanceKey: substanceKey,
                hexColor: hexColor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbSubstanceColorsTable, DbSubstanceColorRow>(
                    table,
                  ),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbSubstanceColorsTable,
                    DbSubstanceColorRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbSubstanceColorsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbSubstanceColorsTable,
      DbSubstanceColorRow,
      $$DbSubstanceColorsTableFilterComposer,
      $$DbSubstanceColorsTableOrderingComposer,
      $$DbSubstanceColorsTableAnnotationComposer,
      $$DbSubstanceColorsTableCreateCompanionBuilder,
      $$DbSubstanceColorsTableUpdateCompanionBuilder,
      (
        DbSubstanceColorRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbSubstanceColorsTable,
          DbSubstanceColorRow
        >,
      ),
      DbSubstanceColorRow,
      PrefetchHooks Function()
    >;
typedef $$DbReminderNotifiedSlotsTableCreateCompanionBuilder =
    DbReminderNotifiedSlotsCompanion Function({
      required String slotKey,
      required int notifiedAtMs,
      Value<int> rowid,
    });
typedef $$DbReminderNotifiedSlotsTableUpdateCompanionBuilder =
    DbReminderNotifiedSlotsCompanion Function({
      Value<String> slotKey,
      Value<int> notifiedAtMs,
      Value<int> rowid,
    });

class $$DbReminderNotifiedSlotsTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbReminderNotifiedSlotsTable> {
  $$DbReminderNotifiedSlotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get slotKey => $composableBuilder(
    column: $table.slotKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get notifiedAtMs => $composableBuilder(
    column: $table.notifiedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbReminderNotifiedSlotsTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbReminderNotifiedSlotsTable> {
  $$DbReminderNotifiedSlotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get slotKey => $composableBuilder(
    column: $table.slotKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get notifiedAtMs => $composableBuilder(
    column: $table.notifiedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbReminderNotifiedSlotsTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbReminderNotifiedSlotsTable> {
  $$DbReminderNotifiedSlotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get slotKey =>
      $composableBuilder(column: $table.slotKey, builder: (column) => column);

  GeneratedColumn<int> get notifiedAtMs => $composableBuilder(
    column: $table.notifiedAtMs,
    builder: (column) => column,
  );
}

class $$DbReminderNotifiedSlotsTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbReminderNotifiedSlotsTable,
          DbReminderNotifiedSlotRow,
          $$DbReminderNotifiedSlotsTableFilterComposer,
          $$DbReminderNotifiedSlotsTableOrderingComposer,
          $$DbReminderNotifiedSlotsTableAnnotationComposer,
          $$DbReminderNotifiedSlotsTableCreateCompanionBuilder,
          $$DbReminderNotifiedSlotsTableUpdateCompanionBuilder,
          (
            DbReminderNotifiedSlotRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbReminderNotifiedSlotsTable,
              DbReminderNotifiedSlotRow
            >,
          ),
          DbReminderNotifiedSlotRow,
          PrefetchHooks Function()
        > {
  $$DbReminderNotifiedSlotsTableTableManager(
    _$ValenceDatabase db,
    $DbReminderNotifiedSlotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbReminderNotifiedSlotsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$DbReminderNotifiedSlotsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DbReminderNotifiedSlotsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> slotKey = const Value.absent(),
                Value<int> notifiedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbReminderNotifiedSlotsCompanion(
                slotKey: slotKey,
                notifiedAtMs: notifiedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String slotKey,
                required int notifiedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => DbReminderNotifiedSlotsCompanion.insert(
                slotKey: slotKey,
                notifiedAtMs: notifiedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $DbReminderNotifiedSlotsTable,
                    DbReminderNotifiedSlotRow
                  >(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbReminderNotifiedSlotsTable,
                    DbReminderNotifiedSlotRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbReminderNotifiedSlotsTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbReminderNotifiedSlotsTable,
      DbReminderNotifiedSlotRow,
      $$DbReminderNotifiedSlotsTableFilterComposer,
      $$DbReminderNotifiedSlotsTableOrderingComposer,
      $$DbReminderNotifiedSlotsTableAnnotationComposer,
      $$DbReminderNotifiedSlotsTableCreateCompanionBuilder,
      $$DbReminderNotifiedSlotsTableUpdateCompanionBuilder,
      (
        DbReminderNotifiedSlotRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbReminderNotifiedSlotsTable,
          DbReminderNotifiedSlotRow
        >,
      ),
      DbReminderNotifiedSlotRow,
      PrefetchHooks Function()
    >;
typedef $$DbEncryptedKvTableCreateCompanionBuilder =
    DbEncryptedKvCompanion Function({
      required String key,
      required String value,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$DbEncryptedKvTableUpdateCompanionBuilder =
    DbEncryptedKvCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$DbEncryptedKvTableFilterComposer
    extends Composer<_$ValenceDatabase, $DbEncryptedKvTable> {
  $$DbEncryptedKvTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DbEncryptedKvTableOrderingComposer
    extends Composer<_$ValenceDatabase, $DbEncryptedKvTable> {
  $$DbEncryptedKvTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DbEncryptedKvTableAnnotationComposer
    extends Composer<_$ValenceDatabase, $DbEncryptedKvTable> {
  $$DbEncryptedKvTableAnnotationComposer({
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

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$DbEncryptedKvTableTableManager
    extends
        RootTableManager<
          _$ValenceDatabase,
          $DbEncryptedKvTable,
          DbEncryptedKvRow,
          $$DbEncryptedKvTableFilterComposer,
          $$DbEncryptedKvTableOrderingComposer,
          $$DbEncryptedKvTableAnnotationComposer,
          $$DbEncryptedKvTableCreateCompanionBuilder,
          $$DbEncryptedKvTableUpdateCompanionBuilder,
          (
            DbEncryptedKvRow,
            BaseReferences<
              _$ValenceDatabase,
              $DbEncryptedKvTable,
              DbEncryptedKvRow
            >,
          ),
          DbEncryptedKvRow,
          PrefetchHooks Function()
        > {
  $$DbEncryptedKvTableTableManager(
    _$ValenceDatabase db,
    $DbEncryptedKvTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DbEncryptedKvTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DbEncryptedKvTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DbEncryptedKvTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DbEncryptedKvCompanion(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => DbEncryptedKvCompanion.insert(
                key: key,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DbEncryptedKvTable, DbEncryptedKvRow>(table),
                  BaseReferences<
                    _$ValenceDatabase,
                    $DbEncryptedKvTable,
                    DbEncryptedKvRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DbEncryptedKvTableProcessedTableManager =
    ProcessedTableManager<
      _$ValenceDatabase,
      $DbEncryptedKvTable,
      DbEncryptedKvRow,
      $$DbEncryptedKvTableFilterComposer,
      $$DbEncryptedKvTableOrderingComposer,
      $$DbEncryptedKvTableAnnotationComposer,
      $$DbEncryptedKvTableCreateCompanionBuilder,
      $$DbEncryptedKvTableUpdateCompanionBuilder,
      (
        DbEncryptedKvRow,
        BaseReferences<
          _$ValenceDatabase,
          $DbEncryptedKvTable,
          DbEncryptedKvRow
        >,
      ),
      DbEncryptedKvRow,
      PrefetchHooks Function()
    >;

class $ValenceDatabaseManager {
  final _$ValenceDatabase _db;
  $ValenceDatabaseManager(this._db);
  $$DbUserProfilesTableTableManager get dbUserProfiles =>
      $$DbUserProfilesTableTableManager(_db, _db.dbUserProfiles);
  $$DbLabResultsTableTableManager get dbLabResults =>
      $$DbLabResultsTableTableManager(_db, _db.dbLabResults);
  $$DbDosesTableTableManager get dbDoses =>
      $$DbDosesTableTableManager(_db, _db.dbDoses);
  $$DbCustomDrugsTableTableManager get dbCustomDrugs =>
      $$DbCustomDrugsTableTableManager(_db, _db.dbCustomDrugs);
  $$DbCustomDrugSetsTableTableManager get dbCustomDrugSets =>
      $$DbCustomDrugSetsTableTableManager(_db, _db.dbCustomDrugSets);
  $$DbPlansTableTableManager get dbPlans =>
      $$DbPlansTableTableManager(_db, _db.dbPlans);
  $$DbFeelingsTableTableManager get dbFeelings =>
      $$DbFeelingsTableTableManager(_db, _db.dbFeelings);
  $$DbInventoryItemsTableTableManager get dbInventoryItems =>
      $$DbInventoryItemsTableTableManager(_db, _db.dbInventoryItems);
  $$DbSubstanceColorsTableTableManager get dbSubstanceColors =>
      $$DbSubstanceColorsTableTableManager(_db, _db.dbSubstanceColors);
  $$DbReminderNotifiedSlotsTableTableManager get dbReminderNotifiedSlots =>
      $$DbReminderNotifiedSlotsTableTableManager(
        _db,
        _db.dbReminderNotifiedSlots,
      );
  $$DbEncryptedKvTableTableManager get dbEncryptedKv =>
      $$DbEncryptedKvTableTableManager(_db, _db.dbEncryptedKv);
}
