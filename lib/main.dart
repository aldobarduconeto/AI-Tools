import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'attachment.dart';
import 'local_ai.dart';
import 'media_export.dart';
import 'models/tool_definitions.dart';
import 'studio_hero.dart';
import 'theme/app_theme.dart';
import 'widgets/attachment_preview.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/custom_app_configurator.dart';
import 'widgets/mac_title_bar.dart';
import 'widgets/tool_card.dart';

void main() => runApp(const AiTools());

class AiTools extends StatelessWidget {
  const AiTools({super.key, this.localAi});

  final LocalAi? localAi;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
    valueListenable: AppTheme.accentNotifier,
    builder: (context, accent, _) => MaterialApp(
      title: 'AI Tools',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.getDarkTheme(accent),
      home: Workspace(localAi: localAi ?? LocalAi()),
    ),
  );
}

class Workspace extends StatefulWidget {
  const Workspace({super.key, required this.localAi});

  final LocalAi localAi;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  LocalAi get ai => widget.localAi;
  final prefs = SharedPreferencesAsync();

  // Preferências
  int mp3Bitrate = 128;
  int chatContext = 3;
  bool saveHistory = true;
  bool studioMode = false;
  bool welcomeSeen = false;
  bool savingSettings = false;
  int settingsTab = 0; // 0: Geral, 1: Aparência, 2: Modelos
  Color accentColor = AppTheme.defaultPrimary;

  static const welcomeKey = 'ai_tools_welcome_seen';
  static const settingsKey = 'ai_tools_settings';
  static const favoritesKey = 'ai_tools_favorites';
  static const historyKey = 'ai_tools_history';
  static const bitrates = [64, 96, 128, 160];

  // Estado das Ferramentas & Catálogo
  final input = TextEditingController();
  final search = TextEditingController();
  final history = <Entry>[];
  final favorites = <Tool>{};
  bool onlyFavorites = false;
  bool updatingFavorites = false;
  Tool tool = Tool.chat;
  int page = 0; // 0: Texto, 1: Mídia, 2: Áudio, 3: Código, 4: Chat, 5: Histórico, 6: Configurações
  bool editor = false;
  Attachment? attachment;
  bool picking = false;
  bool exporting = false;
  bool generating = false;
  bool changingModel = false;
  bool loading = true;
  double progress = 0;
  String output = '';
  String failure = '';
  String? modelFailure;

  // Estado do Chat
  final chatInput = TextEditingController();
  final turns = <({String question, String answer})>[];
  Attachment? chatAttachment;
  String pendingQuestion = '';
  String chatAnswer = '';
  String chatError = '';

  // Escaneamento de modelos no disco
  List<String> detectedModels = [];
  bool scanningModels = false;

  bool get busy =>
      generating || changingModel || picking || exporting || savingSettings;

