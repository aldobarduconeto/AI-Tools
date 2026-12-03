import 'dart:convert';
import 'dart:typed_data';

import '../attachment.dart';
import '../local_ai.dart';
import '../media_export.dart';

class ImageEditService {
  ImageEditService({required this.ai});
  final LocalAi ai;

  Future<Uint8List> edit(Attachment image, String request) async {
    if (!ai.installed) {
      throw StateError('Configure o modelo Gemma local antes de editar.');
    }
    await ai.ensureModelForCategory(1);
    final response = StringBuffer();
    await for (final chunk in ai.generate(
      '''Você é um editor de imagem. Aplique a solicitação usando uma operação disponível; não descreva nem planeje.
Responda só JSON: {"operation":"grayscale|brighten|darken|contrast|saturate","error":string|null}.
Escolha exatamente uma operação. Se a solicitação não puder ser atendida por essas operações, preencha error e não escolha um efeito diferente.''',
      request,
      images: image.images,
    )) {
      response.write(chunk);
    }
    final decision = _decode(response.toString());
    final error = decision['error'];
    if (error is String && error.isNotEmpty) throw StateError(error);
    final operation = decision['operation'];
    if (operation is! String || operation.isEmpty) {
      throw const FormatException(
        'O modelo não escolheu uma edição de imagem.',
      );
    }
    return MediaExport.adjustImage(image.parts.single, operation);
  }

  Map<String, dynamic> _decode(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw const FormatException(
        'O modelo não retornou uma edição executável.',
      );
    }
    final decoded = jsonDecode(text.substring(start, end + 1));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato de edição de imagem inválido.');
    }
    return decoded;
  }
}
