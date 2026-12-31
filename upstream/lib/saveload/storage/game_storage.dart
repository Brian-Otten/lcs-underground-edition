import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:lcs_new_age/saveload/save_load.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class GameStorage {
  /// Initialize the storage system
  Future<void> init();

  /// Save a game file
  Future<void> saveGame(SaveFile saveFile);

  /// Load a game file by ID
  Future<SaveFile?> loadGame(String gameId);

  /// Decode the stored envelope only. Unlike a portable import, a save list
  /// must retain readable headers for campaigns that fail world validation.
  static SaveFile? decodeRecord(String gameId, Object? data) {
    if (data == null) return null;
    try {
      final json = jsonDecode(data as String) as Map<String, dynamic>;
      return SaveFile.fromJson(json);
    } catch (error) {
      debugPrint('Error loading save game $gameId: $error');
      return null;
    }
  }

  /// List all available game IDs
  Future<List<String>> listGameIds();

  /// Delete a game by ID
  Future<void> deleteGame(String gameId);

  /// Close any open connections/resources
  Future<void> close();

  /// Update the last played game ID
  Future<void> updateLastGameId(String gameId) async {
    final id = int.tryParse(gameId);
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lastGameId', id);
  }
}
