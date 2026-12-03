import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/tool_definitions.dart';

class HistoryItem {
  const HistoryItem({
    required this.tool,
    required this.input,
    required this.output,
  });

  final Tool tool;
  final String input;
  final String output;
}

/// Stores recent tool results on this device.
class HistoryService {
  HistoryService({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'ai_tools_history';
  static const maxEntries = 50;
  final SharedPreferencesAsync _preferences;

  Future<List<HistoryItem>> load() async {
    final stored = await _preferences.getStringList(_key) ?? const [];
    final entries = <HistoryItem>[];
    for (final value in stored) {
      try {
        final json = jsonDecode(value);
        if (json is! Map<String, dynamic>) continue;
        final toolName = json['tool'];
        final input = json['input'];
        final output = json['output'];
        if (toolName is! String || input is! String || output is! String) {
          continue;
        }
        final matchingTools = Tool.values.where(
          (tool) => tool.name == toolName,
        );
        if (matchingTools.isEmpty) continue;
        entries.add(
          HistoryItem(tool: matchingTools.first, input: input, output: output),
        );
      } catch (_) {
        // Skip one damaged record while keeping the rest of the history.
      }
      if (entries.length == maxEntries) break;
    }
    return entries;
  }

  Future<void> save(Iterable<HistoryItem> entries) =>
      _preferences.setStringList(
        _key,
        entries
            .take(maxEntries)
            .map(
              (entry) => jsonEncode({
                'tool': entry.tool.name,
                'input': entry.input,
                'output': entry.output,
              }),
            )
            .toList(),
      );
}
