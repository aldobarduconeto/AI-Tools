import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class McpServer {
  const McpServer({
    required this.id,
    required this.name,
    required this.command,
    this.arguments = const [],
    this.environment = const {},
    this.workingDirectory,
    this.url,
    this.headers = const {},
    this.enabled = true,
  });

  final String id;
  final String name;
  final String command;
  final List<String> arguments;
  final Map<String, String> environment;
  final String? workingDirectory;
  final String? url;
  final Map<String, String> headers;
  final bool enabled;
  bool get isRemote => url != null && url!.isNotEmpty;

  factory McpServer.fromJson(Map<String, dynamic> json) => McpServer(
    id: json['id'] as String,
    name: json['name'] as String,
    command: json['command'] as String,
    arguments: (json['arguments'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(),
    environment: (json['environment'] as Map? ?? const {}).map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    ),
    workingDirectory: json['workingDirectory'] as String?,
    url: json['url'] as String?,
    headers: (json['headers'] as Map? ?? const {}).map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    ),
    enabled: json['enabled'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'command': command,
    'arguments': arguments,
    'environment': environment,
    'workingDirectory': workingDirectory,
    'url': url,
    'headers': headers,
    'enabled': enabled,
  };
}

/// MCP client for local stdio servers. A session stays alive for the full
/// agent run so server state and request IDs are preserved across tool calls.
class McpClient extends ChangeNotifier {
  static const _key = 'ai_tools_mcp_servers_v1';
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final List<McpServer> _servers = [];
  Future<void>? _loadFuture;

  List<McpServer> get servers => List.unmodifiable(_servers);

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final saved = await _prefs.getString(_key);
      if (saved != null) {
        try {
          final values = jsonDecode(saved);
          if (values is List) {
            for (final value in values.whereType<Map>()) {
              try {
                final server = McpServer.fromJson(
                  value.cast<String, dynamic>(),
                );
                _servers.removeWhere((item) => item.id == server.id);
                _servers.add(server);
              } on Object {
                // Skip corrupt entries without discarding valid server records.
              }
            }
          }
        } on FormatException {
          // Keep an empty, editable registry when the saved JSON is damaged.
        }
      }
    } on Object {
      // Storage may be temporarily unavailable; the registry can still be used
      // in memory for this session.
    } finally {
      notifyListeners();
    }
  }

  Future<void> _save() => _prefs.setString(
    _key,
    jsonEncode(_servers.map((server) => server.toJson()).toList()),
  );

  Future<void> add(McpServer server) async {
    await load();
    _servers.removeWhere((item) => item.id == server.id);
    _servers.add(server);
    await _save();
    notifyListeners();
  }

  Future<void> importServers(List<McpServer> discovered) async {
    await load();
    for (final server in discovered) {
      final index = _servers.indexWhere((item) => item.id == server.id);
      final wasEnabled = index >= 0 ? _servers[index].enabled : server.enabled;
      _servers.removeWhere((item) => item.id == server.id);
      _servers.add(
        McpServer(
          id: server.id,
          name: server.name,
          command: server.command,
          arguments: server.arguments,
          environment: server.environment,
          workingDirectory: server.workingDirectory,
          url: server.url,
          headers: server.headers,
          enabled: wasEnabled,
        ),
      );
    }
    if (discovered.isNotEmpty) {
      await _save();
      notifyListeners();
    }
  }

  Future<void> remove(String id) async {
    await load();
    _servers.removeWhere((server) => server.id == id);
    await _save();
    notifyListeners();
  }

  Future<void> setEnabled(McpServer server, bool enabled) => add(
    McpServer(
      id: server.id,
      name: server.name,
      command: server.command,
      arguments: server.arguments,
      environment: server.environment,
      workingDirectory: server.workingDirectory,
      url: server.url,
      headers: server.headers,
      enabled: enabled,
    ),
  );

  /// Imports MCP server definitions from common desktop client config files.
  /// This scans configuration; it does not execute imported commands.
  Future<List<McpServer>> scanInstalled() async {
    if (!_desktopSupported) return const [];
    final home =
        Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];
    if (home == null || home.isEmpty) return const [];

    final appData =
        Platform.environment['APPDATA'] ??
        '$home${Platform.pathSeparator}AppData${Platform.pathSeparator}Roaming';
    final candidates = <String>{
      _join(home, '.cursor', 'mcp.json'),
      _join(home, '.claude.json'),
      _join(home, '.claude', 'settings.json'),
      _join(home, '.claude', 'settings.local.json'),
      _join(home, '.gemini', 'settings.json'),
      _join(home, '.codeium', 'windsurf', 'mcp_config.json'),
      _join(home, '.cline', 'mcp_settings.json'),
      _join(home, '.roo', 'mcp.json'),
      _join(Directory.current.path, '.mcp.json'),
      _join(Directory.current.path, '.cursor', 'mcp.json'),
      _join(Directory.current.path, '.vscode', 'mcp.json'),
    };
    if (Platform.isWindows) {
      candidates.addAll([
        _join(appData, 'Claude', 'claude_desktop_config.json'),
        _join(appData, 'Cursor', 'User', 'settings.json'),
        _join(appData, 'Code', 'User', 'settings.json'),
        _join(appData, 'Code', 'User', 'mcp.json'),
      ]);
    } else if (Platform.isMacOS) {
      candidates.addAll([
        _join(
          home,
          'Library',
          'Application Support',
          'Claude',
          'claude_desktop_config.json',
        ),
        _join(
          home,
          'Library',
          'Application Support',
          'Cursor',
          'User',
          'settings.json',
        ),
        _join(
          home,
          'Library',
          'Application Support',
          'Code',
          'User',
          'settings.json',
        ),
        _join(
          home,
          'Library',
          'Application Support',
          'Code',
          'User',
          'mcp.json',
        ),
        _join(home, 'Library', 'Application Support', 'Zed', 'settings.json'),
      ]);
    } else {
      candidates.addAll([
        _join(home, '.config', 'Claude', 'claude_desktop_config.json'),
        _join(home, '.config', 'Cursor', 'User', 'settings.json'),
        _join(home, '.config', 'Code', 'User', 'settings.json'),
        _join(home, '.config', 'Code', 'User', 'mcp.json'),
        _join(home, '.config', 'zed', 'settings.json'),
      ]);
    }

    final found = <String, McpServer>{};
    for (final path in candidates) {
      try {
        final file = File(path);
        if (!await file.exists()) continue;
        final root = _decodeJsonc(await file.readAsString());
        if (root is! Map) continue;
        final section = _serverSection(root);
        if (section is! Map) continue;
        for (final entry in section.entries) {
          if (entry.value is! Map) continue;
          final value = (entry.value as Map).cast<String, dynamic>();
          final rawCommand = value['command'];
          final commandMap = rawCommand is Map
              ? rawCommand.cast<String, dynamic>()
              : null;
          final command = commandMap?['path'] ?? rawCommand;
          final url = value['url'];
          if (url is! String &&
              (command is! String || command.trim().isEmpty)) {
            continue;
          }
          final rawArgs = value['args'];
          final args = rawArgs is List ? rawArgs : commandMap?['args'];
          final rawEnv = value['env'] ?? commandMap?['env'];
          final env = rawEnv is Map
              ? rawEnv.map(
                  (key, item) => MapEntry(key.toString(), item.toString()),
                )
              : const <String, String>{};
          final name = entry.key.toString();
          final stableId =
              'mcp_${base64Url.encode(utf8.encode('$path::$name')).replaceAll('=', '')}';
          found[stableId] = McpServer(
            id: stableId,
            name: name,
            command: command is String ? command.trim() : '',
            arguments: args is List
                ? args.whereType<String>().toList()
                : const [],
            environment: env,
            workingDirectory:
                value['cwd'] as String? ?? value['workingDirectory'] as String?,
            url: url is String ? url : null,
            headers: (value['headers'] is Map)
                ? (value['headers'] as Map).map(
                    (key, item) => MapEntry(key.toString(), item.toString()),
                  )
                : const {},
          );
        }
      } on Object {
        // Ignore unreadable, malformed, or unsupported client config files.
      }
    }
    return found.values.toList();
  }

  Future<McpToolSession> connect(McpServer server) {
    if (!server.enabled) {
      throw StateError('Servidor MCP desativado: ${server.name}');
    }
    return server.isRemote
        ? HttpMcpSession.start(server)
        : McpSession.start(server);
  }

  Future<List<Map<String, dynamic>>> listTools(McpServer server) async {
    final session = await connect(server);
    try {
      return await session.listTools();
    } finally {
      await session.close();
    }
  }

  bool get _desktopSupported =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  String _join(
    String first,
    String second, [
    String? third,
    String? fourth,
    String? fifth,
    String? sixth,
  ]) => [
    first,
    second,
    ?third,
    ?fourth,
    ?fifth,
    ?sixth,
  ].join(Platform.pathSeparator);

  Object? _serverSection(Map root) {
    final mcp = root['mcp'];
    if (root['mcpServers'] is Map) return root['mcpServers'];
    if (mcp is Map && mcp['servers'] is Map) return mcp['servers'];
    if (root['context_servers'] is Map) return root['context_servers'];
    if (root['contextServers'] is Map) return root['contextServers'];
    return null;
  }

  Object? _decodeJsonc(String source) {
    final clean = StringBuffer();
    var inString = false;
    var escaped = false;
    var lineComment = false;
    var blockComment = false;
    for (var i = 0; i < source.length; i++) {
      final char = source[i];
      final next = i + 1 < source.length ? source[i + 1] : '';
      if (lineComment) {
        if (char == '\n' || char == '\r') {
          lineComment = false;
          clean.write(char);
        }
        continue;
      }
      if (blockComment) {
        if (char == '*' && next == '/') {
          blockComment = false;
          i++;
        } else if (char == '\n' || char == '\r') {
          clean.write(char);
        }
        continue;
      }
      if (inString) {
        clean.write(char);
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == '"') {
          inString = false;
        }
        continue;
      }
      if (char == '"') {
        inString = true;
        clean.write(char);
      } else if (char == '/' && next == '/') {
        lineComment = true;
        i++;
      } else if (char == '/' && next == '*') {
        blockComment = true;
        i++;
      } else {
        clean.write(char);
      }
    }
    final withoutComments = clean.toString();
    final noTrailingCommas = StringBuffer();
    inString = false;
    escaped = false;
    for (var i = 0; i < withoutComments.length; i++) {
      final char = withoutComments[i];
      if (inString) {
        noTrailingCommas.write(char);
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == '"') {
          inString = false;
        }
      } else if (char == '"') {
        inString = true;
        noTrailingCommas.write(char);
      } else if (char == ',') {
        var next = i + 1;
        while (next < withoutComments.length &&
            RegExp(r'\s').hasMatch(withoutComments[next])) {
          next++;
        }
        if (next >= withoutComments.length ||
            (withoutComments[next] != '}' && withoutComments[next] != ']')) {
          noTrailingCommas.write(char);
        }
      } else {
        noTrailingCommas.write(char);
      }
    }
    return jsonDecode(noTrailingCommas.toString());
  }
}

