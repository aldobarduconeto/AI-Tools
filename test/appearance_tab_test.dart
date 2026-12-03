import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_tools/main.dart';
import 'package:ai_tools/local_ai.dart';
import 'package:ai_tools/theme/app_theme.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class TestLocalAi extends LocalAi {
  @override
  Future<void> initialize() async {}

  @override
  bool get installed => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    AppTheme.setAccentColor(AppTheme.defaultPrimary);
  });

  tearDown(() {
    AppTheme.setAccentColor(AppTheme.defaultPrimary);
  });

  testWidgets('Settings appearance tab displays and allows selecting accent color', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(AiTools(localAi: TestLocalAi()));
    await tester.pumpAndSettle();

    // If welcome is shown, dismiss it
    final welcomeBtn = find.text('Começar a usar');
    if (welcomeBtn.evaluate().isNotEmpty) {
      await tester.tap(welcomeBtn);
      await tester.pumpAndSettle();
    }

    // Navigate to Configurações (button with tooltip 'Configurações')
    final settingsBtn = find.byTooltip('Configurações').first;
    expect(settingsBtn, findsOneWidget);
    await tester.tap(settingsBtn);
    await tester.pumpAndSettle();

    // Check that settings tabs exist: Geral, Aparência, Modelos
    expect(find.text('Geral'), findsOneWidget);
    expect(find.text('Aparência'), findsOneWidget);
    expect(find.text('Modelos'), findsOneWidget);

    // Tap on 'Aparência' tab
    await tester.tap(find.text('Aparência'));
    await tester.pumpAndSettle();

    // Verify Appearance tab content
    expect(find.text('Cor de Destaque'), findsOneWidget);
    expect(find.text('Demonstração em Tempo Real'), findsOneWidget);
    expect(find.text('Menta Neon (Padrão)'), findsOneWidget);
    expect(find.text('Ciano Elétrico'), findsOneWidget);
    expect(find.text('Cor personalizada (Hex)'), findsOneWidget);
    expect(find.text('Restaurar cor padrão'), findsOneWidget);

    // Select Ciano Elétrico
    await tester.tap(find.text('Ciano Elétrico'));
    await tester.pumpAndSettle();

    // Verify accent color was updated to Ciano Elétrico
    expect(AppTheme.primary, const Color(0xFF00E5FF));

    // Verify notice was shown
    expect(
      find.text('Cor de destaque alterada para "Ciano Elétrico".'),
      findsOneWidget,
    );

    // Test restoring default accent color
    await tester.tap(find.text('Restaurar cor padrão'));
    await tester.pumpAndSettle();
    expect(AppTheme.primary, AppTheme.defaultPrimary);
  });
}
