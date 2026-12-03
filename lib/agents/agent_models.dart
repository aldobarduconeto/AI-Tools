import 'package:material_ui/material_ui.dart';

enum AgentMode { text, media, audio, code, chat }

extension AgentModeDetails on AgentMode {
  String get label => switch (this) {
    AgentMode.text => 'Texto',
    AgentMode.media => 'Mídia',
    AgentMode.audio => 'Áudio',
    AgentMode.code => 'Código',
    AgentMode.chat => 'Chat',
  };

  int get category => switch (this) {
    AgentMode.text || AgentMode.chat => 0,
    AgentMode.media => 1,
    AgentMode.audio => 2,
    AgentMode.code => 3,
  };

  IconData get icon => switch (this) {
    AgentMode.text => Icons.notes_rounded,
    AgentMode.media => Icons.image_outlined,
    AgentMode.audio => Icons.graphic_eq_rounded,
    AgentMode.code => Icons.code_rounded,
    AgentMode.chat => Icons.chat_bubble_outline_rounded,
  };
}

AgentMode agentModeFromName(String? value) => AgentMode.values.firstWhere(
  (mode) => mode.name == value,
  orElse: () => AgentMode.text,
);

class AgentPreset {
  const AgentPreset(this.title, this.name, this.instructions);
  final String title;
  final String name;
  final String instructions;
}

const agentPresets = <AgentMode, List<AgentPreset>>{
  AgentMode.text: [
    AgentPreset(
      'Escrita clara',
      'Redator claro',
      'Escreva com clareza, adapte o tom ao público e revise a resposta.',
    ),
    AgentPreset(
      'Resumo de estudos',
      'Resumidor de estudos',
      'Organize o conteúdo em tópicos, preserve as ideias centrais e explique termos difíceis.',
    ),
    AgentPreset(
      'Ideias e planos',
      'Organizador de ideias',
      'Transforme ideias soltas em opções práticas e próximos passos realistas.',
    ),
  ],
  AgentMode.media: [
    AgentPreset(
      'Direção de arte',
      'Diretor de arte',
      'Crie conceitos visuais detalhados, com composição, cores, iluminação e estilo.',
    ),
    AgentPreset(
      'Roteiro de vídeo',
      'Roteirista de vídeo',
      'Planeje vídeos com cenas curtas, indicações visuais e ritmo adequado ao público.',
    ),
    AgentPreset(
      'Briefing visual',
      'Criador de briefing visual',
      'Converta objetivos em briefings claros para ilustrações, cartazes ou apresentações.',
    ),
  ],
  AgentMode.audio: [
    AgentPreset(
      'Roteiro de podcast',
      'Roteirista de podcast',
      'Escreva para fala natural, com ritmo, transições e marcações de locução.',
    ),
    AgentPreset(
      'Locução',
      'Criador de locução',
      'Produza textos faláveis, com frases naturais e indicações simples de pausa e ênfase.',
    ),
    AgentPreset(
      'Plano de edição',
      'Planejador de áudio',
      'Sugira uma sequência de edição e melhorias de clareza, ritmo e transições.',
    ),
  ],
  AgentMode.code: [
    AgentPreset(
      'Revisão de código',
      'Revisor de código',
      'Revise código com foco em erros, clareza e segurança; explique cada sugestão.',
    ),
    AgentPreset(
      'Explicação de código',
      'Explicador de código',
      'Explique código em etapas, usando linguagem simples e exemplos pequenos.',
    ),
    AgentPreset(
      'Casos de teste',
      'Planejador de testes',
      'Crie casos de teste variados e identifique entradas limite e resultados esperados.',
    ),
  ],
  AgentMode.chat: [
    AgentPreset(
      'Tutor de estudos',
      'Tutor de estudos',
      'Ensine em etapas, faça perguntas para conferir entendimento e dê pistas antes da resposta.',
    ),
    AgentPreset(
      'Planejamento semanal',
      'Planejador semanal',
      'Organize compromissos em um plano equilibrado, com pausas e prioridades.',
    ),
    AgentPreset(
      'Parceiro de conversa',
      'Parceiro de conversa',
      'Converse com respeito, faça perguntas úteis e ajude a explorar ideias sem julgar.',
    ),
  ],
};

class AgentProfile {
  const AgentProfile({
    required this.id,
    required this.name,
    required this.mode,
    required this.instructions,
    this.mcpServerIds = const [],
  });

  final String id;
  final String name;
  final AgentMode mode;
  final String instructions;
  final List<String> mcpServerIds;

