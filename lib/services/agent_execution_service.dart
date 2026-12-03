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
    final sessions = <McpToolSession>[];
    try {
      final availableTools = <String, (McpToolSession, String)>{};
      final toolSpecs = <Map<String, dynamic>>[];
      for (final server in servers) {
        final session = await mcpClient.connect(server);
        sessions.add(session);
        for (final tool in await session.listTools()) {
          final name = tool['name'];
          if (name is! String || name.isEmpty) continue;
          final key = '${server.id}::$name';
          availableTools[key] = (session, name);
          toolSpecs.add({
            'name': key,
            'description': tool['description'] ?? '',
            'inputSchema': tool['inputSchema'] ?? const {'type': 'object'},
          });
        }
      }

      var prompt = 'Tarefa: ${task.title}\n${task.instructions}';
      var toolCalls = 0;
      var retriedInvalidResponse = false;
      for (var turn = 0; turn <= maxToolCalls + 1; turn++) {
        final toolInstructions = toolSpecs.isEmpty
            ? '\nConclua a tarefa e responda diretamente.'
            : '\nFerramentas MCP disponíveis: ${jsonEncode(toolSpecs)}. '
                  'Você deve usar essas ferramentas quando forem necessárias '
                  'para executar a tarefa. Responda somente com um objeto JSON '
                  '{"tool":"<nome completo>","arguments":{...}} para chamar '
                  'uma ferramenta, ou {"final":"resultado concluído"} quando '
                  'terminar. Não escreva planos ou explicações fora do JSON. '
                  'Use apenas as ferramentas listadas e siga o inputSchema.';
        final response = StringBuffer();
        await for (final chunk in ai.generate(
          formatInstruction(
            'Atue como agente "${agent.name}". ${agent.instructions}\n'
            'Execute a tarefa, use ferramentas MCP reais quando necessário e '
            'continue até ter um resultado. $toolInstructions',
          ),
          'Tarefa original: ${task.title}\n${task.instructions}\n'
          'Contexto e resultados recentes: $prompt',
        )) {
          response.write(chunk);
        }

        final text = response.toString().trim();
        if (text.isEmpty) {
          throw StateError('O modelo retornou uma resposta vazia.');
        }
        if (toolSpecs.isEmpty) return text;

        final decision = _decodeDecision(text);
        if (decision == null) {
          if (!retriedInvalidResponse) {
            retriedInvalidResponse = true;
            prompt =
                'A resposta anterior não era JSON válido: $text\n'
                'Reformule em um único objeto JSON. Use '
                '{"tool":"nome","arguments":{}} para uma chamada ou '
                '{"final":"resultado"} para terminar.';
            continue;
          }
          throw StateError(
            'O modelo não retornou uma chamada MCP ou resultado final em JSON. '
            'Tente novamente ou simplifique a tarefa.',
          );
        }
        final finalText = decision['final'];
        if (finalText is String && finalText.trim().isNotEmpty) {
          return finalText.trim();
        }

        final toolName = decision['tool'];
        final target = toolName is String ? availableTools[toolName] : null;
        if (target == null) {
          throw StateError(
            'O agente solicitou uma ferramenta MCP desconhecida.',
          );
        }
        if (toolCalls >= maxToolCalls) {
          throw StateError(
            'O agente atingiu o limite de $maxToolCalls chamadas MCP desta tarefa.',
          );
        }
        final rawArguments = decision['arguments'];
        if (rawArguments is! Map) {
          throw StateError(
            'A chamada MCP não incluiu argumentos JSON válidos.',
          );
        }
        final arguments = rawArguments.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final result = await target.$1.callTool(target.$2, arguments);
        toolCalls++;
        prompt =
            'Tarefa: ${task.title}\n${task.instructions}\n'
            'Resultado da ferramenta $toolName: ${jsonEncode(result)}\n'
            'Continue até concluir. Use outra ferramenta se necessário ou '
            'responda com {"final":"resultado concluído"}.';
      }
      throw StateError('Não foi possível concluir a tarefa do agente.');
    } finally {
      for (final session in sessions.reversed) {
        try {
          await session.close();
        } on Object {
          // A server may already have exited; keep closing the other sessions.
        }
      }
    }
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