abstract interface class McpToolSession {
  Future<List<Map<String, dynamic>>> listTools();
  Future<Map<String, dynamic>> callTool(
    String name,
    Map<String, dynamic> arguments,
  );
  Future<void> close();
}

class McpSession implements McpToolSession {
  McpSession._(this.server, this._process)
    : _lines = StreamIterator<String>(
        _process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      ) {
    _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          if (_stderr.length == 30) _stderr.removeAt(0);
          _stderr.add(line);
        });
  }

  final McpServer server;
  final Process _process;
  final StreamIterator<String> _lines;
  final List<String> _stderr = [];
  int _nextId = 0;
  bool _closed = false;
  bool _modern = false;

  static Future<McpSession> start(McpServer server) async {
    if (kIsWeb ||
        !(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      throw UnsupportedError(
        'Servidores MCP stdio estão disponíveis no desktop.',
      );
    }
    if (!server.enabled) {
      throw StateError('Servidor MCP desativado: ${server.name}');
    }
    if (server.command.trim().isEmpty) {
      throw ArgumentError('Comando MCP vazio.');
    }
    final cwd = server.workingDirectory;
    if (cwd != null &&
        cwd.trim().isNotEmpty &&
        !await Directory(cwd).exists()) {
      throw FileSystemException(
        'A pasta de trabalho do servidor não existe.',
        cwd,
      );
    }
    final process = await Process.start(
      server.command,
      server.arguments,
      runInShell: Platform.isWindows,
      workingDirectory: cwd,
      environment: {...Platform.environment, ...server.environment},
    );
    final session = McpSession._(server, process);
    try {
      try {
        await session._send('server/discover', const {}, modernRequest: true);
        session._modern = true;
      } on Object catch (error) {
        if (!_isLegacyFallback(error)) rethrow;
        await session._send('initialize', {
          'protocolVersion': '2025-03-26',
          'capabilities': const {},
          'clientInfo': {'name': 'AI Tools', 'version': '1.0.0'},
        });
        await session._notify('notifications/initialized');
      }
      return session;
    } on Object {
      await session.close();
      rethrow;
    }
  }

  static bool _isLegacyFallback(Object error) =>
      error is McpRpcException &&
      (error.code == -32601 || error.code == -32022 || error.code == -32602);

  @override
  Future<List<Map<String, dynamic>>> listTools() async {
    final tools = <Map<String, dynamic>>[];
    String? cursor;
    final seenCursors = <String>{};
    do {
      final pageParams = <String, dynamic>{};
      if (cursor != null) pageParams['cursor'] = cursor;
      final result = await _send('tools/list', pageParams);
      final page = result['tools'];
      if (page is List) {
        tools.addAll(
          page.whereType<Map>().map((tool) => tool.cast<String, dynamic>()),
        );
      }
      final next = result['nextCursor'];
      cursor = next is String && next.isNotEmpty ? next : null;
      if (cursor != null && !seenCursors.add(cursor)) {
        throw StateError('O servidor MCP repetiu um cursor de paginação.');
      }
    } while (cursor != null);
    return tools;
  }

  @override
  Future<Map<String, dynamic>> callTool(
    String name,
    Map<String, dynamic> arguments,
  ) => _send('tools/call', {'name': name, 'arguments': arguments});

  Future<Map<String, dynamic>> _send(
    String method,
    Map<String, dynamic> args, {
    Duration timeout = const Duration(seconds: 60),
    bool modernRequest = false,
  }) async {
    if (_closed) throw StateError('Sessão MCP já encerrada.');
    final id = ++_nextId;
    final params = Map<String, dynamic>.from(args);
    if (_modern || modernRequest) {
      params['_meta'] = {
        'io.modelcontextprotocol/protocolVersion': '2026-07-28',
        'io.modelcontextprotocol/clientCapabilities': const {},
        'io.modelcontextprotocol/clientInfo': {
          'name': 'AI Tools',
          'version': '1.0.0',
        },
      };
    }
    _process.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    await _process.stdin.flush();
    while (await _lines.moveNext().timeout(timeout)) {
      final line = _lines.current.trim();
      if (line.isEmpty) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException {
        continue;
      }
      if (decoded is! Map || decoded['id'] != id) continue;
      final error = decoded['error'];
      if (error != null) {
        final code = error is Map && error['code'] is int
            ? error['code'] as int
            : null;
        throw McpRpcException(code, 'MCP ${server.name}: $error');
      }
      final result = decoded['result'];
      if (result is! Map) {
        throw FormatException(
          'Resposta inválida do servidor MCP ${server.name}.',
        );
      }
      return result.cast<String, dynamic>();
    }
    throw StateError(
      'Servidor MCP ${server.name} encerrou sem responder. ${_stderr.join(' ')}',
    );
  }

  Future<void> _notify(String method) async {
    _process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', 'method': method}));
    await _process.stdin.flush();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    try {
      if (!_modern) {
        await _send('shutdown', const {}, timeout: const Duration(seconds: 2));
        _process.stdin.writeln(
          jsonEncode({'jsonrpc': '2.0', 'method': 'exit'}),
        );
        await _process.stdin.flush();
      }
    } on Object {
      // A server may already have exited; still release process and stream.
    }
    _closed = true;
    await _lines.cancel();
    try {
      await _process.stdin.close();
      await _process.exitCode.timeout(const Duration(seconds: 2));
    } on Object {
      _process.kill();
      await _process.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () => -1,
      );
    }
  }
}

