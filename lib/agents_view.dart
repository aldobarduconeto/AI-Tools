import 'package:material_ui/material_ui.dart';

import 'agents/agent_models.dart';
import 'agents/agent_scheduler.dart';
import 'agents/desktop_startup.dart';
import 'agents/mcp_client.dart';

class AgentsView extends StatefulWidget {
  const AgentsView({
    super.key,
    required this.scheduler,
    required this.busy,
    required this.mcpClient,
    required this.desktopLayout,
  });

  final AgentScheduler scheduler;
  final bool busy;
  final McpClient mcpClient;
  final bool desktopLayout;

  @override
  State<AgentsView> createState() => _AgentsViewState();
}

class _AgentsViewState extends State<AgentsView> {
  int section = 0;
  final Set<String> _testingMcpIds = {};
  bool _scanningMcp = false;

  @override
  Widget build(BuildContext context) {
    final visibleSection = section;
    return AnimatedBuilder(
      animation: widget.scheduler,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (MediaQuery.sizeOf(context).width < 560) ...[
            Text(
              'Agentes e tarefas',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => _agentDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Criar agente'),
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Agentes e tarefas',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _agentDialog(),
                  icon: const Icon(Icons.add),
                  label: const Text('Criar agente'),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'Monte agentes reutilizáveis e associe tarefas que rodam no horário escolhido.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 18),
          if (widget.desktopLayout) _startupCard(),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text('Agentes'),
                  icon: Icon(Icons.smart_toy_outlined),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Tarefas'),
                  icon: Icon(Icons.schedule_rounded),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text('Execuções'),
                  icon: Icon(Icons.history_rounded),
                ),
                const ButtonSegment(
                  value: 3,
                  label: Text('MCP'),
                  icon: Icon(Icons.extension_outlined),
                ),
              ],
              selected: {visibleSection},
              onSelectionChanged: (value) =>
                  setState(() => section = value.first),
            ),
          ),
          const SizedBox(height: 12),
          if (!widget.scheduler.initialized)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              ),
            )
          else if (visibleSection == 0)
            _agents()
          else if (visibleSection == 1)
            _tasks()
          else if (visibleSection == 2)
            _executions()
          else if (visibleSection == 3)
            _mcpServers(),
        ],
      ),
    );
  }

  Widget _startupCard() => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.desktop_windows_outlined),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Retomar com o computador'),
                Text('O app inicia minimizado para continuar os agendamentos.'),
              ],
            ),
          ),
          if (!const DesktopStartup().supported)
            const Text('Indisponível')
          else
            FutureBuilder<bool>(
              future: const DesktopStartup().isEnabled,
              builder: (context, snapshot) => Switch(
                value: snapshot.data ?? false,
                onChanged: snapshot.connectionState == ConnectionState.waiting
                    ? null
                    : (value) async {
                        try {
                          await const DesktopStartup().setEnabled(value);
                          if (mounted) setState(() {});
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Não foi possível alterar a inicialização automática.',
                                ),
                              ),
                            );
                          }
                        }
                      },
              ),
            ),
        ],
      ),
    ),
  );

  Widget _agents() {
    final agents = widget.scheduler.agents;
    final compact = MediaQuery.sizeOf(context).width < 560;
    if (agents.isEmpty) {
      return _empty(
        'Crie um agente para definir especialidade e instruções reutilizáveis.',
      );
    }
    return Column(
      children: [
        for (final agent in agents)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Icon(agent.mode.icon)),
              title: Text(agent.name),
              subtitle: Text(
                '${agent.mode.label} · ${agent.mcpServerIds.isEmpty ? 'Sem ferramentas MCP' : '${agent.mcpServerIds.length} servidor(es) MCP'} · ${agent.instructions.isEmpty ? 'Sem instruções adicionais' : agent.instructions}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: compact
                  ? PopupMenuButton<int>(
                      tooltip: 'Ações do agente',
                      onSelected: (action) {
                        switch (action) {
                          case 0:
                            _taskDialog(agentId: agent.id);
                            break;
                          case 1:
                            _agentDialog(agent: agent);
                            break;
                          case 2:
                            _removeAgent(agent);
                            break;
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 0, child: Text('Criar tarefa')),
                        PopupMenuItem(value: 1, child: Text('Editar')),
                        PopupMenuItem(value: 2, child: Text('Excluir')),
                      ],
                    )
                  : Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Criar tarefa para ${agent.name}',
                          onPressed: () => _taskDialog(agentId: agent.id),
                          icon: const Icon(Icons.schedule_send_rounded),
                        ),
                        IconButton(
                          tooltip: 'Editar agente',
                          onPressed: () => _agentDialog(agent: agent),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Excluir agente',
                          onPressed: () => _removeAgent(agent),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
            ),
          ),
      ],
    );
  }

  Widget _tasks() {
    final tasks = widget.scheduler.tasks;
    final compact = MediaQuery.sizeOf(context).width < 560;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonalIcon(
            onPressed: widget.scheduler.agents.isEmpty
                ? null
                : () => _taskDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Nova tarefa'),
          ),
        ),
        if (tasks.isEmpty)
          _empty('Agende uma instrução para um agente executar no PC.')
        else
          ...tasks.map((task) {
            final matchingAgents = widget.scheduler.agents.where(
              (item) => item.id == task.agentId,
            );
            final agent = matchingAgents.isEmpty ? null : matchingAgents.first;
            return Card(
              child: ListTile(
                leading: Icon(Icons.circle, color: task.state.color, size: 14),
                title: Text(task.title),
                subtitle: Text(
                  '${agent?.name ?? 'Agente removido'} · ${task.repeat.label} · ${_date(task.nextRun)}${task.lastError == null ? '' : '\n${task.lastError}'}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: task.lastError != null,
                trailing: compact
                    ? PopupMenuButton<int>(
                        tooltip: 'Ações da tarefa',
                        onSelected: (action) {
                          switch (action) {
                            case 0:
                              if (widget.scheduler.isAvailable) {
                                widget.scheduler.runNow(task.id);
                              }
                              break;
                            case 1:
                              widget.scheduler.setTaskEnabled(
                                task.id,
                                !task.enabled,
                              );
                              break;
                            case 2:
                              _taskDialog(task: task);
                              break;
                            case 3:
                              widget.scheduler.removeTask(task.id);
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 0,
                            child: Text('Executar agora'),
                          ),
                          PopupMenuItem(
                            value: 1,
                            child: Text(task.enabled ? 'Pausar' : 'Ativar'),
                          ),
                          const PopupMenuItem(value: 2, child: Text('Editar')),
                          const PopupMenuItem(value: 3, child: Text('Excluir')),
                        ],
                      )
                    : Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: 'Executar agora',
                            onPressed: widget.scheduler.isAvailable
                                ? () => widget.scheduler.runNow(task.id)
                                : null,
                            icon: const Icon(Icons.play_arrow_rounded),
                          ),
                          IconButton(
                            tooltip: task.enabled
                                ? 'Pausar tarefa'
                                : 'Ativar tarefa',
                            onPressed: () => widget.scheduler.setTaskEnabled(
                              task.id,
                              !task.enabled,
                            ),
                            icon: Icon(
                              task.enabled
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Editar tarefa',
                            onPressed: () => _taskDialog(task: task),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Excluir tarefa',
                            onPressed: () =>
                                widget.scheduler.removeTask(task.id),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
              ),
            );
          }),
        if (widget.busy || widget.scheduler.isBusy)
          const LinearProgressIndicator(),
      ],
    );
  }

  Widget _executions() {
    final runs = widget.scheduler.executions;
    if (runs.isEmpty) {
      return _empty(
        'A última execução de cada tarefa aparecerá aqui com resultado ou erro.',
      );
    }
    return Column(
      children: [
        for (final task in runs.take(30))
          Card(
            child: ListTile(
              leading: Icon(
                task.state == TaskState.succeeded
                    ? Icons.check_circle_outline
                    : task.state == TaskState.running
                    ? Icons.autorenew
                    : Icons.error_outline,
                color: task.state.color,
              ),
              title: Text(task.title),
              subtitle: Text(
                '${_date(task.lastRunAt!)} · ${task.lastError ?? task.lastResult ?? task.state.label}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }

  Widget _mcpServers() => AnimatedBuilder(
    animation: widget.mcpClient,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Conecte servidores MCP locais por stdio no desktop ou servidores remotos por Streamable HTTP. A varredura importa configurações conhecidas; servidores só são iniciados quando você testa a conexão ou executa um agente que os utiliza.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (!widget.desktopLayout)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Nesta plataforma, cadastre servidores remotos. A varredura de configurações locais está disponível no desktop.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            if (widget.desktopLayout)
              FilledButton.tonalIcon(
                onPressed: _scanningMcp ? null : _scanMcp,
                icon: _scanningMcp
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search),
                label: Text(
                  _scanningMcp ? 'Escaneando…' : 'Escanear instalados',
                ),
              ),
            FilledButton.icon(
              onPressed: _mcpDialog,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar servidor'),
            ),
          ],
        ),
        if (widget.mcpClient.servers.isEmpty)
          _empty(
            'Nenhum servidor MCP cadastrado. Escaneie configurações conhecidas ou adicione um manualmente.',
          ),
        for (final server in widget.mcpClient.servers)
          Card(
            child: Row(
              children: [
                Expanded(
                  child: SwitchListTile(
                    value: server.enabled,
                    onChanged: (value) =>
                        widget.mcpClient.setEnabled(server, value),
                    title: Text(server.name),
                    subtitle: Text(
                      '${server.isRemote ? server.url : '${server.command} ${server.arguments.join(' ')}'}'
                      '${server.isRemote ? '\nStreamable HTTP' : ''}'
                      '${server.headers.isEmpty ? '' : '\n${server.headers.length} cabeçalho(s) HTTP'}'
                      '${server.environment.isEmpty ? '' : '\n${server.environment.length} variável(is) de ambiente'}'
                      '${server.workingDirectory == null ? '' : '\n${server.workingDirectory}'}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    secondary: IconButton(
                      tooltip: 'Remover servidor',
                      onPressed: () => widget.mcpClient.remove(server.id),
                      icon: const Icon(Icons.delete_outline),
                    ),
                    isThreeLine:
                        server.environment.isNotEmpty ||
                        server.workingDirectory != null,
                    dense: true,
                  ),
                ),
                // This action discovers available tools and catches launch,
                // environment, and protocol errors before agent runs.
                IconButton(
                  tooltip: 'Testar conexão e listar ferramentas',
                  onPressed:
                      !server.enabled || _testingMcpIds.contains(server.id)
                      ? null
                      : () => _testMcpServer(server),
                  icon: _testingMcpIds.contains(server.id)
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cable_rounded),
                ),
                IconButton(
                  tooltip: 'Editar servidor',
                  onPressed: () => _mcpDialog(server: server),
                  icon: const Icon(Icons.edit_outlined),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
      ],
    ),
  );

  Future<void> _scanMcp() async {
    setState(() => _scanningMcp = true);
    try {
      final found = await widget.mcpClient.scanInstalled();
      await widget.mcpClient.importServers(found);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              found.isEmpty
                  ? 'Nenhuma configuração MCP conhecida foi encontrada.'
                  : '${found.length} servidor(es) importado(s) ou atualizado(s).',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Falha ao escanear: $error')));
      }
    } finally {
      if (mounted) setState(() => _scanningMcp = false);
    }
  }

  Future<void> _testMcpServer(McpServer server) async {
    setState(() => _testingMcpIds.add(server.id));
    try {
      final tools = await widget.mcpClient.listTools(server);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${server.name}: ${tools.length} ferramenta(s)'),
          content: SizedBox(
            width: 480,
            child: tools.isEmpty
                ? const Text(
                    'Conexão concluída; o servidor não anunciou ferramentas.',
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final tool in tools)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.build_outlined),
                            title: Text(
                              tool['name']?.toString() ?? 'Ferramenta',
                            ),
                            subtitle: Text(
                              tool['description']?.toString() ?? '',
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao conectar com ${server.name}: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _testingMcpIds.remove(server.id));
    }
  }

  Future<void> _mcpDialog({McpServer? server}) async {
    final name = TextEditingController(text: server?.name ?? '');
    final command = TextEditingController(text: server?.command ?? '');
    final args = TextEditingController(
      text: server?.arguments.join('\n') ?? '',
    );
    final env = TextEditingController(
      text:
          server?.environment.entries
              .map((entry) => '${entry.key}=${entry.value}')
              .join('\n') ??
          '',
    );
    final cwd = TextEditingController(text: server?.workingDirectory ?? '');
    final url = TextEditingController(text: server?.url ?? '');
    final headers = TextEditingController(
      text:
          server?.headers.entries
              .map((entry) => '${entry.key}=${entry.value}')
              .join('\n') ??
          '',
    );
    var transport = server?.isRemote == true ? 'http' : 'stdio';
    final result =
        await showDialog<
          ({
            String name,
            String transport,
            String command,
            String args,
            String env,
            String cwd,
            String url,
            String headers,
          })
        >(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
              title: Text(
                server == null
                    ? 'Adicionar servidor MCP'
                    : 'Editar servidor MCP',
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: name,
                        decoration: const InputDecoration(labelText: 'Nome'),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: transport,
                        decoration: const InputDecoration(
                          labelText: 'Transporte',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'stdio',
                            child: Text('Local (stdio)'),
                          ),
                          DropdownMenuItem(
                            value: 'http',
                            child: Text('Remoto (Streamable HTTP)'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) refresh(() => transport = value);
                        },
                      ),
                      if (transport == 'http') ...[
                        TextField(
                          controller: url,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'URL do servidor (https://...)',
                          ),
                        ),
                        TextField(
                          controller: headers,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText:
                                'Cabeçalhos HTTP (NOME=valor, um por linha)',
                          ),
                        ),
                      ] else ...[
                        TextField(
                          controller: command,
                          decoration: const InputDecoration(
                            labelText: 'Comando (ex.: npx)',
                          ),
                        ),
                        TextField(
                          controller: args,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Argumentos (um por linha)',
                          ),
                        ),
                        TextField(
                          controller: env,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Variáveis de ambiente (NOME=valor, uma por linha)',
                          ),
                        ),
                        TextField(
                          controller: cwd,
                          decoration: const InputDecoration(
                            labelText: 'Pasta de trabalho (opcional)',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    final commandIsValid = transport == 'http'
                        ? url.text.trim().isNotEmpty
                        : command.text.trim().isNotEmpty;
                    if (name.text.trim().isEmpty || !commandIsValid) return;
                    final values = transport == 'http'
                        ? headers.text
                        : env.text;
                    final lines = values
                        .split('\n')
                        .map((line) => line.trim())
                        .where((line) => line.isNotEmpty)
                        .toList();
                    if (lines.any(
                      (line) => !line.contains('=') || line.startsWith('='),
                    )) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            transport == 'http'
                                ? 'Use o formato NOME=valor nos cabeçalhos.'
                                : 'Use o formato NOME=valor nas variáveis.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(context, (
                      name: name.text.trim(),
                      transport: transport,
                      command: command.text.trim(),
                      args: args.text,
                      env: env.text,
                      cwd: cwd.text.trim(),
                      url: url.text.trim(),
                      headers: headers.text,
                    ));
                  },
                  child: Text(server == null ? 'Adicionar' : 'Salvar'),
                ),
              ],
            ),
          ),
        );
    if (result != null) {
      final environment = <String, String>{};
      for (final line in result.env.split('\n')) {
        final separator = line.indexOf('=');
        if (separator > 0) {
          environment[line.substring(0, separator).trim()] = line
              .substring(separator + 1)
              .trim();
        }
      }
      final requestHeaders = <String, String>{};
      for (final line in result.headers.split('\n')) {
        final separator = line.indexOf('=');
        if (separator > 0) {
          requestHeaders[line.substring(0, separator).trim()] = line
              .substring(separator + 1)
              .trim();
        }
      }
      await widget.mcpClient.add(
        McpServer(
          id: server?.id ?? 'mcp_${DateTime.now().microsecondsSinceEpoch}',
          name: result.name,
          command: result.command,
          arguments: result.args
              .split('\n')
              .map((line) => line.trim())
              .where((line) => line.isNotEmpty)
              .toList(),
          environment: environment,
          workingDirectory: result.cwd.isEmpty || result.transport == 'http'
              ? null
              : result.cwd,
          url: result.transport == 'http' ? result.url : null,
          headers: requestHeaders,
        ),
      );
    }
    name.dispose();
    command.dispose();
    args.dispose();
    env.dispose();
    cwd.dispose();
    url.dispose();
    headers.dispose();
  }

  Widget _empty(String message) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: Text(message, textAlign: TextAlign.center)),
    ),
  );
  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  Future<void> _agentDialog({AgentProfile? agent}) async {
    final name = TextEditingController(text: agent?.name ?? '');
    final instructions = TextEditingController(text: agent?.instructions ?? '');
    var mode = agent?.mode ?? AgentMode.text;
    final selectedMcp = <String>{...?agent?.mcpServerIds};
    final result =
        await showDialog<
          ({
            String name,
            String instructions,
            AgentMode mode,
            List<String> mcpServerIds,
          })
        >(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
              title: Text(agent == null ? 'Criar agente' : 'Editar agente'),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: name,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nome do agente',
                        ),
                      ),
                      if (widget.mcpClient.servers.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Ferramentas MCP'),
                        ),
                        for (final server in widget.mcpClient.servers)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: selectedMcp.contains(server.id),
                            title: Text(server.name),
                            subtitle: Text(
                              server.enabled
                                  ? 'Disponível para este agente'
                                  : 'Servidor desativado',
                            ),
                            onChanged: server.enabled
                                ? (checked) => refresh(() {
                                    if (checked == true) {
                                      selectedMcp.add(server.id);
                                    } else {
                                      selectedMcp.remove(server.id);
                                    }
                                  })
                                : null,
                          ),
                      ],
                      const SizedBox(height: 12),
                      DropdownButtonFormField<AgentMode>(
                        initialValue: mode,
                        decoration: const InputDecoration(
                          labelText: 'Especialidade',
                        ),
                        items: [
                          for (final item in AgentMode.values)
                            DropdownMenuItem(
                              value: item,
                              child: Text(item.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) refresh(() => mode = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      if (agentPresets[mode]!.isNotEmpty)
                        DropdownButtonFormField<AgentPreset>(
                          decoration: const InputDecoration(
                            labelText: 'Começar de um modelo',
                          ),
                          items: [
                            for (final preset in agentPresets[mode]!)
                              DropdownMenuItem(
                                value: preset,
                                child: Text(preset.title),
                              ),
                          ],
                          onChanged: (preset) {
                            if (preset != null) {
                              refresh(() {
                                name.text = preset.name;
                                instructions.text = preset.instructions;
                              });
                            }
                          },
                        ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: instructions,
                        minLines: 4,
                        maxLines: 7,
                        decoration: const InputDecoration(
                          labelText: 'Instruções permanentes',
                          hintText: 'Como este agente deve trabalhar?',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    if (name.text.trim().isNotEmpty) {
                      Navigator.pop(context, (
                        name: name.text.trim(),
                        instructions: instructions.text.trim(),
                        mode: mode,
                        mcpServerIds: selectedMcp.toList(),
                      ));
                    }
                  },
                  child: const Text('Salvar'),
                ),
              ],
            ),
          ),
        );
    name.dispose();
    instructions.dispose();
    if (result == null) return;
    final profile = AgentProfile(
      id: agent?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: result.name,
      mode: result.mode,
      instructions: result.instructions,
      mcpServerIds: result.mcpServerIds,
    );
    if (agent == null) {
      await widget.scheduler.addAgent(profile);
    } else {
      await widget.scheduler.updateAgent(profile);
    }
  }

  Future<void> _removeAgent(AgentProfile agent) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir ${agent.name}?'),
        content: const Text(
          'As tarefas ligadas a este agente também serão excluídas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.scheduler.removeAgent(agent.id);
  }

  Future<void> _taskDialog({AgentTask? task, String? agentId}) async {
    if (widget.scheduler.agents.isEmpty) return;
    final title = TextEditingController(text: task?.title ?? '');
    final instructions = TextEditingController(text: task?.instructions ?? '');
    var chosenAgent =
        task?.agentId ?? agentId ?? widget.scheduler.agents.first.id;
    var repeat = task?.repeat ?? TaskRepeat.once;
    var when = task?.nextRun ?? DateTime.now().add(const Duration(minutes: 5));
    final result =
        await showDialog<
          ({
            String title,
            String instructions,
            String agentId,
            TaskRepeat repeat,
            DateTime when,
          })
        >(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
              title: Text(task == null ? 'Agendar tarefa' : 'Editar tarefa'),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: title,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nome da tarefa',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: chosenAgent,
                        decoration: const InputDecoration(labelText: 'Agente'),
                        items: [
                          for (final agent in widget.scheduler.agents)
                            DropdownMenuItem(
                              value: agent.id,
                              child: Text(agent.name),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) refresh(() => chosenAgent = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: instructions,
                        minLines: 3,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'O que o agente deve fazer?',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<TaskRepeat>(
                        initialValue: repeat,
                        decoration: const InputDecoration(labelText: 'Repetir'),
                        items: [
                          for (final value in TaskRepeat.values)
                            DropdownMenuItem(
                              value: value,
                              child: Text(value.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) refresh(() => repeat = value);
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_outlined),
                        title: const Text('Data e horário'),
                        subtitle: Text(_date(when)),
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: when,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now().add(
                              const Duration(days: 3650),
                            ),
                          );
                          if (date == null || !context.mounted) return;
                          final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(when),
                          );
                          if (time != null) {
                            refresh(
                              () => when = DateTime(
                                date.year,
                                date.month,
                                date.day,
                                time.hour,
                                time.minute,
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    if (title.text.trim().isNotEmpty &&
                        instructions.text.trim().isNotEmpty) {
                      Navigator.pop(context, (
                        title: title.text.trim(),
                        instructions: instructions.text.trim(),
                        agentId: chosenAgent,
                        repeat: repeat,
                        when: when,
                      ));
                    }
                  },
                  child: const Text('Salvar tarefa'),
                ),
              ],
            ),
          ),
        );
    title.dispose();
    instructions.dispose();
    if (result == null) return;
    final updated = AgentTask(
      id: task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      agentId: result.agentId,
      title: result.title,
      instructions: result.instructions,
      nextRun: result.when,
      repeat: result.repeat,
      enabled: task?.enabled ?? true,
    );
    if (task == null) {
      await widget.scheduler.addTask(updated);
    } else {
      await widget.scheduler.updateTask(updated);
    }
  }
}
