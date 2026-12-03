import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'agent_models.dart';

class AgentStoreSnapshot {
  const AgentStoreSnapshot({required this.agents, required this.tasks});
  final List<AgentProfile> agents;
  final List<AgentTask> tasks;
}

class AgentRepository {
  static const _storeKey = 'ai_tools_agent_store_v2';
  static const _legacyKey = 'ai_tools_agents_v1';
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<AgentStoreSnapshot> load() async {
    final stored = await _preferences.getString(_storeKey);
    if (stored != null) {
      try {
        final json = jsonDecode(stored) as Map<String, dynamic>;
        return AgentStoreSnapshot(
          agents: (json['agents'] as List<dynamic>? ?? const [])
              .map(
                (item) => AgentProfile.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
          tasks: (json['tasks'] as List<dynamic>? ?? const [])
              .map((item) => AgentTask.fromJson(item as Map<String, dynamic>))
              .toList(),
        );
      } catch (_) {
        // Try migrating the previous flat agent/task format below.
      }
    }

    final legacy = await _preferences.getStringList(_legacyKey) ?? const [];
    final agents = <AgentProfile>[];
    final tasks = <AgentTask>[];
    for (final value in legacy) {
      try {
        final old = jsonDecode(value) as Map<String, dynamic>;
        final oldId = old['id'] as String;
        final profileId = 'profile_$oldId';
        final mode = agentModeFromName(old['mode'] as String?);
        final name = old['name'] as String? ?? 'Agente';
        final lastResult = old['lastResult'] as String?;
        agents.add(
          AgentProfile(
            id: profileId,
            name: name,
            mode: mode,
            instructions: old['instructions'] as String? ?? '',
          ),
        );
        tasks.add(
          AgentTask(
            id: oldId,
            agentId: profileId,
            title: name,
            instructions: old['task'] as String? ?? '',
            nextRun:
                DateTime.tryParse(old['nextRun'] as String? ?? '')?.toLocal() ??
                DateTime.now(),
            repeat: TaskRepeat.values.firstWhere(
              (repeat) => repeat.label == old['repeat'],
              orElse: () => TaskRepeat.once,
            ),
            enabled: old['enabled'] as bool? ?? true,
            state: lastResult == null
                ? TaskState.scheduled
                : TaskState.succeeded,
            lastResult: lastResult,
          ),
        );
      } catch (_) {
        // Ignore only the malformed legacy item; keep valid saved work.
      }
    }

    final snapshot = AgentStoreSnapshot(agents: agents, tasks: tasks);
    if (legacy.isNotEmpty) {
      await save(snapshot);
      await _preferences.remove(_legacyKey);
    }
    return snapshot;
  }

  Future<void> save(AgentStoreSnapshot snapshot) async {
    await _preferences.setString(
      _storeKey,
      jsonEncode({
        'version': 2,
        'agents': snapshot.agents.map((agent) => agent.toJson()).toList(),
        'tasks': snapshot.tasks.map((task) => task.toJson()).toList(),
      }),
    );
  }
}
