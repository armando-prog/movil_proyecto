import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite_common/sqlite_api.dart';

import 'database_backend.dart' as backend;
import 'models.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

class DatabaseService {
  DatabaseService({Database? testDatabase, this.databasePathOverride})
    : _database = testDatabase;

  static final DatabaseService instance = DatabaseService();
  static const _databaseName = 'brote.db';
  static const _databaseVersion = 1;
  static final _passwordAlgorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 120000,
    bits: 256,
  );

  Database? _database;
  final String? databasePathOverride;
  Database? get testDatabase => _database;

  Future<void> open() async {
    if (_database != null) return;
    final path = await backend.databasePath(
      _databaseName,
      override: databasePathOverride,
    );
    _database = await backend.openBroteDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL COLLATE NOCASE UNIQUE,
            password_hash TEXT NOT NULL,
            password_salt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE plants (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            species TEXT NOT NULL,
            location TEXT NOT NULL,
            water_every_days INTEGER NOT NULL,
            last_watered_at TEXT NOT NULL,
            light TEXT NOT NULL,
            notes TEXT NOT NULL,
            image_path TEXT,
            FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
          )
        ''');
        await db.execute('''
          CREATE TABLE care_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            plant_id INTEGER NOT NULL,
            plant_name TEXT NOT NULL,
            action TEXT NOT NULL,
            note TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
            FOREIGN KEY (plant_id) REFERENCES plants (id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX plants_by_owner ON plants (user_id, name)',
        );
        await db.execute(
          'CREATE INDEX logs_by_owner ON care_logs (user_id, created_at)',
        );
      },
    );
  }

  Future<void> close() async {
    final database = _database;
    if (database == null) return;
    await database.close();
    _database = null;
  }

  Database get _db {
    final database = _database;
    if (database == null) throw StateError('DatabaseService.open() required');
    return database;
  }

  Future<BroteUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedName.isEmpty || normalizedName.length > 60) {
      throw const AuthException(
        'El nombre debe tener entre 1 y 60 caracteres.',
      );
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const AuthException('Escribe un correo electrónico válido.');
    }
    if (password.length < 8) {
      throw const AuthException(
        'La contraseña debe tener al menos 8 caracteres.',
      );
    }

    final salt = Uint8List.fromList(
      List.generate(16, (_) => Random.secure().nextInt(256)),
    );
    final passwordHash = await _hashPassword(password, salt);
    return _db.transaction((transaction) async {
      final existing = await transaction.query(
        'users',
        where: 'email = ?',
        whereArgs: [normalizedEmail],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw const AuthException('Ya existe una cuenta con ese correo.');
      }

      final userId = await transaction.insert('users', {
        'name': normalizedName,
        'email': normalizedEmail,
        'password_hash': passwordHash,
        'password_salt': base64UrlEncode(salt),
      });
      await _addStarterPlants(transaction, userId);
      return BroteUser(
        id: userId,
        name: normalizedName,
        email: normalizedEmail,
      );
    });
  }

  Future<BroteUser> signIn({
    required String email,
    required String password,
  }) async {
    final rows = await _db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const AuthException('Correo o contraseña incorrectos.');
    }
    final account = rows.first;
    final salt = base64Url.decode(account['password_salt'] as String);
    final candidate = await _hashPassword(password, salt);
    if (candidate != account['password_hash']) {
      throw const AuthException('Correo o contraseña incorrectos.');
    }
    return BroteUser.fromMap(account);
  }

  Future<BroteUser?> getUser(int id) async {
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : BroteUser.fromMap(rows.first);
  }

  Future<BroteUser> updateUserName(BroteUser user, String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty || normalizedName.length > 60) {
      throw const AuthException(
        'El nombre debe tener entre 1 y 60 caracteres.',
      );
    }
    final updated = await _db.update(
      'users',
      {'name': normalizedName},
      where: 'id = ?',
      whereArgs: [user.id],
    );
    if (updated != 1) throw StateError('No se encontró la cuenta.');
    return BroteUser(id: user.id, name: normalizedName, email: user.email);
  }

  Future<String> _hashPassword(String password, List<int> salt) async {
    final key = await _passwordAlgorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return base64UrlEncode(await key.extractBytes());
  }

  Future<void> _addStarterPlants(Transaction transaction, int userId) async {
    final now = DateTime.now();
    final examples = [
      Plant(
        userId: userId,
        name: 'Monstera',
        species: 'Monstera deliciosa',
        location: 'Sala',
        waterEveryDays: 7,
        lastWateredAt: now.subtract(const Duration(days: 8)),
        light: 'Indirecta brillante',
        notes: 'Gira la maceta cada semana para que crezca pareja.',
      ),
      Plant(
        userId: userId,
        name: 'Pilea',
        species: 'Pilea peperomioides',
        location: 'Escritorio',
        waterEveryDays: 6,
        lastWateredAt: now.subtract(const Duration(days: 3)),
        light: 'Luz suave',
        notes: 'Revisa que la tierra esté seca antes de regar.',
      ),
      Plant(
        userId: userId,
        name: 'Sansevieria',
        species: 'Dracaena trifasciata',
        location: 'Dormitorio',
        waterEveryDays: 14,
        lastWateredAt: now.subtract(const Duration(days: 10)),
        light: 'Tolera poca luz',
        notes: 'Evita el exceso de agua.',
      ),
    ];
    for (final plant in examples) {
      await transaction.insert('plants', plant.toMap()..remove('id'));
    }
  }

  Future<List<Plant>> getPlants(int userId) async {
    final rows = await _db.query(
      'plants',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Plant.fromMap).toList();
  }

  Future<int> savePlant(Plant plant) async {
    if (plant.name.trim().isEmpty ||
        plant.species.trim().isEmpty ||
        plant.location.trim().isEmpty) {
      throw ArgumentError('Nombre, especie y ubicación son obligatorios.');
    }
    if (plant.waterEveryDays < 1 || plant.waterEveryDays > 90) {
      throw ArgumentError(
        'La frecuencia de riego debe estar entre 1 y 90 días.',
      );
    }
    final values = plant.toMap()..remove('id');
    if (plant.id == null) return _db.insert('plants', values);
    final updated = await _db.update(
      'plants',
      values,
      where: 'id = ? AND user_id = ?',
      whereArgs: [plant.id, plant.userId],
    );
    if (updated != 1) {
      throw StateError('No se encontró la planta de esta cuenta.');
    }
    return plant.id!;
  }

  Future<void> deletePlant(Plant plant) async {
    final deleted = await _db.delete(
      'plants',
      where: 'id = ? AND user_id = ?',
      whereArgs: [plant.id, plant.userId],
    );
    if (deleted != 1) {
      throw StateError('No se encontró la planta de esta cuenta.');
    }
  }

  Future<void> waterPlant(Plant plant, {String note = ''}) async {
    final now = DateTime.now();
    await _db.transaction((transaction) async {
      final plants = await transaction.query(
        'plants',
        columns: ['name'],
        where: 'id = ? AND user_id = ?',
        whereArgs: [plant.id, plant.userId],
        limit: 1,
      );
      if (plants.isEmpty) {
        throw StateError('No se encontró la planta de esta cuenta.');
      }
      final updated = await transaction.update(
        'plants',
        {'last_watered_at': now.toIso8601String()},
        where: 'id = ? AND user_id = ?',
        whereArgs: [plant.id, plant.userId],
      );
      if (updated != 1) {
        throw StateError('No se encontró la planta de esta cuenta.');
      }
      await transaction.insert('care_logs', {
        'user_id': plant.userId,
        'plant_id': plant.id,
        'plant_name': plants.first['name'],
        'action': 'Riego',
        'note': note.trim(),
        'created_at': now.toIso8601String(),
      });
    });
  }

  Future<int> addCareLog({
    required int userId,
    required int plantId,
    required String action,
    String note = '',
  }) => _db.transaction((transaction) async {
    final plants = await transaction.query(
      'plants',
      columns: ['name'],
      where: 'id = ? AND user_id = ?',
      whereArgs: [plantId, userId],
      limit: 1,
    );
    if (plants.isEmpty) {
      throw StateError('No se encontró la planta de esta cuenta.');
    }
    final normalizedAction = action.trim();
    if (normalizedAction.isEmpty) {
      throw ArgumentError.value(action, 'action', 'No puede estar vacío.');
    }
    return transaction.insert('care_logs', {
      'user_id': userId,
      'plant_id': plantId,
      'plant_name': plants.first['name'],
      'action': normalizedAction,
      'note': note.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
  });

  Future<List<CareLog>> getCareLogs(int userId) async {
    final rows = await _db.query(
      'care_logs',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(CareLog.fromMap).toList();
  }

  Future<void> deleteCareLog(int id, int userId) async {
    final deleted = await _db.delete(
      'care_logs',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );
    if (deleted != 1) {
      throw StateError('No se encontró la nota de esta cuenta.');
    }
  }
}