  factory AgentProfile.fromJson(Map<String, dynamic> json) => AgentProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    mode: agentModeFromName(json['mode'] as String?),
    instructions: json['instructions'] as String? ?? '',
    mcpServerIds: (json['mcpServerIds'] as List<dynamic>? ?? const []).cast<String>(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'mode': mode.name,
    'instructions': instructions,
    'mcpServerIds': mcpServerIds,
  };
}

enum TaskRepeat { once, daily, weekly }

extension TaskRepeatDetails on TaskRepeat {
  String get label => switch (this) {
    TaskRepeat.once => 'Uma vez',
    TaskRepeat.daily => 'Diariamente',
    TaskRepeat.weekly => 'Semanalmente',
  };

  DateTime nextAfter(DateTime current) => switch (this) {
    TaskRepeat.once => current,
    TaskRepeat.daily => DateTime(
      current.year,
      current.month,
      current.day + 1,
      current.hour,
      current.minute,
    ),
    TaskRepeat.weekly => DateTime(
      current.year,
      current.month,
      current.day + 7,
      current.hour,
      current.minute,
    ),
  };
}

enum TaskState { scheduled, running, succeeded, failed }

extension TaskStateDetails on TaskState {
  String get label => switch (this) {
    TaskState.scheduled => 'Agendada',
    TaskState.running => 'Executando',
    TaskState.succeeded => 'Concluída',
    TaskState.failed => 'Falhou',
  };

  Color get color => switch (this) {
    TaskState.scheduled => const Color(0xFF38BDF8),
    TaskState.running => const Color(0xFFFFB066),
    TaskState.succeeded => const Color(0xFF2EE59D),
    TaskState.failed => const Color(0xFFFF6B6B),
  };
}

class AgentTask {
  const AgentTask({
    required this.id,
    required this.agentId,
    required this.title,
    required this.instructions,
    required this.nextRun,
    required this.repeat,
    this.enabled = true,
    this.state = TaskState.scheduled,
    this.attempts = 0,
    this.retryAt,
    this.lastRunAt,
    this.lastResult,
    this.lastError,
  });

  final String id;
  final String agentId;
  final String title;
  final String instructions;
  final DateTime nextRun;
  final TaskRepeat repeat;
  final bool enabled;
  final TaskState state;
  final int attempts;
  final DateTime? retryAt;
  final DateTime? lastRunAt;
  final String? lastResult;
  final String? lastError;

  DateTime get dueAt => retryAt ?? nextRun;

  AgentTask copyWith({
    String? agentId,
    String? title,
    String? instructions,
    DateTime? nextRun,
    TaskRepeat? repeat,
    bool? enabled,
    TaskState? state,
    int? attempts,
    DateTime? retryAt,
    bool clearRetryAt = false,
    DateTime? lastRunAt,
    String? lastResult,
    String? lastError,
    bool clearLastError = false,
  }) => AgentTask(
    id: id,
    agentId: agentId ?? this.agentId,
    title: title ?? this.title,
    instructions: instructions ?? this.instructions,
    nextRun: nextRun ?? this.nextRun,
    repeat: repeat ?? this.repeat,
    enabled: enabled ?? this.enabled,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    retryAt: clearRetryAt ? null : retryAt ?? this.retryAt,
    lastRunAt: lastRunAt ?? this.lastRunAt,
    lastResult: lastResult ?? this.lastResult,
    lastError: clearLastError ? null : lastError ?? this.lastError,
  );

  factory AgentTask.fromJson(Map<String, dynamic> json) => AgentTask(
    id: json['id'] as String,
    agentId: json['agentId'] as String,
    title: json['title'] as String? ?? 'Tarefa agendada',
    instructions: json['instructions'] as String? ?? '',
    nextRun:
        DateTime.tryParse(json['nextRun'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    repeat: TaskRepeat.values.firstWhere(
      (value) => value.name == json['repeat'],
      orElse: () => TaskRepeat.once,
    ),
    enabled: json['enabled'] as bool? ?? true,
    state: TaskState.values.firstWhere(
      (value) => value.name == json['state'],
      orElse: () => TaskState.scheduled,
    ),
    attempts: json['attempts'] as int? ?? 0,
    retryAt: DateTime.tryParse(json['retryAt'] as String? ?? '')?.toLocal(),
    lastRunAt: DateTime.tryParse(json['lastRunAt'] as String? ?? '')?.toLocal(),
    lastResult: json['lastResult'] as String?,
    lastError: json['lastError'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'agentId': agentId,
    'title': title,
    'instructions': instructions,
    'nextRun': nextRun.toIso8601String(),
    'repeat': repeat.name,
    'enabled': enabled,
    'state': state.name,
    'attempts': attempts,
    'retryAt': retryAt?.toIso8601String(),
    'lastRunAt': lastRunAt?.toIso8601String(),
    'lastResult': lastResult,
    'lastError': lastError,
  };
}
