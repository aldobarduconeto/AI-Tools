import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/tool_definitions.dart';

class AppSettings {
  const AppSettings({
    this.mp3Bitrate = 128,
    this.chatContext = 3,
    this.saveHistory = true,
    this.studioMode = false,
    required this.accentColorArgb,
  });

  final int mp3Bitrate;
  final int chatContext;
  final bool saveHistory;
  final bool studioMode;
  final int accentColorArgb;
}

/// Local persistence for user preferences and favorite tools.
class AppSettingsService {
  AppSettingsService({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _welcomeKey = 'ai_tools_welcome_seen';
  static const _settingsKey = 'ai_tools_settings';
  static const _favoritesKey = 'ai_tools_favorites';
  static const _bitrates = {64, 96, 128, 160};

  final SharedPreferencesAsync _preferences;

  Future<bool> loadWelcomeSeen() async =>
      await _preferences.getBool(_welcomeKey) ?? false;

  Future<void> saveWelcomeSeen(bool seen) =>
      _preferences.setBool(_welcomeKey, seen);

  Future<AppSettings> load({required int defaultAccentColorArgb}) async {
    final stored = await _preferences.getString(_settingsKey);
    if (stored == null) {
      return AppSettings(accentColorArgb: defaultAccentColorArgb);
    }
    final json = jsonDecode(stored);
    if (json is! Map<String, dynamic>) {
      return AppSettings(accentColorArgb: defaultAccentColorArgb);
    }
    final bitrate = json['mp3Bitrate'];
    final chatContext = json['chatContext'];
    final accent = json['accentColor'];
    return AppSettings(
      mp3Bitrate: bitrate is int && _bitrates.contains(bitrate) ? bitrate : 128,
      chatContext: chatContext is int && chatContext >= 0 && chatContext <= 5
          ? chatContext
          : 3,
      saveHistory: json['saveHistory'] is bool
          ? json['saveHistory'] as bool
          : true,
      studioMode: json['studioMode'] == true,
      accentColorArgb: accent is int ? accent : defaultAccentColorArgb,
    );
  }

  Future<void> save(AppSettings settings) => _preferences.setString(
    _settingsKey,
    jsonEncode({
      'mp3Bitrate': settings.mp3Bitrate,
      'chatContext': settings.chatContext,
      'saveHistory': settings.saveHistory,
      'studioMode': settings.studioMode,
      'accentColor': settings.accentColorArgb,
    }),
  );

  Future<Set<Tool>> loadFavorites() async {
    final names = await _preferences.getStringList(_favoritesKey) ?? const [];
    return Tool.values.where((tool) => names.contains(tool.name)).toSet();
  }

  Future<void> saveFavorites(Iterable<Tool> tools) => _preferences
      .setStringList(_favoritesKey, tools.map((tool) => tool.name).toList());
}
