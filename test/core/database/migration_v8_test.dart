import 'dart:io';

import 'package:chaerok/core/database/local_database.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_status.dart';
import 'package:chaerok/shared/region/region_code.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  test('v8 스키마: film_roll_places.heritage는 기본값 false이고 저장할 수 있다', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    expect(db.schemaVersion, greaterThanOrEqualTo(8));

    await db
        .into(db.filmRolls)
        .insert(
          FilmRollsCompanion.insert(
            id: 'fr1',
            regionCode: RegionCode.gongju,
            regionName: '공주시',
            title: '공주 필름롤',
            status: FilmRollStatus.inProgress,
            createdAt: DateTime(2026, 11, 13),
            updatedAt: DateTime(2026, 11, 13),
          ),
        );
    FilmRollPlacesCompanion place(String id, {Value<bool>? heritage}) =>
        FilmRollPlacesCompanion.insert(
          id: id,
          filmRollId: 'fr1',
          name: id,
          address: 'a',
          category: 'cat',
          latitude: 36,
          longitude: 126,
          visitOrder: 0,
          heritage: heritage ?? const Value.absent(),
        );
    await db.into(db.filmRollPlaces).insert(place('plain'));
    await db
        .into(db.filmRollPlaces)
        .insert(place('heritage', heritage: const Value(true)));

    final rows = await db.select(db.filmRollPlaces).get();
    expect(rows.firstWhere((r) => r.id == 'plain').heritage, isFalse);
    expect(rows.firstWhere((r) => r.id == 'heritage').heritage, isTrue);
  });

  test('v7 → v8 실제 마이그레이션: 기존 코스 장소는 heritage=false로 남는다', () async {
    final tempDir = await Directory.systemTemp.createTemp('migration_v7_to_v8');
    addTearDown(() => tempDir.delete(recursive: true));
    final dbFile = File('${tempDir.path}/legacy.sqlite');

    final raw = sqlite3.sqlite3.open(dbFile.path);
    raw.execute('''
      CREATE TABLE film_roll_places (
        id TEXT NOT NULL,
        film_roll_id TEXT NOT NULL,
        server_place_id INTEGER NULL,
        external_place_id TEXT NULL,
        name TEXT NOT NULL,
        address TEXT NOT NULL,
        category TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        image_url TEXT NULL,
        visit_order INTEGER NOT NULL,
        is_visited INTEGER NOT NULL DEFAULT 0,
        visited_at INTEGER NULL,
        visit_synced_at INTEGER NULL,
        PRIMARY KEY (id)
      );
    ''');
    raw.execute(
      'INSERT INTO film_roll_places '
      '(id, film_roll_id, name, address, category, latitude, longitude, visit_order) '
      "VALUES ('p1', 'fr1', '공산성', '공주', '역사', 36.46, 127.12, 0)",
    );
    raw.execute('PRAGMA user_version = 7;');
    raw.dispose();

    final db = AppDatabase.forTesting(NativeDatabase(dbFile));
    addTearDown(db.close);

    final row = await db.select(db.filmRollPlaces).getSingle();
    expect(row.heritage, isFalse);

    await (db.update(db.filmRollPlaces)..where((t) => t.id.equals('p1'))).write(
      const FilmRollPlacesCompanion(heritage: Value(true)),
    );
    final updated = await db.select(db.filmRollPlaces).getSingle();
    expect(updated.heritage, isTrue);
  });
}