/// Streamable HTTP transport for local and hosted MCP endpoints. It probes
/// the stateless 2026 protocol first and falls back to the 2025 handshake.
class HttpMcpSession implements McpToolSession {
  HttpMcpSession._(this.server, this._endpoint);

  final McpServer server;
  final Uri _endpoint;
  final HttpClient _client = HttpClient();
  String _protocolVersion = '2026-07-28';
  String? _sessionId;
  int _nextId = 0;
  bool _modern = false;
  bool _closed = false;

  static Future<HttpMcpSession> start(McpServer server) async {
    if (!server.enabled) {
      throw StateError('Servidor MCP desativado: ${server.name}');
    }
    final source = server.url;
    if (source == null || source.trim().isEmpty) {
      throw ArgumentError('Informe a URL do servidor MCP.');
    }
    final endpoint = Uri.tryParse(source.trim());
    if (endpoint == null ||
        !endpoint.hasAuthority ||
        (endpoint.scheme != 'http' && endpoint.scheme != 'https')) {
      throw FormatException('URL MCP inválida: use http:// ou https://.');
    }
    final session = HttpMcpSession._(server, endpoint);
    try {
      await session._send('server/discover', const {}, probeModern: true);
      session._modern = true;
      return session;
    } on Object catch (probeError) {
      if (!_isLegacyFallback(probeError)) {
        session._client.close(force: true);
        rethrow;
      }
      try {
        final response = await session._send('initialize', {
          'protocolVersion': '2025-03-26',
          'capabilities': const {},
          'clientInfo': {'name': 'AI Tools', 'version': '1.0.0'},
        });
        final negotiated = response['protocolVersion'];
        if (negotiated is String) session._protocolVersion = negotiated;
        await session._notify('notifications/initialized');
        return session;
      } on Object {
        session._client.close(force: true);
        rethrow;
      }
    }
  }

