// nano_lifecycle_store.dart — Persistencia SQLite WAL local para misiones, episodios y Skills.
// QUÉ HACE: Almacena el historial verificado de misiones, la memoria episódica privada y las
//           Skills destiladas en `nano_lifecycle.db` sin enviar datos a la nube.
// CÓMO FUNCIONA: Abre la base bajo demanda (`_db()`), activa WAL y mantiene poda automática
//                de registros antiguos para que la base nunca crezca sin límite en gama baja.
// POR QUÉ EXISTE: Aísla todo el acceso SQLite del motor de ciclo de vida por SRP (< 160 líneas).
library;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../evolution/nano_distilled_skill.dart';
import 'nano_lifecycle_state.dart';

/// Almacén SQLite local y ligero para la evolución persistente de Nano.
class NanoLifecycleStore {
  static const _dbName = 'nano_lifecycle.db';
  static const _maxMissions = 120;
  static const _maxEpisodes = 150;
  static const _pruneEvery = 10;
  Database? _database;
  int _missionWrites = 0;
  int _episodeWrites = 0;

  Future<Database> _db() async {
    if (_database != null && _database!.isOpen) return _database!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, _dbName);
    _database = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.rawQuery('PRAGMA journal_mode=WAL');
      },
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE missions(
            id TEXT PRIMARY KEY,
            goal TEXT NOT NULL,
            channel TEXT NOT NULL,
            success INTEGER NOT NULL,
            latency_ms INTEGER NOT NULL,
            used_skill_id TEXT,
            summary TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE episodes(
            id TEXT PRIMARY KEY,
            topic TEXT NOT NULL,
            lesson TEXT NOT NULL,
            outcome TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE distilled_skills(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            trigger_pattern TEXT NOT NULL UNIQUE,
            channel TEXT NOT NULL,
            steps_json TEXT NOT NULL,
            version INTEGER NOT NULL,
            success_count INTEGER NOT NULL,
            fail_count INTEGER NOT NULL,
            consecutive_fails INTEGER NOT NULL,
            avg_latency_ms INTEGER NOT NULL,
            enabled INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )''');
      },
    );
    return _database!;
  }

  /// Guarda una misión y poda excedentes cada [_pruneEvery] escrituras para reducir I/O.
  Future<void> insertMission(NanoMissionRecord record) async {
    final db = await _db();
    await db.insert('missions', record.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    if (++_missionWrites % _pruneEvery != 0) return;
    await db.rawDelete('''
      DELETE FROM missions WHERE id NOT IN (
        SELECT id FROM missions ORDER BY created_at DESC LIMIT ?
      )''', [_maxMissions]);
  }

  Future<List<NanoMissionRecord>> recentMissions({int limit = 20}) async {
    final db = await _db();
    final rows = await db.query('missions', orderBy: 'created_at DESC', limit: limit);
    return rows.map(NanoMissionRecord.fromMap).toList();
  }

  /// Guarda un episodio de aprendizaje y poda excedentes cada [_pruneEvery] escrituras.
  Future<void> insertEpisode(NanoEpisodeRecord episode) async {
    final db = await _db();
    await db.insert('episodes', episode.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    if (++_episodeWrites % _pruneEvery != 0) return;
    await db.rawDelete('''
      DELETE FROM episodes WHERE id NOT IN (
        SELECT id FROM episodes ORDER BY created_at DESC LIMIT ?
      )''', [_maxEpisodes]);
  }

  Future<List<NanoEpisodeRecord>> recentEpisodes({int limit = 15}) async {
    final db = await _db();
    final rows = await db.query('episodes', orderBy: 'created_at DESC', limit: limit);
    return rows.map(NanoEpisodeRecord.fromMap).toList();
  }

  Future<void> upsertSkill(NanoDistilledSkill skill) async {
    final db = await _db();
    await db.insert('distilled_skills', skill.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<NanoDistilledSkill?> findSkillByPattern(String pattern) async {
    final db = await _db();
    final rows = await db.query(
      'distilled_skills',
      where: 'trigger_pattern = ?',
      whereArgs: [pattern],
      limit: 1,
    );
    return rows.isEmpty ? null : NanoDistilledSkill.fromMap(rows.first);
  }

  Future<List<NanoDistilledSkill>> listSkills({bool onlyEnabled = false}) async {
    final db = await _db();
    final rows = await db.query(
      'distilled_skills',
      where: onlyEnabled ? 'enabled = 1' : null,
      orderBy: 'success_count DESC, updated_at DESC',
    );
    return rows.map(NanoDistilledSkill.fromMap).toList();
  }

  /// Libera determinísticamente el descriptor SQLite al destruir el motor.
  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) await db.close();
  }
}
