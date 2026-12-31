import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lcs_new_age/saveload/save_load.dart';
import 'package:lcs_new_age/saveload/storage/game_storage.dart';
import 'package:lcs_new_age/saveload/storage/sembast_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('an unreadable campaign still has a manageable save header', () {
    final save = SaveFile(
      version: '1.5.6',
      gameId: '42',
      lastPlayed: DateTime.utc(2026, 12, 31),
      saveData: {'damaged': true},
    );
    final contents = encodeSaveContents(save);
    expect(() => decodeSaveContents(contents), throwsFormatException);

    final stored = GameStorage.decodeRecord('42', contents)!;
    expect(stored.gameState, isNull);
    expect(encodeSaveContents(stored), contents);
  });

  test('legacy string payloads still go through SaveFile migrations', () {
    final record = jsonEncode({
      'version': '1.0.0',
      'gameId': '12',
      'lastPlayed': null,
      'saveData': '{"date":"2026-01-01"}',
    });
    final save = GameStorage.decodeRecord('12', record)!;
    expect(save.saveData, {'date': '2026-01-01'});
  });

  test('bad record types, JSON and headers are skipped', () {
    for (final data in [null, 42, '{', '[]', '{}']) {
      expect(GameStorage.decodeRecord('broken', data), isNull);
    }
  });

  test('only numeric game ids replace the last played preference', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = SembastStorage();
    final prefs = await SharedPreferences.getInstance();
    await storage.updateLastGameId('42');
    expect(prefs.getInt('lastGameId'), 42);
    await storage.updateLastGameId('invalid');
    expect(prefs.getInt('lastGameId'), 42);
  });
}
