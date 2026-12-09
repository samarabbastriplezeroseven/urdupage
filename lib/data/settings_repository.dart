import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../keyboards/keyboard_layouts.dart';
import '../theme/app_theme.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.defaultPaper = PaperTheme.white,
    this.defaultFontFamily = AppFonts.notoNastaliq,
    this.defaultFontSize = 22.0,
    this.defaultKeyboard = KeyboardLayoutKind.phonetic,
    this.voiceLocale = 'ur-PK',
    this.ttsRate = 0.45,
    this.useBuiltInKeyboardByDefault = true,
  });

  final ThemeMode themeMode;
  final PaperTheme defaultPaper;
  final String defaultFontFamily;
  final double defaultFontSize;
  final KeyboardLayoutKind defaultKeyboard;
  final String voiceLocale;
  final double ttsRate;
  final bool useBuiltInKeyboardByDefault;

  AppSettings copyWith({
    ThemeMode? themeMode,
    PaperTheme? defaultPaper,
    String? defaultFontFamily,
    double? defaultFontSize,
    KeyboardLayoutKind? defaultKeyboard,
    String? voiceLocale,
    double? ttsRate,
    bool? useBuiltInKeyboardByDefault,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      defaultPaper: defaultPaper ?? this.defaultPaper,
      defaultFontFamily: defaultFontFamily ?? this.defaultFontFamily,
      defaultFontSize: defaultFontSize ?? this.defaultFontSize,
      defaultKeyboard: defaultKeyboard ?? this.defaultKeyboard,
      voiceLocale: voiceLocale ?? this.voiceLocale,
      ttsRate: ttsRate ?? this.ttsRate,
      useBuiltInKeyboardByDefault:
          useBuiltInKeyboardByDefault ?? this.useBuiltInKeyboardByDefault,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  static const _kThemeMode = 'theme_mode';
  static const _kPaper = 'default_paper';
  static const _kFont = 'default_font';
  static const _kFontSize = 'default_font_size';
  static const _kKeyboard = 'default_keyboard';
  static const _kVoiceLocale = 'voice_locale';
  static const _kTtsRate = 'tts_rate';
  static const _kBuiltInKb = 'built_in_keyboard';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeStr = prefs.getString(_kThemeMode);
    final themeMode = switch (themeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    state = AppSettings(
      themeMode: themeMode,
      defaultPaper: PaperTheme.fromId(prefs.getString(_kPaper)),
      defaultFontFamily: prefs.getString(_kFont) ?? AppFonts.notoNastaliq,
      defaultFontSize: prefs.getDouble(_kFontSize) ?? 22.0,
      defaultKeyboard: KeyboardLayoutKind.fromId(prefs.getString(_kKeyboard)),
      voiceLocale: prefs.getString(_kVoiceLocale) ?? 'ur-PK',
      ttsRate: prefs.getDouble(_kTtsRate) ?? 0.45,
      useBuiltInKeyboardByDefault: prefs.getBool(_kBuiltInKb) ?? true,
    );
  }

  Future<void> update(AppSettings next) async {
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, switch (next.themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    await prefs.setString(_kPaper, next.defaultPaper.id);
    await prefs.setString(_kFont, next.defaultFontFamily);
    await prefs.setDouble(_kFontSize, next.defaultFontSize);
    await prefs.setString(_kKeyboard, next.defaultKeyboard.id);
    await prefs.setString(_kVoiceLocale, next.voiceLocale);
    await prefs.setDouble(_kTtsRate, next.ttsRate);
    await prefs.setBool(_kBuiltInKb, next.useBuiltInKeyboardByDefault);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier();
});
