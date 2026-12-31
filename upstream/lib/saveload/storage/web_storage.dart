import 'package:idb_shim/idb_browser.dart';
import 'package:lcs_new_age/saveload/save_load.dart';
import 'package:lcs_new_age/saveload/storage/game_storage.dart';

/// Web backend backed by a single IndexedDB database with one object store
/// holding one record per save, keyed by gameId.
class WebStorage extends GameStorage {
  static const String _dbName = 'lcs_new_age';
  static const String _storeName = 'saves';
  static const int _version = 1;

  Database? _db;

  Database get _database => _db!;

  @override
  Future<void> init() async {
    final idbFactory = getIdbFactory()!;
    _db = await idbFactory.open(_dbName, version: _version,
        onUpgradeNeeded: (event) {
      final Database db = event.database;
      if (!db.objectStoreNames.contains(_storeName)) {
        db.createObjectStore(_storeName);
      }
    });
  }

  @override
  Future<void> saveGame(SaveFile saveFile) async {
    final txn = _database.transaction(_storeName, idbModeReadWrite);
    final store = txn.objectStore(_storeName);
    await store.put(encodeSaveContents(saveFile), saveFile.gameId);
    await txn.completed;
  }

  @override
  Future<SaveFile?> loadGame(String gameId) async {
    final txn = _database.transaction(_storeName, idbModeReadOnly);
    final store = txn.objectStore(_storeName);
    return GameStorage.decodeRecord(gameId, await store.getObject(gameId));
  }

  @override
  Future<List<String>> listGameIds() async {
    final txn = _database.transaction(_storeName, idbModeReadOnly);
    final store = txn.objectStore(_storeName);
    final keys = await store.getAllKeys();
    return keys.map((k) => k.toString()).toList();
  }

  @override
  Future<void> deleteGame(String gameId) async {
    final txn = _database.transaction(_storeName, idbModeReadWrite);
    final store = txn.objectStore(_storeName);
    await store.delete(gameId);
    await txn.completed;
  }

  @override
  Future<void> close() async {
    _db?.close();
    _db = null;
  }
}
