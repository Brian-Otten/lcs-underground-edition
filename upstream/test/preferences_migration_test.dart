import 'package:flutter_test/flutter_test.dart';
import 'package:lcs_new_age/saveload/save_load.dart';
import 'package:lcs_new_age/saveload/storage/game_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MigrationStorage implements GameStorage {
  final records = <String, SaveFile?>{};
  final writes = <String>[];
  bool failListing = false;
  String? failWrite;

  @override
  Future<void> init() async {}

  @override
  Future<List<String>> listGameIds() async {
    if (failListing) throw StateError('Storage unavailable');
    return records.keys.toList();
  }

  @override
  Future<SaveFile?> loadGame(String gameId) async => records[gameId];

  @override
  Future<void> saveGame(SaveFile saveFile) async {
    if (saveFile.gameId == failWrite) throw StateError('Write failed');
    writes.add(saveFile.gameId);
    records[saveFile.gameId] = saveFile;
  }

  @override
  Future<void> deleteGame(String gameId) async => records.remove(gameId);

  @override
  Future<void> close() async {}

  @override
  Future<void> updateLastGameId(String gameId) async {}
}

void main() {
  late _MigrationStorage storage;
  late SharedPreferences prefs;
  const flag = 'has_migrated_to_indexeddb';

  setUp(() async {
    storage = _MigrationStorage();
    SharedPreferences.setMockInitialValues({
      'savedGameIds': ['1', '2'],
      'savedGame1': '{"turn":1}',
      'gameVersion1': '1.0.0',
      'lastPlayed1': '2024-01-01T00:00:00Z',
      'savedGame2': '{"turn":2}',
      'gameVersion2': '1.0.1',
    });
    prefs = await SharedPreferences.getInstance();
  });

  test('retrying one failed write cannot roll back a later autosave', () async {
    storage.failWrite = '2';
    await initStorage(storage: storage);
    final first = storage.records['1']!;
    expect(first.version, '1.0.0');
    expect(first.lastPlayed, DateTime.utc(2024));
    expect(prefs.containsKey('savedGame1'), isFalse);
    expect(prefs.getString('savedGame2'), '{"turn":2}');
    expect(prefs.getStringList('savedGameIds'), ['2']);
    expect(prefs.getBool(flag), isNot(isTrue));

    first.saveData['turn'] = 99;
    storage.failWrite = null;
    await initStorage(storage: storage);
    expect(storage.records['1']!.saveData['turn'], 99);
    expect(storage.records['2']!.saveData['turn'], 2);
    expect(storage.writes, ['1', '2']);
    expect(prefs.getKeys(), {flag});
    expect(prefs.getBool(flag), isTrue);
  });

  test('one malformed campaign cannot resurrect a deleted save', () async {
    await prefs.setString('savedGame1', '{');
    await initStorage(storage: storage);
    expect(storage.writes, ['2']);
    await storage.deleteGame('2');
    await initStorage(storage: storage);
    expect(storage.records, isEmpty);
    expect(prefs.getString('savedGame1'), '{');
    expect(prefs.getStringList('savedGameIds'), ['1']);
    expect(prefs.getBool(flag), isNot(isTrue));
  });

  test('interrupted migrations keep the existing database copy', () async {
    storage.records['1'] = SaveFile(
      version: '1.5.6',
      saveData: {'turn': 100},
      gameId: '1',
      lastPlayed: null,
    );
    storage.records['2'] = null; // Present but unreadable.
    await initStorage(storage: storage);
    expect(storage.writes, isEmpty);
    expect(storage.records['1']!.saveData['turn'], 100);
    expect(prefs.getString('savedGame1'), '{"turn":1}');
    expect(prefs.getString('savedGame2'), '{"turn":2}');
    expect(prefs.containsKey('savedGameIds'), isFalse);
    expect(prefs.getBool(flag), isTrue);
  });

  test('duplicate IDs migrate once and missing data remains queued', () async {
    await prefs.setStringList('savedGameIds', ['1', '1', '2', '2']);
    await prefs.remove('savedGame1');
    await initStorage(storage: storage);
    expect(storage.writes, ['2']);
    expect(prefs.getStringList('savedGameIds'), ['1']);
    expect(prefs.getString('gameVersion1'), '1.0.0');
    expect(prefs.getBool(flag), isNot(isTrue));
  });

  test('a failed destination lookup leaves all sources for retry', () async {
    storage.failListing = true;
    final before = prefs.getKeys();
    await initStorage(storage: storage);
    expect(storage.writes, isEmpty);
    expect(prefs.getKeys(), before);
    storage.failListing = false;
    await initStorage(storage: storage);
    expect(storage.writes, ['1', '2']);
    expect(prefs.getBool(flag), isTrue);
  });
}