  String get exportText {
    final response = output.trim();
    return response.isEmpty ? input.text.trim() : response;
  }

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      welcomeSeen = await prefs.getBool(welcomeKey) ?? false;
    } catch (_) {
      notice('Não foi possível carregar o estado das boas-vindas.');
    }
    try {
      final names = await prefs.getStringList(favoritesKey) ?? [];
      favorites.addAll(Tool.values.where((item) => names.contains(item.name)));
    } catch (_) {
      notice('Não foi possível carregar os favoritos.');
    }
    try {
      final stored = await prefs.getString(settingsKey);
      if (stored != null) {
        final settings = jsonDecode(stored) as Map<String, dynamic>;
        final bitrate = settings['mp3Bitrate'];
        final context = settings['chatContext'];
        final historyEnabled = settings['saveHistory'];
        if (bitrate is int && bitrates.contains(bitrate)) mp3Bitrate = bitrate;
        if (context is int && context >= 0 && context <= 5) {
          chatContext = context;
        }
        if (historyEnabled is bool) saveHistory = historyEnabled;
        studioMode = settings['studioMode'] == true;
        final savedAccent = settings['accentColor'];
        if (savedAccent is int) {
          final color = Color(savedAccent);
          accentColor = color;
          AppTheme.setAccentColor(color);
        }
      }
    } catch (_) {
      notice('Não foi possível carregar as preferências.');
    }
    try {
      final stored = await prefs.getStringList(historyKey) ?? [];
      for (final item in stored) {
        final data = jsonDecode(item) as Map<String, dynamic>;
        history.add((
          tool: Tool.values.byName(data['tool'] as String),
          input: data['input'] as String,
          output: data['output'] as String,
        ));
      }
    } catch (_) {
      notice('Não foi possível ler o histórico.');
    }
    try {
      await ai.initialize();
      if (!ai.installed) {
        scanForModels(silent: true);
      }
    } catch (_) {
      modelFailure =
          'Não foi possível iniciar o motor local. Verifique a instalação do Gemma.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> finishWelcome() async {
    setState(() => welcomeSeen = true);
    try {
      await prefs.setBool(welcomeKey, true);
    } catch (_) {
      notice('Não foi possível salvar as boas-vindas.');
    }
  }

  String qualityInstruction(String instruction) => studioMode
      ? '$instruction\n\nModo Estúdio: produza uma resposta mais cuidadosa '
            'e precisa. Confira detalhes, trate ambiguidades e revise o '
            'resultado antes de responder. Adapte o nível de detalhe à tarefa.'
      : instruction;

  Future<void> persist() async {
    try {
      await prefs.setStringList(
        historyKey,
        history
            .map(
              (entry) => jsonEncode({
                'tool': entry.tool.name,
                'input': entry.input,
                'output': entry.output,
              }),
            )
            .toList(),
      );
    } catch (_) {
      notice('Não foi possível gravar o histórico no dispositivo.');
    }
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void openTool(Tool selected, [Entry? entry]) {
    setState(() {
      tool = selected;
      input.text = entry?.input ?? '';
      output = entry?.output ?? '';
      failure = '';
      page = selected.category;
      attachment = null;
      editor = true;
    });
  }

  Future<void> generate() async {
    final file = attachment;
    final text = input.text.trim();
    final request = text.isEmpty && file != null
        ? 'Analise o arquivo anexado conforme a tarefa.'
        : text;
    if (tool.attachmentKind != null && file == null) return;
    if (request.isEmpty || generating || changingModel || !ai.installed) return;
    if (file?.audioFitsModel == false) {
      setState(
        () => failure =
            'Para análise pelo Gemma, use áudio de até 30 segundos. '
            'A exportação para MP3 aceita o áudio inteiro.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      generating = true;
      output = '';
      failure = '';
    });
    try {
      await ai.ensureModelForCategory(tool.category);
      await for (final chunk in ai.generate(
        qualityInstruction(tool.instruction),
        file?.withDocument(request) ?? request,
        images: file?.images ?? const [],
        audio: file?.audio,
      )) {
        if (!mounted) break;
        setState(() => output += chunk);
      }
      if (!mounted) return;
      if (output.trim().isEmpty) {
        setState(() => failure = 'O modelo retornou uma resposta vazia.');
      } else if (saveHistory) {
        history.insert(0, (tool: tool, input: request, output: output));
        if (history.length > 50) history.removeLast();
        await persist();
      }
    } catch (error) {
      if (mounted) setState(() => failure = 'Falha na geração local:\n$error');
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  Future<void> scanForModels({bool silent = false}) async {
    if (scanningModels) return;
    setState(() => scanningModels = true);
    try {
      final found = await ai.scanLocalModels();
      if (mounted) {
        setState(() => detectedModels = found);
        if (!silent) {
          if (found.isEmpty) {
            notice('Nenhum modelo encontrado nas pastas comuns (Downloads, Documents, etc.).');
          } else {
            notice('${found.length} modelo(s) localizado(s) no computador.');
          }
        }
      }
    } catch (_) {
      if (!silent && mounted) {
        notice('Falha ao procurar modelos locais.');
      }
    } finally {
      if (mounted) setState(() => scanningModels = false);
    }
  }

  Future<void> linkSpecificModel(String path) async {
    if (busy) return;
    setState(() {
      changingModel = true;
      modelFailure = null;
    });
    try {
      final fileName = path.split(RegExp(r'[/\\]')).last;
      await ai.registerModel(name: fileName, path: path, setAsActive: true);
      notice('Modelo "$fileName" vinculado e cadastrado com sucesso!');
    } catch (e) {
      if (mounted) {
        setState(() => modelFailure = 'Não foi possível vincular o modelo:\n$e');
      }
    } finally {
      if (mounted) setState(() => changingModel = false);
    }
  }

  Future<void> _addNewModelDialog() async {
    final model = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Modelos LiteRT-LM',
          extensions: ['litertlm', 'bin', 'task'],
        ),
        XTypeGroup(
          label: 'Todos os arquivos',
          extensions: ['*'],
        ),
      ],
    );
    if (model == null || !mounted) return;

    final defaultName = model.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    final nameController = TextEditingController(text: defaultName);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastrar novo modelo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Escolha um nome amigável para identificar este modelo no app:',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nome do modelo'),
            ),
            const SizedBox(height: 10),
            Text(
              'Arquivo: ${model.path}',
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cadastrar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final chosenName = nameController.text.trim();
      final finalName = chosenName.isNotEmpty ? chosenName : defaultName;
      setState(() => changingModel = true);
      try {
        await ai.registerModel(name: finalName, path: model.path, setAsActive: true);
        notice('Modelo "$finalName" cadastrado e ativado!');
      } catch (e) {
        notice('Falha ao cadastrar modelo: $e');
      } finally {
        if (mounted) setState(() => changingModel = false);
      }
    }
  }

  Future<void> changeModel(ModelAction action) async {
    if (changingModel || generating) return;
    if (action == ModelAction.remove &&
        !await confirm(
          'Remover o modelo?',
          'Será necessário baixá-lo ou vinculá-lo novamente para gerar respostas locais.',
        )) {
      return;
    }
    if (!mounted || changingModel || generating) return;
    setState(() {
      changingModel = true;
      modelFailure = null;
      progress = 0;
    });
    try {
      switch (action) {
        case ModelAction.remove:
          await ai.remove();
        case ModelAction.link:
          final model = await openFile(
            acceptedTypeGroups: const [
              XTypeGroup(
                label: 'Modelos LiteRT-LM',
                extensions: ['litertlm', 'bin', 'task'],
              ),
              XTypeGroup(
                label: 'Todos os arquivos',
                extensions: ['*'],
              ),
            ],
          );
          if (model == null || !mounted) return;
          await ai.reuse(model.path);
          notice('Modelo vinculado com sucesso: ${model.name}');
        case ModelAction.download:
          await ai.install((value) {
            if (mounted) setState(() => progress = value.clamp(0.0, 1.0));
          });
      }
    } catch (error) {
      if (mounted) {
        setState(() => modelFailure = 'Falha ao gerenciar o modelo:\n$error');
      }
    } finally {
      if (mounted) setState(() => changingModel = false);
    }
  }

  Future<bool> confirm(String title, String details) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(details),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;

  @override
  void dispose() {
    input.dispose();
    search.dispose();
    chatInput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= 900 && window.height >= 440;

    if (!loading && !welcomeSeen) {
      return _buildWelcomeView();
    }

    return PopScope(
      canPop: !editor && page < 5 && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) {
          setState(() {
            if (page >= 5) page = 0;
            editor = false;
          });
        }
      },
      child: Scaffold(
        appBar: MacTitleBar(
          title: editor
              ? tool.title
              : switch (page) {
                  4 => 'Chat com Gemma',
                  5 => 'Histórico',
                  6 => 'Configurações',
                  _ => 'AI Tools',
                },
          showBackButton: editor || page >= 5,
          onBack: busy
              ? null
              : () => setState(() {
                  if (page >= 5) page = 0;
                  editor = false;
                }),
          isGemmaInstalled: ai.installed,
          isCatalog: !editor && page < 4,
          actions: [
            if (studioMode)
              IconButton(
                tooltip: 'Modo Estúdio ativado',
                onPressed: busy || loading ? null : () => navigate(6),
                icon: const Icon(
                  Icons.auto_awesome,
                  color: AppTheme.studioAccent,
                  size: 19,
                ),
              ),
            IconButton(
              tooltip: 'Histórico',
              onPressed: busy || loading ? null : () => navigate(5),
              icon: Icon(
                page == 5 ? Icons.history_rounded : Icons.history_outlined,
                color: page == 5 ? AppTheme.primary : null,
                size: 19,
              ),
            ),
            IconButton(
              tooltip: 'Configurações',
              onPressed: busy || loading ? null : () => navigate(6),
              icon: Icon(
                page == 6 ? Icons.settings_rounded : Icons.settings_outlined,
                color: page == 6 ? AppTheme.primary : null,
                size: 19,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          bottom: wide,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                _buildNavigation(vertical: true),
              Expanded(
                child: loading
                    ? const Center(
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1440),
                          child: ListView(
                            key: ValueKey((page, editor, tool)),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 32 : 16,
                              14,
                              wide ? 32 : 16,
                              32,
                            ),
                            children: switch (page) {
                              4 => chatView(),
                              5 => historyView(),
                              6 => settingsView(),
                              _ => editor ? toolView() : catalog(),
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: _buildNavigation(vertical: false),
              ),
      ),
    );
  }

  Widget _buildWelcomeView() => Scaffold(
    appBar: const MacTitleBar(title: 'AI Tools', isCatalog: false),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StudioHero(
                  title: 'Bem-vindo ao AI Tools',
                  description:
                      'Crie, resuma, edite e explore mídias com o Gemma no dispositivo.',
                  index: 0,
                  accent: AppTheme.primary,
                  label: 'INTELIGÊNCIA LOCAL',
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.folder_open_rounded,
                            color: AppTheme.primary,
                          ),
                          title: const Text('Acesso a arquivos'),
                          subtitle: const Text(
                            'Você seleciona arquivos diretamente pelo explorador do seu sistema.',
                          ),
                        ),
                        const Divider(),
                        ListTile(
                          leading: Icon(
                            Icons.download_rounded,
                            color: AppTheme.mediaAccent,
                          ),
                          title: Text('Download do modelo local'),
                          subtitle: Text(
                            'A internet só é necessária para baixar o modelo Gemma 4 E2B.',
                          ),
                        ),
                        Divider(),
                        ListTile(
                          leading: Icon(
                            Icons.shield_outlined,
                            color: AppTheme.audioAccent,
                          ),
                          title: Text('100% Privado'),
                          subtitle: Text(
                            'Suas mensagens, áudios e imagens são processados localmente.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: finishWelcome,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Começar a usar'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildNavigation({required bool vertical}) {
    const tabs = [
      ('Texto', Icons.text_fields_rounded),
      ('Mídia', Icons.image_outlined),
      ('Áudio', Icons.graphic_eq_rounded),
      ('Código', Icons.code_rounded),
      ('Chat', Icons.chat_bubble_outline_rounded),
    ];

    final buttons = [
      for (final (index, (label, icon)) in tabs.indexed)
        Semantics(
          selected: index == page && !editor,
          child: InkWell(
            onTap: busy || loading ? null : () => navigate(index),
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            child: Container(
              height: vertical ? 44 : 50,
              padding: EdgeInsets.symmetric(
                horizontal: vertical ? 12 : 6,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: index == page && !editor
                    ? AppTheme.primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: Flex(
                direction: vertical ? Axis.horizontal : Axis.vertical,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: vertical ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: index == page && !editor
                        ? AppTheme.onPrimary
                        : AppTheme.textSecondary,
                  ),
                  SizedBox(width: vertical ? 12 : 0, height: vertical ? 0 : 3),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: vertical ? 13.5 : 11,
                      fontWeight: index == page && !editor
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: index == page && !editor
                          ? AppTheme.onPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];

    if (vertical) {
      return Container(
        width: 220,
        height: double.infinity,
        decoration: const BoxDecoration(
          color: AppTheme.surfaceCard,
          border: Border(
            right: BorderSide(color: AppTheme.border),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/branding/app_icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Tools',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Estúdio Local',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                'ESTÚDIOS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
            for (final btn in buttons) ...[btn, const SizedBox(height: 4)],
            const Spacer(),
            const Divider(height: 1),
            const SizedBox(height: 10),
            _sidebarActionTile(
              icon: Icons.history_rounded,
              label: 'Histórico',
              selected: page == 5,
              onTap: busy || loading ? null : () => navigate(5),
            ),
            const SizedBox(height: 2),
            _sidebarActionTile(
              icon: Icons.settings_rounded,
              label: 'Configurações',
              selected: page == 6,
              onTap: busy || loading ? null : () => navigate(6),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ai.installed
                          ? AppTheme.primary
                          : Colors.orangeAccent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ai.installed ? 'Gemma pronto' : 'Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ai.installed
                                ? AppTheme.primary
                                : Colors.orangeAccent,
                          ),
                        ),
                        Text(
                          ai.models.isNotEmpty
                              ? ai.models.first.name
                              : 'Sem modelo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [for (final btn in buttons) Expanded(child: btn)],
      ),
    );
  }

  Widget _sidebarActionTile({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppTheme.primary : AppTheme.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppTheme.primary : AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void navigate(int index) => setState(() {
    page = index;
    editor = false;
    attachment = null;
  });

  Future<void> pick(AttachmentKind kind, {bool forChat = false}) async {
    setState(() => picking = true);
    try {
      final file = await Attachment.pick(kind);
      if (mounted && file != null) {
        setState(() {
          if (forChat) {
            chatAttachment = file;
            chatError = '';
          } else {
            attachment = file;
            output = '';
            failure = '';
          }
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => attachmentError(
            error.message ?? 'Falha ao abrir o arquivo.',
            forChat,
          ),
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => attachmentError(error.message, forChat));
    } catch (_) {
      if (mounted) {
        setState(
          () => attachmentError(
            'Não foi possível preparar o arquivo selecionado.',
            forChat,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  void attachmentError(String message, bool forChat) {
    if (forChat) {
      chatError = message;
    } else {
      failure = message;
    }
  }

  Future<void> sendChat() async {
    final file = chatAttachment;
    final text = chatInput.text.trim();
    if ((text.isEmpty && file == null) || busy || !ai.installed) return;
    if (file?.audioFitsModel == false) {
      setState(
        () => chatError =
            'Para análise pelo Gemma, use áudio de até 30 segundos.',
      );
      return;
    }
    final request = text.isEmpty ? 'Analise o arquivo anexado.' : text;
    final question = file == null ? request : '$request\n📎 ${file.name}';
    final recent = turns.reversed.take(chatContext).toList().reversed;
    String clip(String t) => t.length <= 420 ? t : t.substring(0, 420);
    final context = jsonEncode([
      for (final turn in recent)
        {'usuario': clip(turn.question), 'assistente': clip(turn.answer)},
    ]);
    setState(() {
      generating = true;
      pendingQuestion = question;
      chatAnswer = '';
      chatError = '';
    });
    try {
      await ai.ensureModelForCategory(4);
      await for (final chunk in ai.generate(
        qualityInstruction(
          'Você é o assistente local do AI Tools. Continue o diálogo em português quando apropriado. '
          'O JSON abaixo contém turnos anteriores como contexto. Responda à solicitação atual.\n$context',
        ),
        file?.withDocument(request) ?? request,
        images: file?.images ?? const [],
        audio: file?.audio,
      )) {
        if (!mounted) break;
        setState(() => chatAnswer += chunk);
      }
      if (!mounted) return;
      if (chatAnswer.trim().isEmpty) {
        setState(() => chatError = 'O modelo retornou uma resposta vazia.');
      } else {
        setState(() {
          turns.add((question: question, answer: chatAnswer));
          chatInput.clear();
          chatAttachment = null;
          pendingQuestion = '';
        });
      }
    } catch (error) {
      if (mounted) setState(() => chatError = 'Falha no chat local:\n$error');
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  List<Widget> chatView() => [
    heading(
      'Chat Local',
      'Converse diretamente com o modelo Gemma 4 E2B no dispositivo.',
    ),
    if (turns.isEmpty && !generating) ...[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.lightbulb_outline_rounded, color: AppTheme.primary),
                  const SizedBox(width: 10),
                  const Text(
                    'Comece uma conversa ou envie um anexo',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Você pode fazer perguntas, solicitar resumos, revisar códigos ou anexar imagens, áudios e documentos.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _suggestionChip('Como o Gemma 4 E2B funciona offline?'),
                  _suggestionChip('Dê 3 dicas para melhorar foco e produtividade.'),
                  _suggestionChip('Explique o que é inferência local de IA.'),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
    ],
    if (turns.isNotEmpty)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: busy
              ? null
              : () => setState(() {
                  turns.clear();
                  chatInput.clear();
                  chatAttachment = null;
                  chatError = '';
                }),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Limpar conversa'),
        ),
      ),
    for (final turn in turns) ...[
      ChatBubble(speaker: 'Você', text: turn.question),
      ChatBubble(speaker: 'Gemma', text: turn.answer),
    ],
    if (generating && pendingQuestion.isNotEmpty) ...[
      ChatBubble(speaker: 'Você', text: pendingQuestion),
      ChatBubble(
        speaker: 'Gemma',
        text: chatAnswer.isEmpty ? 'Processando resposta…' : chatAnswer,
        isPending: true,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(color: AppTheme.primary),
      ),
    ],
    if (chatError.isNotEmpty) errorText(chatError),
    const SizedBox(height: 8),
    chatComposer(),
  ];

  Widget _suggestionChip(String prompt) => ActionChip(
    label: Text(prompt),
    avatar: const Icon(Icons.arrow_outward_rounded, size: 14),
    onPressed: busy
        ? null
        : () {
            chatInput.text = prompt;
            sendChat();
          },
  );

  Widget chatComposer() => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chatAttachment case final file?) ...[
            AttachmentPreview(
              attachment: file,
              compact: true,
              onRemove: busy
                  ? null
                  : () => setState(() => chatAttachment = null),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: chatInput,
            enabled: !busy,
            maxLines: 4,
            minLines: 1,
            maxLength: 2500,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Escreva uma mensagem ou pergunta…',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PopupMenuButton<AttachmentKind>(
                enabled: !busy,
                tooltip: 'Anexar arquivo',
                icon: const Icon(Icons.attach_file_rounded),
                onSelected: (kind) => pick(kind, forChat: true),
                itemBuilder: (context) => [
                  for (final kind in AttachmentKind.values)
                    PopupMenuItem(
                      value: kind,
                      child: Row(
                        children: [
                          Icon(
                            switch (kind) {
                              AttachmentKind.image => Icons.image_outlined,
                              AttachmentKind.video => Icons.videocam_outlined,
                              AttachmentKind.audio => Icons.graphic_eq_rounded,
                              AttachmentKind.document =>
                                Icons.description_outlined,
                            },
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(kind.type.label ?? kind.name),
                        ],
                      ),
                    ),
                ],
              ),
              if (ai.installed)
                FilledButton.icon(
                  onPressed:
                      busy ||
                              (chatInput.text.trim().isEmpty &&
                                  chatAttachment == null)
                          ? null
                          : sendChat,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  label: const Text('Enviar'),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => navigate(6),
                  icon: const Icon(Icons.memory_rounded, size: 18),
                  label: const Text('Configurar modelo local'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 14.5,
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  Future<void> toggleFavorite(Tool item) async {
    if (updatingFavorites) return;
    final wasFavorite = favorites.contains(item);
    setState(() {
      updatingFavorites = true;
      if (wasFavorite) {
        favorites.remove(item);
      } else {
        favorites.add(item);
      }
    });
    try {
      await prefs.setStringList(
        favoritesKey,
        favorites.map((tool) => tool.name).toList(),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          if (wasFavorite) {
            favorites.add(item);
          } else {
            favorites.remove(item);
          }
        });
        notice('Não foi possível salvar o favorito.');
      }
    } finally {
      if (mounted) setState(() => updatingFavorites = false);
    }
  }

  List<Widget> catalog() {
    final query = search.text.trim().toLowerCase();
    final items = Tool.values
        .where(
          (item) =>
              item != Tool.chat &&
              (query.isNotEmpty || onlyFavorites || item.category == page) &&
              (!onlyFavorites || favorites.contains(item)) &&
              (query.isEmpty ||
                  '${item.title} ${item.description}'.toLowerCase().contains(
                    query,
                  )),
        )
        .toList();

    final (title, subtitle, accent) = switch (page) {
      1 => (
        'Mídia & Visão',
        'Conceito, edição e análise visual de imagem e vídeo.',
        AppTheme.mediaAccent,
      ),
      2 => (
        'Som & Voz',
        'Roteiros, edição de áudio e narrações em MP3.',
        AppTheme.audioAccent,
      ),
      3 => (
        'Código & Dev',
        'Criação de apps sob medida, componentes, refatoração e testes locais.',
        AppTheme.codeAccent,
      ),
      _ => (
        'Texto & Ideias',
        'Geração, revisão, tradução e ideias com IA local.',
        AppTheme.textAccent,
      ),
    };

    return [
      StudioHero(
        title: title,
        description: subtitle,
        index: page,
        accent: accent,
      ),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          onTap: busy ? null : () => navigate(6),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.memory_rounded, color: accent, size: 22),
          ),
          title: Text(
            'Modelo: ${ai.getModelForCategory(page).name}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            ai.installed
                ? (ai.categoryAssignments.containsKey(page)
                    ? 'Modelo específico atribuído a esta categoria'
                    : 'Pronto para uso local no dispositivo')
                : 'Modelo não configurado. Clique para baixar ou vincular.',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      ),
      const SizedBox(height: 18),
      TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Buscar ferramentas por nome ou descrição…',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpar busca',
                  onPressed: () => setState(search.clear),
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          FilterChip(
            avatar: Icon(
              onlyFavorites ? Icons.star_rounded : Icons.star_border_rounded,
              color: onlyFavorites ? AppTheme.primary : null,
              size: 18,
            ),
            label: const Text('Favoritos'),
            selected: onlyFavorites,
            onSelected: (value) => setState(() => onlyFavorites = value),
          ),
          Text(
            '${items.length} ${items.length == 1 ? 'ferramenta' : 'ferramentas'}',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (items.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: const [
                Icon(
                  Icons.search_off_rounded,
                  size: 40,
                  color: AppTheme.textMuted,
                ),
                SizedBox(height: 12),
                Text(
                  'Nenhuma ferramenta encontrada',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tente alterar os termos da busca ou desativar o filtro de favoritos.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1150
              ? 4
              : constraints.maxWidth >= 800
                  ? 3
                  : constraints.maxWidth >= 520
                      ? 2
                      : 1;
          final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          const cardHeight = 88.0;

          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in items)
                SizedBox(
                  width: width,
                  height: cardHeight,
                  child: ToolCard(
                    tool: item,
                    accent: switch (item.category) {
                      1 => AppTheme.mediaAccent,
                      2 => AppTheme.audioAccent,
                      3 => AppTheme.codeAccent,
                      _ => AppTheme.textAccent,
                    },
                    isFavorite: favorites.contains(item),
                    onTap: () => openTool(item),
                    onToggleFavorite: updatingFavorites
                        ? null
                        : () => toggleFavorite(item),
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }

  Future<({double? seconds})?> chooseVideoDuration({
    required bool poster,
  }) async {
    var value = '';
    String? error;
    return showDialog<({double? seconds})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(poster ? 'Duração do vídeo' : 'Exportar vídeo'),
          content: TextField(
            autofocus: poster,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (text) => value = text.trim(),
            decoration: InputDecoration(
              labelText: poster
                  ? 'Duração em segundos'
                  : 'Até o segundo (opcional)',
              helperText: poster
                  ? null
                  : 'Deixe em branco para exportar o vídeo inteiro.',
              helperMaxLines: 2,
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final seconds = double.tryParse(value.replaceAll(',', '.'));
                if (!poster && value.isEmpty) {
                  Navigator.pop(context, (seconds: null));
                } else if (seconds == null ||
                    !seconds.isFinite ||
                    seconds < (poster ? 1 / 15 : 0.001)) {
                  refresh(
                    () => error = 'Informe um número positivo em segundos.',
                  );
                } else {
                  Navigator.pop(context, (seconds: seconds));
                }
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> exportMedia({
    bool videoPoster = false,
    bool jpeg = false,
  }) async {
    if (busy) return;
    final file = attachment;
    final text = exportText;
    final selectedTool = tool;
    double? seconds;
    if (videoPoster || selectedTool == Tool.videoEdit) {
      final duration = await chooseVideoDuration(poster: videoPoster);
      if (!mounted || duration == null || busy) return;
      seconds = duration.seconds;
    }
    setState(() {
      exporting = true;
      failure = '';
    });
    try {
      final saved = switch (selectedTool) {
        Tool.mediaGenerate when videoPoster => await MediaExport.posterVideo(
          text,
          seconds!,
        ),
        Tool.videoEdit => await MediaExport.videoClip(file!, seconds),
        Tool.mediaGenerate => await MediaExport.save(
          await MediaExport.poster(text),
          'cartaz.png',
          'image/png',
        ),
        Tool.imageEdit when jpeg => await MediaExport.saveJpeg(
          await MediaExport.grayscale(file!.parts.single),
          'imagem-cinza.jpg',
        ),
        Tool.imageEdit => await MediaExport.save(
          await MediaExport.grayscale(file!.parts.single),
          'imagem-cinza.png',
          'image/png',
        ),
        Tool.audioEdit => await MediaExport.saveMp3(
          MediaExport.normalizeWav(file!.parts.single),
          mp3Bitrate,
          'audio-normalizado.mp3',
        ),
        Tool.audioGenerate => await MediaExport.saveNarration(text, mp3Bitrate),
        _ => throw StateError('Exportação indisponível.'),
      };
      if (saved) notice('Arquivo exportado e salvo com sucesso.');
    } catch (error) {
      if (mounted) setState(() => failure = 'Falha ao exportar:\n$error');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget? exportButton() {
    final hasText = exportText.isNotEmpty;
    final label = switch (tool) {
      Tool.mediaGenerate when hasText && MediaExport.supportsImages =>
        'Criar cartaz PNG com o texto',
      Tool.audioGenerate when hasText && MediaExport.supportsAudio =>
        'Gerar narração MP3 offline',
      Tool.imageEdit when attachment != null && MediaExport.supportsImages =>
        'Salvar imagem em preto e branco (PNG)',
      Tool.videoEdit when attachment != null && MediaExport.supportsVideo =>
        'Exportar vídeo inteiro ou recortar',
      Tool.audioEdit when attachment != null && MediaExport.supportsAudio =>
        'Salvar MP3 normalizado',
      _ => null,
    };
    if (label == null) return null;
    return OutlinedButton.icon(
      onPressed: busy ? null : exportMedia,
      icon: const Icon(Icons.save_alt_rounded),
      label: Text(label),
    );
  }

  List<Widget> toolView() => [
    Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Icon(tool.icon, color: AppTheme.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tool.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tool.description,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 16),
    if (tool == Tool.customApp) ...[
      CustomAppConfigurator(
        initialText: input.text,
        onApply: (spec) => setState(() => input.text = spec),
      ),
    ],
    if (tool.attachmentKind == null && input.text.isEmpty && tool != Tool.customApp)
      Align(
        alignment: Alignment.centerLeft,
        child: ActionChip(
          avatar: const Icon(Icons.lightbulb_outline_rounded, size: 16),
          label: const Text('Preencher exemplo de prompt'),
          onPressed: busy
              ? null
              : () => setState(() => input.text = tool.promptSample),
        ),
      ),
    const SizedBox(height: 10),
    if ((tool.attachmentKind ?? AttachmentKind.document) case final kind) ...[
      if (attachment == null)
        OutlinedButton.icon(
          onPressed: busy ? null : () => pick(kind),
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            picking
                ? 'Abrindo arquivo…'
                : switch (kind) {
                    AttachmentKind.image => 'Selecionar imagem',
                    AttachmentKind.video => 'Selecionar vídeo',
                    AttachmentKind.audio => 'Importar áudio',
                    AttachmentKind.document => 'Importar documento',
                  },
          ),
        )
      else
        AttachmentPreview(
          attachment: attachment!,
          onRemove: busy ? null : () => setState(() => attachment = null),
        ),
      if (kind == AttachmentKind.audio)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'Importe áudio para exportar em MP3. Análise pelo Gemma aceita até 30 segundos.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
          ),
        ),
      if (kind == AttachmentKind.video)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            Attachment.nativeExportSupported
                ? 'A análise usa até três quadros amostrados, sem áudio.'
                : 'A análise usa um quadro do vídeo, sem áudio.',
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
          ),
        ),
      const SizedBox(height: 14),
    ],
    TextField(
      controller: input,
      enabled: !busy,
      minLines: 4,
      maxLines: 8,
      maxLength: 4000,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: 'Sua solicitação',
        alignLabelWithHint: true,
        hintText: tool == Tool.translate
            ? 'Informe o idioma de destino e cole o texto…'
            : tool == Tool.customApp
                ? 'Especificação do app customizado ou use o painel acima…'
                : 'Digite ou cole o texto aqui…',
      ),
    ),
    const SizedBox(height: 14),
    if (!ai.supported || !ai.installed)
      OutlinedButton.icon(
        onPressed: busy ? null : () => navigate(6),
        icon: const Icon(Icons.memory_rounded),
        label: const Text('Configurar modelo local Gemma'),
      )
    else
      FilledButton.icon(
        onPressed:
            busy ||
                    (tool.attachmentKind != null
                        ? attachment == null
                        : input.text.trim().isEmpty && attachment == null)
                ? null
                : generate,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: Text(generating ? 'Gerando resposta local…' : 'Gerar resposta'),
      ),
    if (generating)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: LinearProgressIndicator(color: AppTheme.primary),
      ),
    if (exporting)
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              'Exportando arquivo…',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ?exportButton(),
        if (MediaExport.supportsImages &&
            tool == Tool.imageEdit &&
            attachment != null)
          OutlinedButton.icon(
            onPressed: busy ? null : () => exportMedia(jpeg: true),
            icon: const Icon(Icons.image_outlined),
            label: const Text('Salvar em preto e branco (JPG)'),
          ),
        if (MediaExport.supportsVideo &&
            tool == Tool.mediaGenerate &&
            exportText.isNotEmpty)
          OutlinedButton.icon(
            onPressed: busy ? null : () => exportMedia(videoPoster: true),
            icon: const Icon(Icons.movie_outlined),
            label: const Text('Criar vídeo com o cartaz'),
          ),
      ],
    ),
    if (failure.isNotEmpty) errorText(failure),
    if (output.isNotEmpty) ...[
      const SizedBox(height: 20),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: AppTheme.primary, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Resposta',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Copiar resposta',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: output));
                      notice('Resposta copiada para a área de transferência.');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                  ),
                ],
              ),
              const Divider(height: 20),
              SelectableText(
                output,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  ];

  List<Widget> historyView() => [
    heading(
      'Histórico Local',
      'Até 50 respostas geradas recentemente, salvas no dispositivo.',
    ),
    if (history.isEmpty)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: const [
              Icon(Icons.history_rounded, size: 40, color: AppTheme.textMuted),
              SizedBox(height: 12),
              Text(
                'Nenhuma resposta salva ainda',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              SizedBox(height: 4),
              Text(
                'Gere textos ou análises em qualquer ferramenta para visualizá-las aqui.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      )
    else ...[
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Limpar histórico'),
          onPressed: () async {
            if (!await confirm(
                  'Limpar histórico?',
                  'Todas as respostas salvas serão apagadas deste dispositivo.',
                ) ||
                !mounted) {
              return;
            }
            setState(history.clear);
            await persist();
          },
        ),
      ),
      const SizedBox(height: 8),
      for (final entry in history)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(entry.tool.icon, color: AppTheme.primary, size: 20),
              ),
              title: Text(
                entry.tool.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                entry.input,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => openTool(entry.tool, entry),
            ),
          ),
        ),
    ],
  ];

  Widget errorText(String message) => Container(
    margin: const EdgeInsets.symmetric(vertical: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.redAccent.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(
            message,
            style: const TextStyle(color: Colors.redAccent, fontSize: 13),
          ),
        ),
      ],
    ),
  );

  Future<void> updateSettings(VoidCallback update) async {
    if (busy) return;
    final old = (mp3Bitrate, chatContext, saveHistory, studioMode, accentColor);
    setState(() {
      savingSettings = true;
      update();
    });
    try {
      await prefs.setString(
        settingsKey,
        jsonEncode({
          'mp3Bitrate': mp3Bitrate,
          'chatContext': chatContext,
          'saveHistory': saveHistory,
          'studioMode': studioMode,
          'accentColor': accentColor.toARGB32(),
        }),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          mp3Bitrate = old.$1;
          chatContext = old.$2;
          saveHistory = old.$3;
          studioMode = old.$4;
          accentColor = old.$5;
          AppTheme.setAccentColor(old.$5);
        });
      }
      notice('Não foi possível salvar as configurações.');
    } finally {
      if (mounted) setState(() => savingSettings = false);
    }
  }

  Widget settingsSection(String title, List<Widget> items) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            item,
          ],
        ],
      ),
    ),
  );

  List<Widget> settingsView() => [
    heading(
      'Configurações',
      'Preferências gerais, aparência visual e modelos de IA.',
    ),
    _settingsTabBar(),
    ...switch (settingsTab) {
      1 => _appearanceSettings(),
      2 => _modelsSettings(),
      _ => _generalSettings(),
    },
  ];

  Widget _settingsTabBar() {
    const tabs = [
      ('Geral', Icons.tune_rounded),
      ('Aparência', Icons.palette_outlined),
      ('Modelos', Icons.memory_rounded),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          for (final (index, (label, icon)) in tabs.indexed)
            Expanded(
              child: Semantics(
                selected: settingsTab == index,
                child: InkWell(
                  onTap: busy ? null : () => setState(() => settingsTab = index),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: settingsTab == index
                          ? AppTheme.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: 18,
                          color: settingsTab == index
                              ? AppTheme.onPrimary
                              : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: settingsTab == index
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: settingsTab == index
                                ? AppTheme.onPrimary
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _generalSettings() => [
    settingsSection('Qualidade da IA', [
      SwitchListTile(
        title: const Text('Modo Estúdio'),
        subtitle: const Text(
          'Instrui o Gemma a gerar respostas mais aprofundadas, detalhadas e conferidas.',
        ),
        value: studioMode,
        activeThumbColor: AppTheme.studioAccent,
        onChanged: busy
            ? null
            : (value) => updateSettings(() => studioMode = value),
      ),
    ]),
    settingsSection('Áudio e Vídeo', [
      const ListTile(
        leading: Icon(Icons.audio_file_outlined),
        title: Text('Formatos de exportação'),
        subtitle: Text('Áudio em MP3, imagens em PNG/JPG e vídeo em MP4.'),
      ),
      if (MediaExport.usesDesktopEncoder)
        const ListTile(
          leading: Icon(Icons.terminal_rounded),
          title: Text('Codificação local'),
          subtitle: Text(
            'Utiliza FFmpeg disponível no PATH. Narração no Linux utiliza eSpeak NG.',
          ),
        ),
      ListTile(
        title: const Text('Taxa de bits do áudio MP3'),
        trailing: DropdownButton<int>(
          value: mp3Bitrate,
          underline: const SizedBox(),
          onChanged: busy
              ? null
              : (value) {
                  if (value != null) updateSettings(() => mp3Bitrate = value);
                },
          items: [
            for (final value in bitrates)
              DropdownMenuItem(value: value, child: Text('$value kbps')),
          ],
        ),
      ),
      const ListTile(
        leading: Icon(Icons.video_file_outlined),
        title: Text('Controle de duração'),
        subtitle: Text(
          'Defina a duração do cartaz em vídeo ou selecione o ponto de corte do vídeo original.',
        ),
      ),
    ]),
    settingsSection('Chat e Privacidade', [
      ListTile(
        title: const Text('Contexto do chat'),
        subtitle: const Text('Quantidade de turnos anteriores enviados ao modelo.'),
        trailing: DropdownButton<int>(
          value: chatContext,
          underline: const SizedBox(),
          onChanged: busy
              ? null
              : (value) {
                  if (value != null) updateSettings(() => chatContext = value);
                },
          items: [
            for (var value = 0; value <= 5; value++)
              DropdownMenuItem(value: value, child: Text('$value')),
          ],
        ),
      ),
      SwitchListTile(
        title: const Text('Salvar histórico das ferramentas'),
        subtitle: const Text('Guarda as próximas respostas geradas no dispositivo.'),
        value: saveHistory,
        activeThumbColor: AppTheme.primary,
        onChanged: busy
            ? null
            : (value) => updateSettings(() => saveHistory = value),
      ),
      ListTile(
        leading: const Icon(Icons.history_rounded),
        title: const Text('Abrir histórico'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: busy ? null : () => navigate(5),
      ),
    ]),
    settingsSection('Preferências do Aplicativo', [
      ListTile(
        leading: const Icon(Icons.restore_rounded),
        title: const Text('Restaurar padrões'),
        subtitle: const Text(
          'MP3 128 kbps, 3 turnos de contexto, histórico ativado, modo normal e cor de destaque original.',
        ),
        onTap: busy
            ? null
            : () => updateSettings(() {
                mp3Bitrate = 128;
                chatContext = 3;
                saveHistory = true;
                studioMode = false;
                accentColor = AppTheme.defaultPrimary;
                AppTheme.setAccentColor(AppTheme.defaultPrimary);
              }),
      ),
    ]),
  ];

  List<Widget> _appearanceSettings() => [
    settingsSection('Cor de Destaque', [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Escolha a cor de destaque principal do AI Tools. Ela personaliza dinamicamente as abas ativas, botões, ícones, seletores e indicadores de status em todo o aplicativo.',
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final option in AppTheme.presetAccentColors)
                  _accentColorChip(option),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : _pickCustomColorDialog,
                  icon: const Icon(Icons.colorize_rounded, size: 18),
                  label: const Text('Cor personalizada (Hex)'),
                ),
                TextButton.icon(
                  onPressed: busy ||
                          accentColor.toARGB32() ==
                              AppTheme.defaultPrimary.toARGB32()
                      ? null
                      : () {
                          updateSettings(() {
                            accentColor = AppTheme.defaultPrimary;
                            AppTheme.setAccentColor(AppTheme.defaultPrimary);
                          });
                          notice('Cor de destaque restaurada para o padrão.');
                        },
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('Restaurar cor padrão'),
                ),
              ],
            ),
          ],
        ),
      ),
    ]),
    settingsSection('Demonstração em Tempo Real', [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pré-visualização dos componentes do AI Tools com a cor selecionada:',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.bolt_rounded, size: 18),
                  label: const Text('Ação Principal'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Ação Secundária'),
                ),
                FilterChip(
                  label: const Text('Tag Selecionada'),
                  selected: true,
                  avatar: const Icon(Icons.star_rounded, size: 16),
                  onSelected: (_) {},
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: AppTheme.primary,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'STATUS ATIVO',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: 0.65,
                color: AppTheme.primary,
                backgroundColor: AppTheme.surfaceElevated,
                minHeight: 6,
              ),
            ),
          ],
        ),
      ),
    ]),
  ];

  Widget _accentColorChip(AccentColorOption option) {
    final isSelected = accentColor.toARGB32() == option.color.toARGB32();
    return InkWell(
      onTap: busy
          ? null
          : () {
              updateSettings(() {
                accentColor = option.color;
                AppTheme.setAccentColor(option.color);
              });
              notice('Cor de destaque alterada para "${option.name}".');
            },
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? option.color.withValues(alpha: 0.16)
              : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          border: Border.all(
            color: isSelected ? option.color : AppTheme.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: option.color,
                shape: BoxShape.circle,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: option.color.withValues(alpha: 0.5),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: isSelected
                  ? Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: option.color.computeLuminance() > 0.45
                          ? Colors.black
                          : Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            Text(
              option.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color:
                    isSelected ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCustomColorDialog() async {
    final hexController = TextEditingController(
      text: accentColor
          .toARGB32()
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase(),
    );
    String? errorMsg;
    Color previewColor = accentColor;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          void validateAndPreview(String val) {
            final clean = val.replaceAll('#', '').trim();
            if (clean.length == 6) {
              final parsed = int.tryParse('FF$clean', radix: 16);
              if (parsed != null) {
                setDialogState(() {
                  previewColor = Color(parsed);
                  errorMsg = null;
                });
                return;
              }
            }
            setDialogState(() {
              errorMsg =
                  'Formato inválido. Use 6 caracteres hexadecimais (ex: 2EE59D).';
            });
          }

          return AlertDialog(
            title: const Text('Cor de Destaque Personalizada'),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Digite o código hexadecimal da cor desejada para o aplicativo:',
                    style:
                        TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: previewColor,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSmall),
                          border: Border.all(color: AppTheme.border),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: hexController,
                          decoration: InputDecoration(
                            prefixText: '# ',
                            hintText: 'RRGGBB',
                            errorText: errorMsg,
                            isDense: true,
                          ),
                          onChanged: validateAndPreview,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: errorMsg != null
                    ? null
                    : () {
                        final clean =
                            hexController.text.replaceAll('#', '').trim();
                        final parsed = int.tryParse('FF$clean', radix: 16);
                        if (parsed != null) {
                          final newColor = Color(parsed);
                          updateSettings(() {
                            accentColor = newColor;
                            AppTheme.setAccentColor(newColor);
                          });
                          notice('Cor personalizada aplicada com sucesso.');
                        }
                        Navigator.of(dialogCtx).pop();
                      },
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _modelsSettings() => [
    settingsSection('Atribuição de Modelos por Categoria', [
      ListTile(
        leading: Icon(Icons.alt_route_rounded, color: AppTheme.primary),
        title: const Text('Modelos Especializados por Categoria'),
        subtitle: const Text(
          'Defina qual modelo processa cada tipo de ferramenta no app.',
        ),
      ),
      for (final cat in ToolCategory.values)
        ListTile(
          leading: Icon(
            cat.icon,
            color: switch (cat.id) {
              1 => AppTheme.mediaAccent,
              2 => AppTheme.audioAccent,
              3 => AppTheme.codeAccent,
              _ => AppTheme.primary,
            },
          ),
          title: Text(cat.title),
          subtitle: Text(
            'Modelo em uso: ${ai.getModelForCategory(cat.id).name}',
          ),
          trailing: DropdownButton<String?>(
            value: ai.categoryAssignments[cat.id],
            underline: const SizedBox(),
            hint: const Text('Padrão (Geral)'),
            onChanged: busy
                ? null
                : (chosenId) async {
                    await ai.assignCategoryModel(cat.id, chosenId);
                    setState(() {});
                    notice('Atribuição de "${cat.title}" atualizada.');
                  },
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Padrão (Geral)'),
              ),
              for (final m in ai.models)
                DropdownMenuItem<String?>(
                  value: m.id,
                  child: Text(m.name),
                ),
            ],
          ),
        ),
    ]),
    settingsSection('Modelos no Aplicativo (${ai.models.length})', [
      for (final m in ai.models)
        ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (m.id == ai.activeModelId)
                  ? AppTheme.primary.withValues(alpha: 0.15)
                  : AppTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (m.id == ai.activeModelId)
                    ? AppTheme.primary.withValues(alpha: 0.3)
                    : AppTheme.border,
              ),
            ),
            child: Icon(
              Icons.memory_rounded,
              color: (m.id == ai.activeModelId)
                  ? AppTheme.primary
                  : AppTheme.textSecondary,
              size: 20,
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  m.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (m.id == ai.activeModelId) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'ATIVO',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          subtitle: Text(
            m.path ?? 'Modelo padrão oficial do dispositivo',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (m.id != ai.activeModelId)
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() => changingModel = true);
                          try {
                            await ai.activateModel(m);
                            notice('Modelo "${m.name}" definido como ativo.');
                          } catch (e) {
                            notice('Erro ao ativar: $e');
                          } finally {
                            if (mounted) {
                              setState(() => changingModel = false);
                            }
                          }
                        },
                  child: const Text('Ativar'),
                ),
              if (!m.isBuiltIn)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  color: AppTheme.textMuted,
                  tooltip: 'Remover modelo cadastrado',
                  onPressed: busy
                      ? null
                      : () async {
                          if (!await confirm(
                                'Remover ${m.name}?',
                                'O modelo será desvinculado do app. O arquivo no disco não será apagado.',
                              ) ||
                              !mounted) {
                            return;
                          }
                          await ai.unregisterModel(m.id);
                          setState(() {});
                          notice('Modelo removido.');
                        },
                ),
            ],
          ),
        ),
      ListTile(
        leading: Icon(
          Icons.add_circle_outline_rounded,
          color: AppTheme.primary,
        ),
        title: const Text('Cadastrar novo modelo local (.litertlm)'),
        subtitle: const Text(
          'Vincule outro modelo LiteRT-LM salvo no computador.',
        ),
        onTap: busy ? null : _addNewModelDialog,
      ),
    ]),
    ...modelView(),
  ];

  List<Widget> modelView() => [
    heading(
      'Modelo Local',
      'Gerencie o modelo Gemma 4 E2B via Flutter Edge AI e LiteRT-LM.',
    ),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.memory_rounded, color: AppTheme.primary, size: 28),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Gemma 4 E2B',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Flutter Edge AI · LiteRT-LM',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              ai.supported
                  ? 'O download inicial exige conexão com a internet e cerca de 2,6 GB de armazenamento. Após instalado, funciona totalmente offline.'
                  : 'Inferência local suportada nas plataformas nativas do sistema.',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
            ),
            if (modelFailure case final message?) errorText(message),
            const SizedBox(height: 16),
            if (changingModel) ...[
              LinearProgressIndicator(
                value: progress == 0 ? null : progress,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 10),
              Text(
                ai.installed
                    ? 'Removendo modelo…'
                    : 'Instalando modelo… ${(progress * 100).round()}%',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              ),
            ] else if (ai.supported && ai.installed) ...[
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          color: AppTheme.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Instalado e Pronto',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => changeModel(ModelAction.remove),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Desvincular / Remover'),
                  ),
                ],
              ),
              if (ai.linkedPath case final path?) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.link_rounded, color: AppTheme.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Modelo vinculado localmente',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              path,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => changeModel(ModelAction.link),
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Vincular outro arquivo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: scanningModels || busy ? null : () => scanForModels(),
                    icon: scanningModels
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search_rounded, size: 18),
                    label: Text(
                      scanningModels
                          ? 'Escaneando PC…'
                          : 'Procurar outros modelos no PC',
                    ),
                  ),
                ],
              ),
            ] else if (ai.supported) ...[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => changeModel(ModelAction.download),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Baixar modelo (~2.6 GB)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => changeModel(ModelAction.link),
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Vincular arquivo (.litertlm)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: scanningModels || busy ? null : () => scanForModels(),
                    icon: scanningModels
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.manage_search_rounded, size: 18),
                    label: Text(
                      scanningModels
                          ? 'Procurando modelos…'
                          : 'Procurar modelos no computador',
                    ),
                  ),
                ],
              ),
            ],
            if (detectedModels.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: AppTheme.primary, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Modelos encontrados no computador (${detectedModels.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final path in detectedModels)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.memory_rounded, color: AppTheme.textSecondary, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              path.split(RegExp(r'[/\\]')).last,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: busy || (ai.linkedPath == path)
                            ? null
                            : () => linkSpecificModel(path),
                        child: Text(ai.linkedPath == path ? 'Vinculado' : 'Vincular'),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  ];
}
