import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controlador nativo de janela multiplataforma (Windows, macOS, Linux).
class WindowController {
  WindowController._();

  static const _channel = MethodChannel('ai_tools/window');

  static bool get isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  /// Minimiza a janela para a barra de tarefas / dock.
  static Future<void> minimize() async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('minimize');
    } catch (_) {}
  }

  /// Alterna entre maximizado e tamanho normal.
  static Future<void> toggleMaximize() async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('maximize');
    } catch (_) {}
  }

  /// Oculta a janela e mantém o app ativo na bandeja do sistema.
  static Future<void> close() async {
    await hide();
  }

  static Future<void> hide() async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('hide');
    } catch (_) {
      await minimize();
    }
  }

  static Future<void> show() async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('show');
    } catch (_) {}
  }

  /// Encerra o app explicitamente pelo menu da bandeja.
  static Future<void> quit() async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('quit');
    } catch (_) {
      exit(0);
    }
  }

  /// Verifica se a janela está maximizada no momento.
  static Future<bool> isMaximized() async {
    if (!isDesktop) return false;
    try {
      final res = await _channel.invokeMethod<bool>('isMaximized');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Inicia o arrasto da janela pelo cursor do mouse via SO nativo.
  static Future<void> startDragging(Offset globalPosition) async {
    if (!isDesktop) return;
    try {
      await _channel.invokeMethod('startDragging', {
        'x': globalPosition.dx,
        'y': globalPosition.dy,
      });
    } catch (_) {}
  }
}
