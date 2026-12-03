import 'dart:convert';
import 'dart:typed_data';

import '../attachment.dart';
import '../local_ai.dart';
import '../media_export.dart';

class AudioEditService {
  AudioEditService({required this.ai});
  final LocalAi ai;

  Future<Uint8List> edit(Attachment audio, String request) async {
    if (!ai.installed) {
      throw StateError('Configure o modelo Gemma local antes de editar.');
    }
    await ai.ensureModelForCategory(2);
    final response = StringBuffer();
    await for (final chunk in ai.generate(
      '''Você é um editor de áudio. Execute a solicitação quando ela puder ser atendida pela normalização de volume.
Responda apenas JSON: {"normalize":boolean,"error":string|null}. Não retorne sugestões nem um plano. Se outra edição for necessária, preencha error e não solicite normalização.''',
      request,
      audio: audio.audio,
    )) {
      response.write(chunk);
    }
    final decision = _decode(response.toString());
    final error = decision['error'];
    if (error is String && error.isNotEmpty) throw StateError(error);
    if (decision['normalize'] != true) {
      throw StateError('O modelo não identificou uma normalização solicitada.');
    }
    return MediaExport.normalizeWav(audio.parts.single);
  }

  Map<String, dynamic> _decode(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw const FormatException('O modelo não retornou uma edição de áudio.');
    }
    final decoded = jsonDecode(text.substring(start, end + 1));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato de edição de áudio inválido.');
    }
    return decoded;
  }
}
