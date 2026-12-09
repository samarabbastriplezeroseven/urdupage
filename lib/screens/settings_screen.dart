import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/settings_repository.dart';
import '../keyboards/keyboard_layouts.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings • ترتیبات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionHeader(context, 'Appearance & Paper'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('App Theme'),
                  trailing: DropdownButton<ThemeMode>(
                    value: settings.themeMode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                      DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                      DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                    ],
                    onChanged: (v) {
                      if (v != null) notifier.update(settings.copyWith(themeMode: v));
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Default Paper Style'),
                  trailing: DropdownButton<PaperTheme>(
                    value: settings.defaultPaper,
                    underline: const SizedBox.shrink(),
                    items: PaperTheme.values
                        .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) notifier.update(settings.copyWith(defaultPaper: v));
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionHeader(context, 'Typography & Keyboard Defaults'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.font_download_outlined),
                  title: const Text('Default Font Family'),
                  trailing: DropdownButton<String>(
                    value: settings.defaultFontFamily,
                    underline: const SizedBox.shrink(),
                    items: AppFonts.options
                        .map((f) => DropdownMenuItem(
                              value: f.family,
                              child: Text(f.displayName),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        notifier.update(settings.copyWith(defaultFontFamily: v));
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.format_size),
                      const SizedBox(width: 14),
                      Text('Default Font Size (${settings.defaultFontSize.round()} pt)'),
                      Expanded(
                        child: Slider(
                          value: settings.defaultFontSize,
                          min: 14,
                          max: 36,
                          divisions: 22,
                          onChanged: (v) =>
                              notifier.update(settings.copyWith(defaultFontSize: v)),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.keyboard_outlined),
                  title: const Text('Default Keyboard Layout'),
                  trailing: DropdownButton<KeyboardLayoutKind>(
                    value: settings.defaultKeyboard,
                    underline: const SizedBox.shrink(),
                    items: KeyboardLayoutKind.values
                        .map((k) => DropdownMenuItem(
                              value: k,
                              child: Text('${k.englishLabel} (${k.nativeLabel})'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        notifier.update(settings.copyWith(defaultKeyboard: v));
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.keyboard_alt_outlined),
                  title: const Text('Use Built-in Urdu Keyboard by Default'),
                  subtitle: const Text('Switchable anytime from the editor toolbar'),
                  value: settings.useBuiltInKeyboardByDefault,
                  onChanged: (v) => notifier.update(
                    settings.copyWith(useBuiltInKeyboardByDefault: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionHeader(context, 'Voice Typing & Read Aloud'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Voice & Speech Language'),
                  trailing: DropdownButton<String>(
                    value: settings.voiceLocale,
                    underline: const SizedBox.shrink(),
                    items: VoiceLocales.all
                        .map((l) => DropdownMenuItem(value: l.code, child: Text(l.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) notifier.update(settings.copyWith(voiceLocale: v));
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.speed),
                      const SizedBox(width: 14),
                      Text('TTS Speed (${settings.ttsRate.toStringAsFixed(2)}x)'),
                      Expanded(
                        child: Slider(
                          value: settings.ttsRate,
                          min: 0.25,
                          max: 0.90,
                          divisions: 13,
                          onChanged: (v) =>
                              notifier.update(settings.copyWith(ttsRate: v)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionHeader(context, 'Open-Source Fonts & Attributions'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'UrduPage (com.jambertech.urdupage)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '100% clean-room offline Urdu & Arabic desktop-class mobile editor. '
                    'Bundled fonts and Quran text use permissive open licenses:',
                  ),
                  const SizedBox(height: 10),
                  ...AppFonts.options.map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• ${f.displayName}: ${f.licenseNote}',
                            style: const TextStyle(fontSize: 12.5)),
                      )),
                  const Text(
                    '• Quran Arabic & Urdu Translation: quran-json (MIT / CC-BY-SA)',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppPalette.emerald,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
