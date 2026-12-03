import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/tool_definitions.dart';

class LocalAi {
  static const file = 'gemma-4-E2B-it.litertlm';
  static const _linkedModelPathKey = 'linked_gemma_model_path';
  static const _modelsListKey = 'registered_models_profiles_v1';
  static const _categoryAssignmentsKey = 'category_model_assignments_v1';
  static const _activeModelIdKey = 'active_model_id_v1';

  static const url =
      'https://huggingface.co/litert-community/'
      'gemma-4-E2B-it-litert-lm/resolve/'
      'b3ca0d2f076785a8f4b2219ddbd2bdb99954eae1/$file';

  static const defaultModelId = 'gemma_4_e2b_default';
  static const defaultModel = ModelProfile(
    id: defaultModelId,
    name: 'Gemma 4 E2B (Oficial)',
    isBuiltIn: true,
  );

  bool get supported => true;
  bool get installed =>
      _ready &&
      (FlutterEdgeAi.activeModelSpec != null ||
          (_linkedPath != null && _linkedPath!.isNotEmpty));

  String? get linkedPath => _linkedPath;
  String? _linkedPath;

  // Lista de modelos registrados no app
  List<ModelProfile> get models => List.unmodifiable(_models);
  final List<ModelProfile> _models = [defaultModel];

  // Mapeamento: 0 Texto/Chat, 1 Mídia, 2 Áudio, 3 Código -> ID do modelo.
  Map<int, String> get categoryAssignments =>
      Map.unmodifiable(_categoryAssignments);
  final Map<int, String> _categoryAssignments = {};

  String get activeModelId => _activeModelId ?? defaultModelId;
  String? _activeModelId;

  ModelProfile get activeModel {
    final found = _models.where((m) => m.id == activeModelId);
    return found.isNotEmpty ? found.first : defaultModel;
  }

  bool _ready = false;
  Future<void>? _initialization;
  final _preferences = SharedPreferencesAsync();

