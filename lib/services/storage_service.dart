import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_models.dart';

class StorageService {
  static const _keyApiKey = 'gemini_api_key';
  static const _keyModel = 'selected_model';
  static const _keyPersona = 'selected_persona';
  static const _keyThemeMode = 'theme_mode';
  static const _keySessions = 'chat_sessions';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  String get apiKey => _prefs.getString(_keyApiKey) ?? '';
  Future<void> setApiKey(String value) async {
    if (value.trim().isEmpty) {
      await _prefs.remove(_keyApiKey);
    } else {
      await _prefs.setString(_keyApiKey, value.trim());
    }
  }

  String get selectedModel =>
      _prefs.getString(_keyModel) ?? GeminiModelOption.all.first.id;
  Future<void> setSelectedModel(String modelId) =>
      _prefs.setString(_keyModel, modelId);

  String get selectedPersona =>
      _prefs.getString(_keyPersona) ?? AmayraPersona.all.first.id;
  Future<void> setSelectedPersona(String personaId) =>
      _prefs.setString(_keyPersona, personaId);

  ThemeMode get themeMode {
    final raw = _prefs.getString(_keyThemeMode) ?? 'dark';
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(_keyThemeMode, mode.name);

  List<ChatSession> getSessions() {
    final raw = _prefs.getString(_keySessions);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = ChatSession.decodeList(raw);
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSessions(List<ChatSession> sessions) async {
    await _prefs.setString(_keySessions, ChatSession.encodeList(sessions));
  }
}
