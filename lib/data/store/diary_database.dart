import 'package:drift/drift.dart';

part 'diary_database.g.dart';

/// 분사 기록 한 건이 한 줄. 본문은 `SprayLog.toJson()`(사진 제외)이고,
/// 자주 찾는 값(향수·시각)만 열로 빼 두었습니다. 첨부 사진은 파일로 두고 이름만 적습니다.
@TableIndex(name: 'log_rows_sprayed_at', columns: {#sprayedAt})
@TableIndex(name: 'log_rows_perfume', columns: {#perfumeId})
class LogRows extends Table {
  TextColumn get id => text()();
  TextColumn get perfumeId => text()();

  /// 뿌린 시각(1970년부터의 밀리초).
  IntColumn get sprayedAt => integer()();
  TextColumn get body => text()();
  TextColumn get photoFile => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 직접 등록한 향수와, 지웠지만 기록에 남아 있어 보관한 향수.
class PerfumeRows extends Table {
  TextColumn get id => text()();
  BoolColumn get archived => boolean()();
  IntColumn get position => integer()();
  TextColumn get body => text()();

  @override
  Set<Column> get primaryKey => {id, archived};
}

/// 내 레이어링 조합(앞에 있을수록 최근).
class ComboRows extends Table {
  TextColumn get id => text()();
  IntColumn get position => integer()();
  TextColumn get body => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 내 컬렉션에 담은 향수.
class CollectionRows extends Table {
  TextColumn get perfumeId => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {perfumeId};
}

/// 향수별 병 설정(용량·시작 잔량).
class BottleRows extends Table {
  TextColumn get perfumeId => text()();
  TextColumn get body => text()();

  @override
  Set<Column> get primaryKey => {perfumeId};
}

/// 향수별 '내 병 사진' 파일 이름.
class PerfumePhotoRows extends Table {
  TextColumn get perfumeId => text()();
  TextColumn get file => text()();

  @override
  Set<Column> get primaryKey => {perfumeId};
}

/// 저장소 자체의 상태(옮기기 완료 표시 등).
class MetaRows extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [LogRows, PerfumeRows, ComboRows, CollectionRows, BottleRows, PerfumePhotoRows, MetaRows],
)
class DiaryDatabase extends _$DiaryDatabase {
  DiaryDatabase(super.executor);

  @override
  int get schemaVersion => 1;
}
