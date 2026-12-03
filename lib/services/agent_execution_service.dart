import 'dart:convert';

import '../agents/agent_models.dart';
import '../agents/mcp_client.dart';
import '../local_ai.dart';

typedef AgentInstructionFormatter = String Function(String instruction);

/// Runs an agent task against the local model and its selected MCP servers.
class AgentExecutionService {
  AgentExecutionService({
    required this.ai,
    required this.mcpClient,
    required this.formatInstruction,
  });

  final LocalAi ai;
  final McpClient mcpClient;
  final AgentInstructionFormatter formatInstruction;
  static const maxToolCalls = 6;

  Future<String> run(AgentProfile agent, AgentTask task) async {
    if (!ai.installed) throw StateError('Modelo local indisponível');
    await ai.ensureModelForCategory(agent.mode.category);

    final servers = mcpClient.servers
        .where(
          (server) => agent.mcpServerIds.contains(server.id) && server.enabled,
        )
        .toList();
    final availableTools = <String, (McpServer, String)>{};
    final toolSpecs = <Map<String, dynamic>>[];
    for (final server in servers) {
      for (final tool in await mcpClient.listTools(server)) {
        final name = tool['name'];
        if (name is! String || name.isEmpty) continue;
        final key = '${server.id}::$name';
        availableTools[key] = (server, name);
        toolSpecs.add({
          'name': key,
          'description': tool['description'] ?? '',
          'inputSchema': tool['inputSchema'] ?? const {'type': 'object'},
        });
      }
    }

    var prompt = task.instructions;
    for (var call = 0; call <= maxToolCalls; call++) {
      final toolInstructions = toolSpecs.isEmpty
          ? ''
          : '\nFerramentas MCP disponíveis: ${jsonEncode(toolSpecs)}. '
                'Se precisar chamar uma ferramenta, responda somente com JSON '
                '{"tool":"<nome completo>","arguments":{...}}. '
                'Quando concluir, responda somente com JSON {"final":"resposta"}. '
                'Use apenas ferramentas listadas.';
      final response = StringBuffer();
      await for (final chunk in ai.generate(
        formatInstruction(
          'Atue como agente "${agent.name}". ${agent.instructions}\n'
          'Execute a tarefa original sem perder seu contexto. $toolInstructions',
        ),
        'Tarefa original: ${task.instructions}\nContexto recente: $prompt',
      )) {
        response.write(chunk);
      }

      final text = response.toString().trim();
      if (text.isEmpty) {
        throw StateError('O modelo retornou uma resposta vazia.');
      }
      if (toolSpecs.isEmpty) return text;

      final decision = _decodeDecision(text);
      if (decision == null) return text;
      final finalText = decision['final'];
      if (finalText is String) return finalText;

      final toolName = decision['tool'];
      if (toolName == null) return text;
      final target = toolName is String ? availableTools[toolName] : null;
      if (target == null) {
        throw StateError('O agente solicitou uma ferramenta MCP desconhecida.');
      }
      if (call == maxToolCalls) {
        throw StateError(
          'O agente atingiu o limite de chamadas MCP desta tarefa.',
        );
      }
      final rawArguments = decision['arguments'];
      final arguments = rawArguments is Map
          ? rawArguments.map((key, value) => MapEntry(key.toString(), value))
          : <String, dynamic>{};
      final result = await mcpClient.callTool(target.$1, target.$2, arguments);
      prompt =
          'Resultado da ferramenta $toolName: ${jsonEncode(result)}\n'
          'Continue a tarefa. Use outra ferramenta se necessário ou responda '
          'com {"final":"resposta final"}.';
    }
    throw StateError('Não foi possível concluir a tarefa do agente.');
  }

  Map<String, dynamic>? _decodeDecision(String text) {
    try {
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      final start = text.indexOf('{');
      final end = text.lastIndexOf('}');
      if (start < 0 || end <= start) return null;
      try {
        final decoded = jsonDecode(text.substring(start, end + 1));
        return decoded is Map<String, dynamic> ? decoded : null;
      } on FormatException {
        return null;
      }
    }
  }
}
