import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class McpServer {
  const McpServer({required this.id, required this.name, required this.command, this.arguments = const [], this.environment = const {}, this.workingDirectory, this.enabled = true});
  final String id;
  final String name;
  final String command;
  final List<String> arguments;
  final Map<String, String> environment;
  final String? workingDirectory;
  final bool enabled;
  factory McpServer.fromJson(Map<String, dynamic> json) => McpServer(
    id: json['id'] as String, name: json['name'] as String,
    command: json['command'] as String,
    arguments: (json['arguments'] as List<dynamic>? ?? const []).cast<String>(),
    environment: (json['environment'] as Map<String, dynamic>? ?? const {}).map((key, value) => MapEntry(key, value.toString())),
    workingDirectory: json['workingDirectory'] as String?,
    enabled: json['enabled'] as bool? ?? true,
  );
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'command': command, 'arguments': arguments, 'environment': environment, 'workingDirectory': workingDirectory, 'enabled': enabled};
}

/// MCP stdio client. Each request starts a fresh server process and performs
/// the MCP initialize handshake before listing/calling tools.
class McpClient extends ChangeNotifier {
  static const _key = 'ai_tools_mcp_servers_v1';
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final List<McpServer> _servers = [];
  List<McpServer> get servers => List.unmodifiable(_servers);

  Future<void> load() async {
    final saved = await _prefs.getString(_key);
    if (saved != null) {
      try { _servers.addAll((jsonDecode(saved) as List).map((e) => McpServer.fromJson(e as Map<String, dynamic>))); } catch (_) {}
    }
    notifyListeners();
  }
  Future<void> _save() async => _prefs.setString(_key, jsonEncode(_servers.map((e) => e.toJson()).toList()));
  Future<void> add(McpServer server) async {
    _servers.removeWhere((e) => e.id == server.id || e.name == server.name);
    _servers.add(server); await _save(); notifyListeners();
  }
  Future<void> remove(String id) async { _servers.removeWhere((e) => e.id == id); await _save(); notifyListeners(); }
  Future<void> setEnabled(McpServer server, bool enabled) => add(McpServer(id: server.id, name: server.name, command: server.command, arguments: server.arguments, environment: server.environment, workingDirectory: server.workingDirectory, enabled: enabled));

  /// Imports servers from standard Claude Desktop, Cursor, and VS Code config files.
  Future<List<McpServer>> scanInstalled() async {
    if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return const [];
    final home = Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];
    if (home == null || home.isEmpty) return const [];
    final candidates = <String>[];
    candidates.add('$home${Platform.pathSeparator}.cursor${Platform.pathSeparator}mcp.json');
    if (Platform.isWindows) {
      final app = Platform.environment['APPDATA'] ?? '$home\\AppData\\Roaming';
      candidates.addAll(['$app\\Claude\\claude_desktop_config.json', '$app\\Cursor\\User\\globalStorage\\storage.json', '$app\\Code\\User\\settings.json', '$app\\Code\\User\\mcp.json']);
    } else if (Platform.isMacOS) {
      candidates.addAll(['$home/Library/Application Support/Claude/claude_desktop_config.json', '$home/Library/Application Support/Cursor/User/settings.json', '$home/Library/Application Support/Code/User/settings.json', '$home/Library/Application Support/Code/User/mcp.json']);
    } else {
      candidates.addAll(['$home/.config/Claude/claude_desktop_config.json', '$home/.config/Cursor/User/settings.json', '$home/.config/Code/User/settings.json', '$home/.config/Code/User/mcp.json']);
    }
    final found = <McpServer>[];
    for (final path in candidates) {
      try {
        final file = File(path); if (!await file.exists()) continue;
        final root = jsonDecode(await file.readAsString());
        final section = root is Map ? (root['mcpServers'] ?? (root['mcp'] is Map ? root['mcp']['servers'] : null)) : null;
        if (section is! Map) continue;
        for (final entry in section.entries) {
          if (entry.value is! Map) continue;
          final value = entry.value as Map;
          final command = value['command'];
          if (command is! String || command.trim().isEmpty) continue;
          final args = value['args'];
          final env = value['env'];
          found.add(McpServer(id: 'mcp_${entry.key}', name: entry.key.toString(), command: command, arguments: args is List ? args.whereType<String>().toList() : const [], environment: env is Map ? env.map((key, val) => MapEntry(key.toString(), val.toString())) : const {}, workingDirectory: value['cwd'] as String?));
        }
      } catch (_) { /* An unreadable or unsupported config is skipped. */ }
    }
    return found;
  }

  Future<List<Map<String, dynamic>>> listTools(McpServer server) async {
    final value = (await _request(server, 'tools/list', const {}))['tools'];
    return value is List ? value.whereType<Map<String, dynamic>>().toList() : const [];
  }

  Future<Map<String, dynamic>> callTool(McpServer server, String name, Map<String, dynamic> arguments) => _request(server, 'tools/call', {'name': name, 'arguments': arguments});

  Future<Map<String, dynamic>> _request(McpServer server, String method, Map<String, dynamic> params) async {
    if (kIsWeb || !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      throw UnsupportedError('Servidores MCP stdio estão disponíveis no app para desktop.');
    }
    if (!server.enabled) throw StateError('Servidor MCP desativado: ${server.name}');
    final process = await Process.start(server.command, server.arguments, runInShell: Platform.isWindows, workingDirectory: server.workingDirectory, environment: {...Platform.environment, ...server.environment});
    final lines = StreamIterator<String>(process.stdout.transform(utf8.decoder).transform(const LineSplitter()));
    final errors = process.stderr.transform(utf8.decoder).transform(const LineSplitter()).toList();
    var id = 0;
    Future<Map<String, dynamic>> send(String op, Map<String, dynamic> args) async {
      final requestId = ++id;
      process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'id': requestId, 'method': op, 'params': args}));
      await process.stdin.flush();
      while (await lines.moveNext().timeout(const Duration(seconds: 40))) {
        final line = lines.current;
        try {
          final message = jsonDecode(line);
          if (message is Map && message['id'] == requestId) {
            if (message['error'] != null) throw StateError('MCP ${server.name}: ${message['error']}');
            return (message['result'] as Map).cast<String, dynamic>();
          }
        } catch (error) { if (error is StateError) rethrow; }
      }
      throw StateError('Servidor MCP ${server.name} encerrou sem responder. ${(await errors).join(' ')}');
    }
    try {
      final initialized = await send('initialize', {'protocolVersion': '2025-03-26', 'capabilities': {}, 'clientInfo': {'name': 'AI Tools', 'version': '1.0.0'}});
      process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'method': 'notifications/initialized', 'params': {}}));
      if (method == 'initialize') return initialized;
      return await send(method, params);
    } finally { await lines.cancel(); process.kill(); await process.exitCode.timeout(const Duration(seconds: 2), onTimeout: () => -1); }
  }
}
