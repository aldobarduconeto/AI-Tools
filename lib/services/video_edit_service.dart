import 'dart:convert';

import '../attachment.dart';
import '../local_ai.dart';
import '../media_export.dart';

class VideoEditService {
  VideoEditService({required this.ai});

  final LocalAi ai;

  Future<bool> edit(Attachment video, String request) async {
    if (!ai.installed) {
      throw StateError('Configure o modelo Gemma local antes de editar.');
    }
    final grayscaleSupported = !Attachment.nativeExportSupported;
    await ai.ensureModelForCategory(1);
    final response = StringBuffer();
    await for (final chunk in ai.generate(
      '''Você é um editor de vídeo. Execute a solicitação por meio das operações disponíveis; não escreva sugestões, explicações ou um plano.
Responda apenas com um objeto JSON: {"startSeconds": número|null, "endSeconds": número|null, "removeAudio": boolean, "grayscale": boolean, "error": string|null}.
Operações: recortar por tempo (início e/ou fim), remover o áudio, converter para preto e branco${grayscaleSupported ? '' : ' (indisponível nesta plataforma)'}.
Use startSeconds 0 e endSeconds null quando não houver corte solicitado. Preserve o áudio e as cores por padrão. Se a solicitação pedir algo fora das operações disponíveis, preencha error com uma mensagem curta e não escolha um efeito diferente.''',
      request,
      images: video.images,
    )) {
      response.write(chunk);
    }

    final edit = _decode(response.toString());
    final message = edit['error'];
    if (message is String && message.isNotEmpty) throw StateError(message);
    final start = _number(edit['startSeconds']) ?? 0;
    final end = _number(edit['endSeconds']);
    final removeAudio = edit['removeAudio'] == true;
    final grayscale = edit['grayscale'] == true;
    if (start == 0 && end == null && !removeAudio && !grayscale) {
      throw StateError(
        'Não identifiquei uma edição executável nesta solicitação.',
      );
    }
    if (grayscale && !grayscaleSupported) {
      throw UnsupportedError(
        'A conversão para preto e branco ainda não está disponível no Android.',
      );
    }
    return MediaExport.videoClip(
      video,
      start: start,
      end: end,
      removeAudio: removeAudio,
      grayscale: grayscale,
    );
  }

  Map<String, dynamic> _decode(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw const FormatException(
        'O modelo não retornou instruções de edição válidas.',
      );
    }
    final decoded = jsonDecode(text.substring(start, end + 1));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'O modelo retornou um formato de edição inválido.',
      );
    }
    return decoded;
  }

  double? _number(Object? value) {
    if (value == null) return null;
    final parsed = value is num ? value.toDouble() : double.tryParse('$value');
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      throw const FormatException(
        'O modelo retornou um tempo de corte inválido.',
      );
    }
    return parsed;
  }
}
