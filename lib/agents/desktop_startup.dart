import 'dart:io';

import 'package:flutter/foundation.dart';

class DesktopStartup {
  const DesktopStartup();

  bool get supported =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  Future<File?> _entry() async {
    if (!supported) return null;
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'];
      if (appData == null || appData.isEmpty) return null;
      return File(
        '$appData\\Microsoft\\Windows\\Start Menu\\Programs\\Startup\\AI Tools.vbs',
      );
    }
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    if (Platform.isMacOS) {
      return File('$home/Library/LaunchAgents/com.example.aiTools.plist');
    }
    final config = Platform.environment['XDG_CONFIG_HOME'] ?? '$home/.config';
    return File('$config/autostart/ai-tools.desktop');
  }

  Future<bool> get isEnabled async {
    try {
      return await (await _entry())?.exists() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final entry = await _entry();
    if (entry == null) {
      throw UnsupportedError('Inicialização não disponível nesta plataforma.');
    }
    if (!enabled) {
      if (await entry.exists()) await entry.delete();
      return;
    }

    await entry.parent.create(recursive: true);
    final executable = Platform.resolvedExecutable;
    if (Platform.isWindows) {
      final safePath = executable.replaceAll('"', '""');
      await entry.writeAsString(
        'Set shell = CreateObject("WScript.Shell")\r\n'
        'shell.Run Chr(34) & "$safePath" & Chr(34) & " --background", 0, False\r\n',
      );
    } else if (Platform.isMacOS) {
      final safePath = _xmlEscape(executable);
      await entry.writeAsString('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.example.aiTools</string>
  <key>ProgramArguments</key><array><string>$safePath</string><string>--background</string></array>
  <key>RunAtLoad</key><true/>
</dict></plist>
''');
    } else {
      final safePath = executable
          .replaceAll('\\', '\\\\')
          .replaceAll('"', '\\"')
          .replaceAll('%', '%%');
      await entry.writeAsString('''[Desktop Entry]
Type=Application
Name=AI Tools
Exec="$safePath" --background
Terminal=false
X-GNOME-Autostart-enabled=true
''');
    }
  }

  String _xmlEscape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