  Future<void> initialize() async {
    if (_ready) return;
    try {
      await (_initialization ??= _initializeModel());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeModel() async {
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
    try {
      await _loadConfig();

      // Tenta carregar o modelo ativo salvo
      final active = activeModel;
      if (active.path != null && await File(active.path!).exists()) {
        try {
          await _activateLinkedModel(active.path!);
          _linkedPath = active.path;
          return;
        } catch (_) {}
      }

      final legacySavedPath = await _preferences.getString(_linkedModelPathKey);
      if (legacySavedPath != null && await File(legacySavedPath).exists()) {
        try {
          await _activateLinkedModel(legacySavedPath);
          _linkedPath = legacySavedPath;
          return;
        } catch (_) {}
      }

      if (FlutterEdgeAi.activeModelSpec != null) {
        return;
      }

      // Procura automaticamente por modelos baixados no computador
      final detected = await scanLocalModels(broad: false);
      if (detected.isNotEmpty) {
        try {
          final first = detected.first;
          final fileName = first.split(RegExp(r'[/\\]')).last;
          await registerModel(
            name: fileName,
            path: first,
            setAsActive: true,
          );
        } catch (_) {}
      }
    } finally {
      _ready = true;
    }
  }

  Future<void> _loadConfig() async {
    try {
      // Carrega perfis de modelos
      final modelsJson = await _preferences.getString(_modelsListKey);
      if (modelsJson != null) {
        final decoded = jsonDecode(modelsJson) as List<dynamic>;
        _models.clear();
        _models.add(defaultModel);
        for (final item in decoded) {
          final profile = ModelProfile.fromJson(item as Map<String, dynamic>);
          if (profile.id != defaultModelId) {
            _models.add(profile);
          }
        }
      }

      // Carrega atribuições de categorias
      final assignmentsJson =
          await _preferences.getString(_categoryAssignmentsKey);
      if (assignmentsJson != null) {
        final decoded = jsonDecode(assignmentsJson) as Map<String, dynamic>;
        _categoryAssignments.clear();
        decoded.forEach((key, value) {
          final catId = int.tryParse(key);
          if (catId != null && value is String) {
            _categoryAssignments[catId] = value;
          }
        });
      }

      _activeModelId = await _preferences.getString(_activeModelIdKey);
    } catch (_) {}
  }

  Future<void> _saveConfig() async {
    try {
      await _preferences.setString(
        _modelsListKey,
        jsonEncode(_models.map((m) => m.toJson()).toList()),
      );
      await _preferences.setString(
        _categoryAssignmentsKey,
        jsonEncode(
          _categoryAssignments.map((k, v) => MapEntry(k.toString(), v)),
        ),
      );
      if (_activeModelId != null) {
        await _preferences.setString(_activeModelIdKey, _activeModelId!);
      }
    } catch (_) {}
  }

  /// Cadastra um novo modelo local e opcionalmente o ativa.
  Future<ModelProfile> registerModel({
    required String name,
    required String path,
    bool setAsActive = true,
  }) async {
    final id = 'model_${DateTime.now().millisecondsSinceEpoch}_${path.hashCode.abs()}';
    final profile = ModelProfile(
      id: id,
      name: name,
      path: path,
      isBuiltIn: false,
    );

    // Evita duplicatas pelo mesmo caminho
    _models.removeWhere((m) => m.path == path);
    _models.add(profile);

    if (setAsActive) {
      await activateModel(profile);
    }
    await _saveConfig();
    return profile;
  }

  /// Remove um modelo cadastrado.
  Future<void> unregisterModel(String modelId) async {
    if (modelId == defaultModelId) return;
    _models.removeWhere((m) => m.id == modelId);

    // Remove qualquer atribuição de categoria para esse modelo
    _categoryAssignments.removeWhere((_, mId) => mId == modelId);

    if (_activeModelId == modelId) {
      await activateModel(defaultModel);
    }
    await _saveConfig();
  }

  /// Define qual modelo atende a uma categoria (0: Texto/Chat, 1: Mídia, 2: Áudio, 3: Código).
  /// Passar `null` restaura o uso do modelo padrão.
  Future<void> assignCategoryModel(int categoryId, String? modelId) async {
    if (modelId == null) {
      _categoryAssignments.remove(categoryId);
    } else {
      _categoryAssignments[categoryId] = modelId;
    }
    await _saveConfig();
  }

  /// Retorna o modelo atribuído a uma categoria (ou o modelo ativo/padrão se nenhum estiver explicitamente atribuído).
  ModelProfile getModelForCategory(int categoryId) {
    final assignedId = _categoryAssignments[categoryId];
    if (assignedId != null) {
      final matches = _models.where((m) => m.id == assignedId);
      if (matches.isNotEmpty) return matches.first;
    }
    return activeModel;
  }

  /// Garante que o modelo configurado para a categoria solicitada esteja ativo antes da inferência.
  Future<void> ensureModelForCategory(int categoryId) async {
    final target = getModelForCategory(categoryId);
    if (_activeModelId != target.id) {
      await activateModel(target);
    }
  }

  /// Ativa o modelo especificado para inferência.
  Future<void> activateModel(ModelProfile profile) async {
    await initialize();
    if (profile.path != null) {
      await _activateLinkedModel(profile.path!);
      _linkedPath = profile.path;
    } else if (profile.isBuiltIn) {
      // Se for o oficial, ativa a spec padrão
      _linkedPath = null;
    }
    _activeModelId = profile.id;
    await _preferences.setString(_activeModelIdKey, profile.id);
  }

  /// Escaneia pastas conhecidas sem bloquear a interface.
  /// A busca ampla também inclui a raiz do usuário e a pasta de execução.
  Future<List<String>> scanLocalModels({bool broad = true}) async {
    if (kIsWeb) return const [];
    final results = <String>[];
    final searchDirs = <Directory>[];

    try {
      final userHome = Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'];
      if (userHome != null && userHome.isNotEmpty) {
        searchDirs.addAll([
          Directory('$userHome/Downloads'),
          Directory('$userHome/Documents'),
          Directory('$userHome/models'),
          Directory('$userHome/.cache'),
        ]);
        if (broad) searchDirs.add(Directory(userHome));
      }
      final localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.isNotEmpty) {
        searchDirs.add(Directory('$localAppData/Google/LiteRT-LM'));
        searchDirs.add(Directory('$localAppData/flutter_edge_ai'));
      }
      if (broad) searchDirs.add(Directory.current);
    } catch (_) {}

    for (final dir in searchDirs) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File) {
            final name = entity.uri.pathSegments.last.toLowerCase();
            if (name.endsWith('.litertlm') ||
                (name.contains('gemma') &&
                    (name.endsWith('.bin') || name.endsWith('.task')))) {
              results.add(entity.path);
            }
          } else if (entity is Directory) {
            final folderName = entity.uri.pathSegments
                .where((s) => s.isNotEmpty)
                .last
                .toLowerCase();
            if (folderName.contains('gemma') ||
                folderName.contains('model') ||
                folderName.contains('litert')) {
              try {
                await for (final sub in entity.list(followLinks: false)) {
                  if (sub is File) {
                    final subName = sub.uri.pathSegments.last.toLowerCase();
                    if (subName.endsWith('.litertlm') ||
                        (subName.contains('gemma') &&
                            (subName.endsWith('.bin') ||
                                subName.endsWith('.task')))) {
                      results.add(sub.path);
                    }
                  }
                }
              } catch (_) {}
            }
          }
        }
      } catch (_) {}
    }

    return results.toSet().toList();
  }

  Future<void> install(void Function(double) progress) async {
    await initialize();
    if (installed && _linkedPath == null) {
      progress(1);
      return;
    }
    await _gemmaInstaller()
        .fromNetwork(url)
        .withProgress((value) => progress(value / 100))
        .install();
    _linkedPath = null;
    _activeModelId = defaultModelId;
    await _preferences.remove(_linkedModelPathKey);
    await _saveConfig();
  }

  /// Vincula e registra um modelo a partir de um caminho.
  Future<void> reuse(String path) async {
    final fileName = path.split(RegExp(r'[/\\]')).last;
    await registerModel(
      name: fileName,
      path: path,
      setAsActive: true,
    );
  }

  Future<void> _activateLinkedModel(String path) async {
    await _gemmaInstaller().fromFile(path).install();
  }

  InferenceInstallationBuilder _gemmaInstaller() => FlutterEdgeAi.installModel(
    modelType: ModelType.gemma4,
    fileType: ModelFileType.litertlm,
  );

  Future<void> remove() async {
    try {
      await FlutterEdgeAi.uninstallModel(file);
    } catch (_) {}
    _linkedPath = null;
    await _preferences.remove(_linkedModelPathKey);
  }

  Stream<String> generate(
    String instruction,
    String input, {
    List<Uint8List> images = const [],
    Uint8List? audio,
  }) async* {
    final model = await FlutterEdgeAi.getActiveModel(
      maxTokens: 4096,
      preferredBackend: PreferredBackend.gpu,
      supportImage: images.isNotEmpty,
      supportAudio: audio != null,
    );
    final session = await model.createSession();
    try {
      final text = '$instruction\n\nSolicitação:\n$input';
      final message = audio != null
          ? Message.withAudio(text: text, audioBytes: audio, isUser: true)
          : images.isNotEmpty
          ? Message.withImages(text: text, imageBytes: images, isUser: true)
          : Message.text(text: text, isUser: true);
      await session.addQueryChunk(message);
      yield* session.getResponseAsync();
    } finally {
      await session.close();
    }
  }
}
