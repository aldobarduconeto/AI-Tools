import 'dart:async';

import 'package:flutter/foundation.dart';

import 'agent_models.dart';
import 'agent_repository.dart';

typedef AgentTaskRunner = Future<String> Function(
  AgentProfile agent,
  AgentTask task,
);

class AgentScheduler extends ChangeNotifier {
  AgentScheduler({
    required this.repository,
    required this.runTask,
    required this.canRun,
  });

  static const retryLimit = 3;
  final AgentRepository repository;
  final AgentTaskRunner runTask;
  final bool Function() canRun;
  final List<AgentProfile> _agents = [];
  final List<AgentTask> _tasks = [];
  Timer? _timer;
  bool initialized = false;
  bool isBusy = false;

  List<AgentProfile> get agents => List.unmodifiable(_agents);
  List<AgentTask> get tasks => List.unmodifiable(_tasks);
  bool get isAvailable => !isBusy && canRun();
  List<AgentTask> get executions => List.unmodifiable(
    _tasks.where((task) => task.lastRunAt != null).toList()
      ..sort((a, b) => b.lastRunAt!.compareTo(a.lastRunAt!)),
  );

  Future<void> initialize() async {
    if (initialized) return;
    final snapshot = await repository.load();
    _agents
      ..clear()
      ..addAll(snapshot.agents);
    _tasks
      ..clear()
      ..addAll(snapshot.tasks);

    var recovered = false;
    for (var i = 0; i < _tasks.length; i++) {
      final task = _tasks[i];
      if (task.state == TaskState.running) {
        _tasks[i] = task.copyWith(
          state: TaskState.failed,
          retryAt: DateTime.now(),
          lastError: 'O app foi fechado durante esta execução. A tarefa será retomada.',
          attempts: task.attempts.clamp(0, retryLimit - 1).toInt(),
        );
        recovered = true;
      }
    }
    initialized = true;
    if (recovered) await _save();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
    notifyListeners();
    unawaited(_tick());
  }

  Future<void> addAgent(AgentProfile agent) async {
    _agents.add(agent);
    await _save();
    notifyListeners();
  }

  Future<void> updateAgent(AgentProfile agent) async {
    final index = _agents.indexWhere((item) => item.id == agent.id);
    if (index < 0) return;
    _agents[index] = agent;
    await _save();
    notifyListeners();
  }

  Future<void> removeAgent(String agentId) async {
    _agents.removeWhere((agent) => agent.id == agentId);
    _tasks.removeWhere((task) => task.agentId == agentId);
    await _save();
    notifyListeners();
  }

  Future<void> addTask(AgentTask task) async {
    _tasks.add(task);
    await _save();
    notifyListeners();
    unawaited(_tick());
  }

  Future<void> updateTask(AgentTask task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    _tasks[index] = task;
    await _save();
    notifyListeners();
    unawaited(_tick());
  }

  Future<void> setTaskEnabled(String taskId, bool enabled) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index < 0) return;
    final task = _tasks[index];
    _tasks[index] = task.copyWith(
      enabled: enabled,
      state: enabled ? TaskState.scheduled : task.state,
      attempts: enabled ? 0 : task.attempts,
      clearRetryAt: enabled,
      clearLastError: enabled,
    );
    await _save();
    notifyListeners();
    unawaited(_tick());
  }

  Future<void> removeTask(String taskId) async {
    _tasks.removeWhere((task) => task.id == taskId);
    await _save();
    notifyListeners();
  }

  Future<void> runNow(String taskId) => _execute(taskId, scheduled: false);

  Future<void> _tick() async {
    if (!initialized || isBusy || !canRun()) return;
    final now = DateTime.now();
    final due =
        _tasks
            .where(
              (task) =>
                  task.enabled &&
                  task.state != TaskState.running &&
                  task.attempts < retryLimit &&
                  !task.dueAt.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    if (due.isNotEmpty) await _execute(due.first.id, scheduled: true);
  }

  Future<void> _execute(String taskId, {required bool scheduled}) async {
    if (isBusy || !canRun()) return;
    final taskIndex = _tasks.indexWhere((task) => task.id == taskId);
    if (taskIndex < 0) return;
    final task = _tasks[taskIndex];
    if (scheduled && !task.enabled) return;
    final agentIndex = _agents.indexWhere((agent) => agent.id == task.agentId);
    if (agentIndex < 0) return;

    isBusy = true;
    final agent = _agents[agentIndex];
    _tasks[taskIndex] = task.copyWith(
      state: TaskState.running,
      lastRunAt: DateTime.now(),
      clearRetryAt: true,
      clearLastError: true,
    );
    try {
      await _save();
      notifyListeners();
      final result = await runTask(agent, task);
      final now = DateTime.now();
      var nextRun = task.nextRun;
      var enabled = task.enabled;
      if (task.repeat == TaskRepeat.once) {
        enabled = false;
      } else if (!task.nextRun.isAfter(now)) {
        do {
          nextRun = task.repeat.nextAfter(nextRun);
        } while (!nextRun.isAfter(now));
      }
      _tasks[taskIndex] = task.copyWith(
        nextRun: nextRun,
        enabled: enabled,
        state: TaskState.succeeded,
        attempts: 0,
        lastRunAt: now,
        lastResult: result,
        clearRetryAt: true,
        clearLastError: true,
      );
    } catch (error) {
      final attempts = task.attempts + 1;
      final retryDelay = attempts == 1
          ? const Duration(minutes: 1)
          : const Duration(minutes: 5);
      _tasks[taskIndex] = task.copyWith(
        state: TaskState.failed,
        enabled: attempts < retryLimit && task.enabled,
        attempts: attempts,
        retryAt: attempts < retryLimit ? DateTime.now().add(retryDelay) : null,
        clearRetryAt: attempts >= retryLimit,
        lastError: error.toString(),
      );
    } finally {
      isBusy = false;
      await _save();
      notifyListeners();
      unawaited(_tick());
    }
  }

  Future<void> _save() =>
      repository.save(AgentStoreSnapshot(agents: _agents, tasks: _tasks));

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
