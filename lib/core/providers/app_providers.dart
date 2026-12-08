import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

enum AiPersonaMode {
  bestie('Bestie Warm', 'Default caring, witty & Gen-Z Hinglish best friend'),
  romantic('Biwi & Pyaar', 'Extra sweet, romantic & couple-teasing mode'),
  savage('Savage Roast', 'Full masti, witty banter & friendly leg-pulling'),
  neetCoach('NEET Coach', 'Focused PW revision support, motivation & study breaks'),
  lateNight('Late Night Deep', 'Calm, thoughtful & emotional 2 AM conversations');

  final String title;
  final String subtitle;
  const AiPersonaMode(this.title, this.subtitle);
}

class UserSession {
  final String userId;
  final String displayName;

  const UserSession({
    required this.userId,
    required this.displayName,
  });

  bool get isArya {
    final id = userId.toLowerCase();
    return id.contains('arya') || id.contains('bebbe');
  }

  bool get isAmit {
    final id = userId.toLowerCase();
    return id.contains('amit') || id.contains('sarad');
  }

  bool get isRahul => userId.toLowerCase().contains('rahul');

  String get roleTag {
    if (isArya) return 'VIP • Amit ki Biwi';
    if (isAmit) return 'Creator • Amit Jiju';
    if (isRahul) return 'Bestie • GC Host';
    return 'Friend';
  }
}

SupabaseClient? get supabaseOrNull {
  try {
    if (!Env.hasSupabase) return null;
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
}

class ThemeNotifier extends StateNotifier<AmayraThemePreset> {
  ThemeNotifier() : super(AmayraThemePreset.obsidianRose) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt('theme_preset_idx') ?? 0;
    if (idx >= 0 && idx < AmayraThemePreset.values.length) {
      state = AmayraThemePreset.values[idx];
    }
  }

  Future<void> setTheme(AmayraThemePreset preset) async {
    state = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_preset_idx', preset.index);
  }
}

final themePresetProvider =
    StateNotifierProvider<ThemeNotifier, AmayraThemePreset>(
  (ref) => ThemeNotifier(),
);

class UserSessionNotifier extends StateNotifier<UserSession?> {
  UserSessionNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('user_id');
    final name = prefs.getString('display_name');
    if (id != null && id.isNotEmpty) {
      final s = UserSession(
        userId: id,
        displayName: (name != null && name.isNotEmpty) ? name : id,
      );
      state = s;
      AmayraNotificationService.instance.startListeningForUser(s);
    }
  }

  Future<void> login(String rawUserId, String rawDisplayName) async {
    final cleanId = rawUserId.trim().toLowerCase().replaceAll(' ', '_');
    final cleanName = rawDisplayName.trim().isEmpty
        ? rawUserId.trim()
        : rawDisplayName.trim();

    final session = UserSession(userId: cleanId, displayName: cleanName);
    state = session;
    AmayraNotificationService.instance.startListeningForUser(session);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_id', cleanId);
    await prefs.setString('display_name', cleanName);

    final sb = supabaseOrNull;
    if (sb != null) {
      try {
        await sb.from('profiles').upsert({
          'user_id': cleanId,
          'display_name': cleanName,
          'role_tag': session.roleTag,
          'is_online': true,
          'last_seen': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
    await prefs.remove('display_name');
    state = null;
  }
}

final userSessionProvider =
    StateNotifierProvider<UserSessionNotifier, UserSession?>(
  (ref) => UserSessionNotifier(),
);

class AiSettingsState {
  final String customGeminiKey;
  final String modelId;
  final AiPersonaMode persona;

  const AiSettingsState({
    this.customGeminiKey = '',
    this.modelId = 'gemini-3.5-flash-lite',
    this.persona = AiPersonaMode.bestie,
  });

  String get effectiveGeminiKey =>
      customGeminiKey.trim().isNotEmpty ? customGeminiKey.trim() : Env.geminiApiKey;

  bool get hasGeminiKey => effectiveGeminiKey.isNotEmpty;

  AiSettingsState copyWith({
    String? customGeminiKey,
    String? modelId,
    AiPersonaMode? persona,
  }) {
    return AiSettingsState(
      customGeminiKey: customGeminiKey ?? this.customGeminiKey,
      modelId: modelId ?? this.modelId,
      persona: persona ?? this.persona,
    );
  }
}

class AiSettingsNotifier extends StateNotifier<AiSettingsState> {
  AiSettingsNotifier() : super(const AiSettingsState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('custom_gemini_key') ?? '';
    var model = prefs.getString('gemini_model_id') ?? 'gemini-3.5-flash-lite';
    if (model == 'gemini-2.5-flash') {
      model = 'gemini-3.5-flash-lite';
    }
    final personaIdx = prefs.getInt('ai_persona_idx') ?? 0;
    state = AiSettingsState(
      customGeminiKey: key,
      modelId: model,
      persona: (personaIdx >= 0 && personaIdx < AiPersonaMode.values.length)
          ? AiPersonaMode.values[personaIdx]
          : AiPersonaMode.bestie,
    );
  }

  Future<void> setCustomGeminiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_gemini_key', key.trim());
    state = state.copyWith(customGeminiKey: key.trim());
  }

  Future<void> setModelId(String modelId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_model_id', modelId);
    state = state.copyWith(modelId: modelId);
  }

  Future<void> setPersona(AiPersonaMode persona) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ai_persona_idx', persona.index);
    state = state.copyWith(persona: persona);
  }
}

final aiSettingsProvider =
    StateNotifierProvider<AiSettingsNotifier, AiSettingsState>(
  (ref) => AiSettingsNotifier(),
);
