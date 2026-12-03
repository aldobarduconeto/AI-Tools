import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';

/// Painel interativo para o usuário customizar e decidir
/// todos os detalhes do seu aplicativo sob medida.
class CustomAppConfigurator extends StatefulWidget {
  const CustomAppConfigurator({
    super.key,
    required this.onApply,
    this.initialText = '',
  });

  final ValueChanged<String> onApply;
  final String initialText;

  @override
  State<CustomAppConfigurator> createState() => _CustomAppConfiguratorState();
}

class _CustomAppConfiguratorState extends State<CustomAppConfigurator> {
  // Configurações selecionadas
  String platform = 'Flutter (Multiplataforma)';
  String uiStyle = 'Dark Moderno (Neon/Menta)';
  String architecture = 'Clean Architecture & SOLID';
  final selectedFeatures = <String>{
    'Autenticação (Login/Cadastro)',
    'Banco de Dados Local',
    'Consumo de API REST',
    'Tema Escuro / Claro',
  };
  final customNotes = TextEditingController();

  static const platforms = [
    'Flutter (Multiplataforma)',
    'React / Next.js (Web)',
    'Python FastAPI (Backend)',
    'Node.js / Express (Backend)',
    'Jetpack Compose (Android)',
    'SwiftUI (iOS)',
  ];

  static const styles = [
    'Dark Moderno (Neon/Menta)',
    'Minimalista & Clean',
    'Dashboard / Glassmorphism',
    'Material 3 Moderno',
  ];

  static const architectures = [
    'Clean Architecture & SOLID',
    'MVVM / Modular',
    'MVC Prático e Rápido',
  ];

  static const availableFeatures = [
    'Autenticação (Login/Cadastro)',
    'Banco de Dados Local',
    'Consumo de API REST',
    'Tema Escuro / Claro',
    'Gráficos & Estatísticas',
    'Notificações Push/Locais',
    'Modo Offline com Cache',
    'Exportação de Dados (PDF/CSV)',
    'Integração com IA / Assistente',
  ];

  void _applyPreset(String name, String presetPlatform, String presetStyle, List<String> presetFeatures, String notes) {
    setState(() {
      platform = presetPlatform;
      uiStyle = presetStyle;
      selectedFeatures
        ..clear()
        ..addAll(presetFeatures);
      customNotes.text = notes;
    });
    _generatePrompt();
  }

  void _generatePrompt() {
    final buffer = StringBuffer();
    buffer.writeln('=== ESPECIFICAÇÃO DE APLICATIVO CUSTOMIZADO ===');
    buffer.writeln('• Plataforma / Stack: $platform');
    buffer.writeln('• Estilo Visual: $uiStyle');
    buffer.writeln('• Arquitetura & Padrões: $architecture');
    buffer.writeln('• Funcionalidades Essenciais:');
    for (final feat in selectedFeatures) {
      buffer.writeln('  - $feat');
    }
    if (customNotes.text.trim().isNotEmpty) {
      buffer.writeln('• Detalhes e Regras Específicas do Usuário:');
      buffer.writeln('  ${customNotes.text.trim()}');
    }
    buffer.writeln();
    buffer.writeln('SOLICITAÇÃO:');
    buffer.writeln(
      'Crie a arquitetura completa do projeto, estrutura de pastas e o código funcional '
      'com componentes principais, modelos de dados e telas prontas para execução conforme esta especificação.',
    );

    widget.onApply(buffer.toString());
  }