  static bool _isLegacyFallback(Object error) {
    if (error is McpHttpException) {
      return error.statusCode == HttpStatus.notFound ||
          error.statusCode == HttpStatus.methodNotAllowed ||
          error.statusCode == HttpStatus.badRequest;
    }
    if (error is McpRpcException) {
      return error.code == -32601 ||
          error.code == -32022 ||
          error.code == -32602;
    }
    return false;
  }

  @override
  Future<List<Map<String, dynamic>>> listTools() async {
    final tools = <Map<String, dynamic>>[];
    String? cursor;
    final seen = <String>{};
    do {
      final pageParams = <String, dynamic>{};
      if (cursor != null) pageParams['cursor'] = cursor;
      final result = await _send('tools/list', pageParams);
      final page = result['tools'];
      if (page is List) {
        tools.addAll(
          page.whereType<Map>().map((tool) => tool.cast<String, dynamic>()),
        );
      }
      final next = result['nextCursor'];
      cursor = next is String && next.isNotEmpty ? next : null;
      if (cursor != null && !seen.add(cursor)) {
        throw StateError('O servidor MCP repetiu um cursor de paginação.');
      }
    } while (cursor != null);
    return tools;
  }

  @override
  Future<Map<String, dynamic>> callTool(
    String name,
    Map<String, dynamic> arguments,
  ) => _send('tools/call', {'name': name, 'arguments': arguments});

