import 'dart:io';

import 'package:brote/data/database_service.dart';
import 'package:brote/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporaryDirectory;
  late DatabaseService database;
  late BroteUser user;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('brote-test-');
    database = DatabaseService(
      databasePathOverride: p.join(temporaryDirectory.path, 'test.db'),
    );
    await database.open();
    user = await database.register(
      name: 'Ana Verde',
      email: '  ANA@example.com ',
      password: 'jardin-seguro-8',
    );
  });

  tearDown(() async {
    await database.close();
    await temporaryDirectory.delete(recursive: true);
  });

  test('registers, normalizes email, and verifies the password', () async {
    expect(user.email, 'ana@example.com');
    expect(
      (await database.signIn(
        email: 'Ana@Example.com',
        password: 'jardin-seguro-8',
      )).id,
      user.id,
    );
    await expectLater(
      database.signIn(email: user.email, password: 'incorrecta'),
      throwsA(isA<AuthException>()),
    );
    await expectLater(
      database.register(
        name: 'Otra Ana',
        email: 'ana@example.com',
        password: 'otra-clave-segura',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'registration rolls back the account if starter data cannot be saved',
    () async {
      await database.testDatabase!.execute('''
      CREATE TRIGGER reject_starter_plant BEFORE INSERT ON plants
      BEGIN
        SELECT RAISE(ABORT, 'starter plant insert rejected');
      END
    ''');

      await expectLater(
        database.register(
          name: 'Nueva cuenta',
          email: 'nueva@example.com',
          password: 'jardin-seguro-8',
        ),
        throwsA(anything),
      );

      final users = await database.testDatabase!.query(
        'users',
        where: 'email = ?',
        whereArgs: ['nueva@example.com'],
      );
      expect(users, isEmpty);
    },
  );

  test(
    'watering and its journal entry roll back together on failure',
    () async {
      final plant = (await database.getPlants(user.id!)).first;
      await database.testDatabase!.execute('''
      CREATE TRIGGER reject_care_log BEFORE INSERT ON care_logs
      BEGIN
        SELECT RAISE(ABORT, 'care log insert rejected');
      END
    ''');

      await expectLater(database.waterPlant(plant), throwsA(anything));

      final unchangedPlant = (await database.getPlants(user.id!))
          .firstWhere((item) => item.id == plant.id);
      expect(unchangedPlant.lastWateredAt, plant.lastWateredAt);
      expect(await database.getCareLogs(user.id!), isEmpty);
    },
  );

  test('creates, reads, updates and removes plant and care records', () async {
    final initialPlants = await database.getPlants(user.id!);
    expect(initialPlants, hasLength(3));

    final plant = Plant(
      userId: user.id!,
      name: 'Helecho',
      species: 'Nephrolepis exaltata',
      location: 'Balcón',
      waterEveryDays: 4,
      lastWateredAt: DateTime.now().subtract(const Duration(days: 5)),
      light: 'Indirecta',
      notes: 'Le gusta la humedad.',
    );
    final id = await database.savePlant(plant);
    final saved = (await database.getPlants(user.id!))
        .singleWhere((item) => item.id == id);
    expect(saved.needsWatering, isTrue);

    await database.savePlant(saved.copyWith(name: 'Helecho nuevo'));
    expect(
      (await database.getPlants(user.id!))
          .singleWhere((item) => item.id == id)
          .name,
      'Helecho nuevo',
    );

    await database.waterPlant(saved);
    final logs = await database.getCareLogs(user.id!);
    expect(logs, hasLength(1));
    expect(logs.single.plantName, 'Helecho nuevo');

    await database.deleteCareLog(logs.single.id!, user.id!);
    expect(await database.getCareLogs(user.id!), isEmpty);
    await database.deletePlant(saved);
    expect(
      (await database.getPlants(user.id!)).any((item) => item.id == id),
      isFalse,
    );
  });

  test(
    'rejects plant updates and care logs across account boundaries',
    () async {
      final otherUser = await database.register(
        name: 'Luis',
        email: 'luis@example.com',
        password: 'otra-clave-segura',
      );
      final otherPlant = (await database.getPlants(otherUser.id!)).first;

      await expectLater(
        database.savePlant(
          otherPlant.copyWith(userId: user.id!, name: 'Ajena'),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        database.addCareLog(
          userId: user.id!,
          plantId: otherPlant.id!,
          action: 'Observación',
        ),
        throwsA(isA<StateError>()),
      );
      expect((await database.getCareLogs(user.id!)), isEmpty);
      expect(
        (await database.getPlants(otherUser.id!)).first.name,
        otherPlant.name,
      );
    },
  );

  test('rejects invalid plant data at the persistence boundary', () async {
    final invalid = Plant(
      userId: user.id!,
      name: ' ',
      species: 'Helecho',
      location: 'Sala',
      waterEveryDays: 0,
      lastWateredAt: DateTime.now(),
      light: 'Indirecta',
      notes: '',
    );

    await expectLater(
      database.savePlant(invalid),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('keeps plant records separate for different accounts', () async {
    final otherUser = await database.register(
      name: 'Luis',
      email: 'luis@example.com',
      password: 'otra-clave-segura',
    );
    expect(await database.getPlants(otherUser.id!), hasLength(3));
    expect(await database.getCareLogs(otherUser.id!), isEmpty);
  });
}