  @override
  void dispose() {
    customNotes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        side: BorderSide(color: AppTheme.codeAccent.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.codeAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: AppTheme.codeAccent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Personalizador de Aplicativo Sob Medida',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Decida as tecnologias, estilo e regras exatas que deseja no seu app.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // Presets Rápidos
            const Text(
              'Modelos Prontos de Inspiração (Opcional):',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildPresetChip(
                  label: 'Finanças & Gastos',
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => _applyPreset(
                    'Finanças & Gastos',
                    'Flutter (Multiplataforma)',
                    'Dark Moderno (Neon/Menta)',
                    [
                      'Autenticação (Login/Cadastro)',
                      'Banco de Dados Local',
                      'Gráficos & Estatísticas',
                      'Tema Escuro / Claro',
                    ],
                    'App de gestão financeira com metas mensais, categorização de despesas e alertas.',
                  ),
                ),
                _buildPresetChip(
                  label: 'Tarefas & Kanban',
                  icon: Icons.checklist_rtl_rounded,
                  onTap: () => _applyPreset(
                    'Tarefas & Kanban',
                    'React / Next.js (Web)',
                    'Minimalista & Clean',
                    [
                      'Autenticação (Login/Cadastro)',
                      'Consumo de API REST',
                      'Modo Offline com Cache',
                    ],
                    'Quadro Kanban com colunas arrastáveis (A Fazer, Em Andamento, Concluído) e etiquetas.',
                  ),
                ),
                _buildPresetChip(
                  label: 'Dashboard & Métricas',
                  icon: Icons.insights_rounded,
                  onTap: () => _applyPreset(
                    'Dashboard & Métricas',
                    'Flutter (Multiplataforma)',
                    'Dashboard / Glassmorphism',
                    [
                      'Consumo de API REST',
                      'Gráficos & Estatísticas',
                      'Exportação de Dados (PDF/CSV)',
                    ],
                    'Painel analítico com KPIs em tempo real, filtros por data e exportação de relatórios.',
                  ),
                ),
                _buildPresetChip(
                  label: 'API & Microserviço',
                  icon: Icons.dns_outlined,
                  onTap: () => _applyPreset(
                    'API & Microserviço',
                    'Python FastAPI (Backend)',
                    'Minimalista & Clean',
                    [
                      'Autenticação (Login/Cadastro)',
                      'Banco de Dados Local',
                      'Consumo de API REST',
                    ],
                    'API RESTful com autenticação JWT, documentação Swagger automática e CRUD completo.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Plataforma / Stack
            const Text(
              '1. Escolha a Plataforma / Stack:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in platforms)
                  ChoiceChip(
                    label: Text(p),
                    selected: platform == p,
                    onSelected: (val) {
                      if (val) {
                        setState(() => platform = p);
                        _generatePrompt();
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 2. Estilo Visual
            const Text(
              '2. Escolha o Estilo & Design:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in styles)
                  ChoiceChip(
                    label: Text(s),
                    selected: uiStyle == s,
                    onSelected: (val) {
                      if (val) {
                        setState(() => uiStyle = s);
                        _generatePrompt();
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 3. Funcionalidades
            const Text(
              '3. Selecione os Recursos Desejados (Multi-seleção):',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final feat in availableFeatures)
                  FilterChip(
                    label: Text(feat),
                    selected: selectedFeatures.contains(feat),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          selectedFeatures.add(feat);
                        } else {
                          selectedFeatures.remove(feat);
                        }
                      });
                      _generatePrompt();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 4. Arquitetura
            const Text(
              '4. Padrão de Arquitetura:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in architectures)
                  ChoiceChip(
                    label: Text(a),
                    selected: architecture == a,
                    onSelected: (val) {
                      if (val) {
                        setState(() => architecture = a);
                        _generatePrompt();
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 5. Descrição personalizada
            const Text(
              '5. Detalhes ou regras específicas da sua ideia (Opcional):',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: customNotes,
              maxLines: 2,
              onChanged: (_) => _generatePrompt(),
              decoration: const InputDecoration(
                hintText: 'Ex: Deve ter tela inicial de boas-vindas, persistência offline e cálculo automático.',
              ),
            ),
            const SizedBox(height: 14),

            // Botão de aplicar
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.codeAccent,
                  foregroundColor: Colors.black,
                ),
                onPressed: _generatePrompt,
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: const Text('Atualizar Pedido do App'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetChip({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppTheme.codeAccent),
      label: Text(label),
      onPressed: onTap,
    );
  }
}