  Future<Map<String, dynamic>> _send(
    String method,
    Map<String, dynamic> params, {
    bool probeModern = false,
  }) async {
    if (_closed) throw StateError('Sessão MCP HTTP encerrada.');
    final id = ++_nextId;
    final bodyParams = Map<String, dynamic>.from(params);
    final isModernRequest = _modern || probeModern;
    final headers = <String, String>{
      for (final entry in server.headers.entries)
        entry.key.toLowerCase(): entry.value,
      'content-type': 'application/json',
      'accept': 'application/json, text/event-stream',
    };
    if (isModernRequest) {
      bodyParams['_meta'] = {
        'io.modelcontextprotocol/protocolVersion': '2026-07-28',
        'io.modelcontextprotocol/clientCapabilities': const {},
        'io.modelcontextprotocol/clientInfo': {
          'name': 'AI Tools',
          'version': '1.0.0',
        },
      };
      headers['mcp-protocol-version'] = '2026-07-28';
      headers['mcp-method'] = method;
      final toolName = params['name'];
      if (method == 'tools/call' && toolName is String) {
        headers['mcp-name'] = toolName;
      }
    } else if (_protocolVersion != '2025-03-26') {
      headers['mcp-protocol-version'] = _protocolVersion;
    }
    if (_sessionId != null) headers['mcp-session-id'] = _sessionId!;

    final request = await _client
        .postUrl(_endpoint)
        .timeout(const Duration(seconds: 20));
    headers.forEach(request.headers.set);
    request.write(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': bodyParams,
      }),
    );
    final response = await request.close().timeout(const Duration(seconds: 60));
    final returnedSession = response.headers.value('Mcp-Session-Id');
    if (returnedSession != null) _sessionId = returnedSession;
    final responseText = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw McpHttpException(
        response.statusCode,
        responseText.isEmpty ? response.reasonPhrase : responseText,
      );
    }
    if (response.statusCode == HttpStatus.accepted && responseText.isEmpty) {
      return const {};
    }
    final rpc = _decodeRpcResponse(responseText, id);
    if (rpc['error'] != null) {
      final error = rpc['error'];
      final code = error is Map && error['code'] is int
          ? error['code'] as int
          : null;
      throw McpRpcException(code, error.toString());
    }
    final result = rpc['result'];
    if (result is! Map) {
      throw const FormatException('Resposta MCP HTTP sem result válido.');
    }
    return result.cast<String, dynamic>();
  }

  Map<String, dynamic> _decodeRpcResponse(String body, int id) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['id'] == id) {
        return decoded.cast<String, dynamic>();
      }
    } on FormatException {
      // Streamable HTTP may wrap JSON-RPC in Server-Sent Events.
    }
    final events = <String>[];
    final data = <String>[];
    for (final line in const LineSplitter().convert(body)) {
      if (line.isEmpty) {
        if (data.isNotEmpty) {
          events.add(data.join('\n'));
          data.clear();
        }
      } else if (line.startsWith('data:')) {
        data.add(line.substring(5).trimLeft());
      }
    }
    if (data.isNotEmpty) events.add(data.join('\n'));
    for (final event in events) {
      try {
        final decoded = jsonDecode(event);
        if (decoded is Map && decoded['id'] == id) {
          return decoded.cast<String, dynamic>();
        }
      } on FormatException {
        continue;
      }
    }
    throw const FormatException(
      'O servidor MCP HTTP não retornou uma resposta JSON-RPC correspondente.',
    );
  }

  Future<void> _notify(String method) async {
    final headers = <String, String>{
      for (final entry in server.headers.entries)
        entry.key.toLowerCase(): entry.value,
      'content-type': 'application/json',
      'accept': 'application/json, text/event-stream',
    };
    if (_sessionId != null) headers['mcp-session-id'] = _sessionId!;
    if (_protocolVersion != '2025-03-26') {
      headers['mcp-protocol-version'] = _protocolVersion;
    }
    final request = await _client.postUrl(_endpoint);
    headers.forEach(request.headers.set);
    request.write(jsonEncode({'jsonrpc': '2.0', 'method': method}));
    final response = await request.close().timeout(const Duration(seconds: 20));
    await response.drain<void>();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw McpHttpException(response.statusCode, response.reasonPhrase);
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (!_modern && _sessionId != null) {
      try {
        final request = await _client.deleteUrl(_endpoint);
        for (final entry in server.headers.entries) {
          request.headers.set(entry.key, entry.value);
        }
        request.headers.set('mcp-session-id', _sessionId!);
        request.headers.set('mcp-protocol-version', _protocolVersion);
        final response = await request.close().timeout(
          const Duration(seconds: 2),
        );
        await response.drain<void>();
      } on Object {
        // Session cleanup is best-effort; the server may not assign IDs.
      }
    }
    _client.close(force: true);
  }
}

class McpHttpException implements Exception {
  const McpHttpException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'HTTP $statusCode: $message';
}

class McpRpcException implements Exception {
  const McpRpcException(this.code, this.message);
  final int? code;
  final String message;
  @override
  String toString() => 'MCP JSON-RPC${code == null ? '' : ' $code'}: $message';
}
