import 'package:material_ui/material_ui.dart';

import '../attachment.dart';

enum ModelAction { download, link, remove }

enum Tool {
  chat(
    'Assistente',
    'Pergunte, explore e organize ideias.',
    Icons.forum_outlined,
    'Responda à solicitação com clareza, em português quando adequado.',
  ),
  write(
    'Gerar texto',
    'Crie textos a partir de uma ideia.',
    Icons.draw_outlined,
    'Escreva um texto pronto para uso no formato, idioma e tom solicitados.',
  ),
  summary(
    'Resumo',
    'Extraia os pontos principais de um texto.',
    Icons.subject_rounded,
    'Resuma o texto preservando os fatos. Destaque os pontos principais.',
  ),
  translate(
    'Tradução',
    'Traduza preservando o sentido e o tom.',
    Icons.translate_rounded,
    'Traduza para o idioma indicado. Se não houver indicação, use português do Brasil. Retorne a tradução.',
  ),
  revise(
    'Editar texto',
    'Melhore clareza, gramática e estilo.',
    Icons.spellcheck_rounded,
    'Revise gramática, clareza e fluidez. Preserve o sentido e o idioma. Retorne o texto revisado.',
  ),
  verifyText(
    'Verificar texto',
    'Confira clareza, gramática e coerência.',
    Icons.fact_check_outlined,
    'Revise gramática, clareza e coerência. Cite os trechos problemáticos e sugira correções. Identifique alegações que precisam de fontes externas.',
  ),
  mediaGenerate(
    'Gerar imagem ou vídeo',
    'Gere uma arte tipográfica PNG e um vídeo MP4 com a arte.',
    Icons.movie_creation_outlined,
    'Crie um título curto e uma frase curta para a arte visual. Responda somente com o conteúdo final, sem introdução, prompts ou plano. O aplicativo renderiza e salva uma arte tipográfica PNG e pode gerar um MP4 com essa arte.',
  ),
  imageEdit(
    'Editar imagem',
    'Aplique uma edição real e salve uma nova imagem.',
    Icons.tune_rounded,
    'Interprete a solicitação e escolha uma operação de edição compatível para aplicá-la à imagem anexada.',
  ),
  videoEdit(
    'Editar vídeo',
    'Recorte um trecho e exporte um novo arquivo MP4.',
    Icons.video_settings_rounded,
    'Interprete o pedido de edição e aplique ao vídeo operações compatíveis de corte, remoção do áudio ou conversão para preto e branco.',
  ),
  imageVerify(
    'Verificar imagem',
    'Analise conteúdo, legibilidade e detalhes visíveis.',
    Icons.image_search_rounded,
    'Descreva o que está visível e avalie os critérios solicitados. Separe observação de inferência. Não certifique autenticidade.',
  ),
  videoVerify(
    'Verificar vídeo',
    'Inspecione até três quadros do vídeo.',
    Icons.video_camera_back_outlined,
    'Analise os quadros em ordem e relate problemas visuais observáveis. Explique que a avaliação cobre apenas os quadros amostrados.',
  ),
  audioGenerate(
    'Gerar áudio',
    'Crie uma narração MP3 local a partir do seu pedido.',
    Icons.mic_none_rounded,
    'Escreva um roteiro de áudio pronto para narrar, com pausas e tom quando solicitados.',
  ),
  audioEdit(
    'Editar áudio',
    'Normalize a gravação conforme o pedido e salve um novo MP3.',
    Icons.graphic_eq_rounded,
    'Interprete o pedido e aplique a normalização de volume ao áudio quando solicitada.',
  ),
  audioVerify(
    'Verificar áudio',
    'Analise a gravação ou solicite uma transcrição.',
    Icons.hearing_rounded,
    'Analise inteligibilidade e ruídos perceptíveis. Se solicitado, transcreva e marque trechos incertos.',
  ),
  ideas(
    'Brainstorm',
    'Explore ideias e compare caminhos.',
    Icons.lightbulb_outline_rounded,
    'Gere ideias variadas e concretas. Agrupe por abordagem e dê um primeiro passo para cada ideia.',
  ),
  extract(
    'Extrair informações',
    'Organize nomes, datas e ações de um texto.',
    Icons.data_object_rounded,
    'Extraia os dados solicitados em tópicos ou tabela. Use somente informações explícitas no texto.',
  ),
  captions(
    'Legendas e descrição',
    'Crie legendas ou texto alternativo para imagens.',
    Icons.closed_caption_outlined,
    'Descreva os elementos visíveis. Crie texto alternativo acessível ou uma legenda conforme o pedido. Evite inferências desnecessárias.',
  ),
  customApp(
    'Criar App Sob Medida',
    'Personalize stack, visual, telas e regras para gerar seu aplicativo.',
    Icons.dashboard_customize_rounded,
    'Você é um arquiteto e engenheiro de software sênior. Projete a arquitetura, estrutura de arquivos, componentes e código de produção para o aplicativo solicitado, seguindo todas as tecnologias, diretrizes de design e regras especificadas.',
  ),
  code(
    'Gerar componente',
    'Crie componentes de UI, telas e funções utilitárias.',
    Icons.code_rounded,
    'Gere código limpo, modular e pronto para uso na linguagem solicitada, com boas práticas e comentários explicativos.',
  ),
  codeRefactor(
    'Refatorar código',
    'Melhore legibilidade, padrões limpos e performance.',
    Icons.auto_fix_high_rounded,
    'Refatore o código aplicando Clean Code, SOLID e padrões modernos. Explique sucintamente o que foi otimizado.',
  ),
  codeExplain(
    'Explicar & Documentar',
    'Entenda lógicas complexas e gere documentação técnica.',
    Icons.menu_book_rounded,
    'Explique detalhadamente o funcionamento do código, fluxo de dados e gere documentação no formato padrão da linguagem.',
  ),
  codeDebug(
    'Corrigir bugs',
    'Identifique falhas e receba a solução corrigida.',
    Icons.bug_report_outlined,
    'Analise o erro ou comportamento inesperado, aponte a causa raiz e forneça o código corrigido com explicação.',
  ),
  codeTests(
    'Gerar testes',
    'Crie testes unitários e cenários de borda.',
    Icons.checklist_rounded,
    'Escreva testes unitários completos com mocks, asserções claras e testes para casos de sucesso e de erro.',
  ),
  codeConvert(
    'Converter linguagem',
    'Migre código entre diferentes linguagens de programação.',
    Icons.transform_rounded,
    'Converta o código para a linguagem solicitada preservando a lógica e usando as convenções e bibliotecas idiomáticas da linguagem de destino.',
  );

  const Tool(this.title, this.description, this.icon, this.instruction);

  final String title;
  final String description;
  final String instruction;
  final IconData icon;

  /// 0 = Texto & Ideias, 1 = Mídia & Vídeo, 2 = Áudio & Som, 3 = Código & Dev
  int get category => switch (this) {
    mediaGenerate ||
    imageEdit ||
    videoEdit ||
    imageVerify ||
    videoVerify ||
    captions => 1,
    audioGenerate || audioEdit || audioVerify => 2,
    customApp ||
    code ||
    codeRefactor ||
    codeExplain ||
    codeDebug ||
    codeTests ||
    codeConvert => 3,
    _ => 0,
  };

  String get cardTitle => switch (this) {
    imageEdit => 'Editar imagem',
    videoEdit => 'Editar vídeo',
    _ => title,
  };

  String get cardDescription => switch (this) {
    imageEdit => 'Aplique efeitos de cor na imagem.',
    videoEdit => 'Edite o vídeo com a solicitação do usuário.',
    imageVerify => 'Confira detalhes visíveis.',
    customApp => 'Defina stack, design e regras personalizadas.',
    code => 'Crie interfaces e funções prontas para rodar.',
    codeRefactor => 'Melhore legibilidade e padrões de código.',
    codeExplain => 'Entenda lógicas e gere documentação.',
    codeDebug => 'Identifique falhas e receba correções.',
    codeTests => 'Crie testes unitários e casos de borda.',
    codeConvert => 'Migre código entre diferentes linguagens.',
    _ => description,
  };

  AttachmentKind? get attachmentKind => switch (this) {
    imageEdit || imageVerify || captions => AttachmentKind.image,
    videoEdit || videoVerify => AttachmentKind.video,
    audioEdit || audioVerify => AttachmentKind.audio,
    _ => null,
  };

  String get promptSample => switch (this) {
    Tool.write =>
      'Escreva um e-mail curto convidando a equipe para uma sessão de ideias.',
    Tool.revise => 'Deixe esta frase mais clara: A gente vai ver isso mais pra frente quando puder.',
    Tool.summary => 'Resuma em dois tópicos: O projeto terminou na sexta. A equipe vai revisar os resultados na segunda.',
    Tool.translate =>
      'Traduza para o inglês: Vamos conversar amanhã sobre os próximos passos.',
    Tool.verifyText => 'Verifique gramática e coerência: As equipe foram entregar o relatório ontem, mas terminarão hoje.',
    Tool.customApp => 'Aplicativo: Finanças Pessoais. Stack: Flutter/Dart. Visual: Dark Theme moderno. Recursos: Gestão de transações, gráficos de despesas por categoria e persistência local SQLite.',
    Tool.code => 'Crie um widget de card de estatística moderno em Flutter com indicador de progresso e gradiente sutil.',
    Tool.codeRefactor => 'Refatore esta função para torná-la mais legível e eficiente, tratando possíveis exceções e casos nulos.',
    Tool.codeExplain => 'Explique como este algoritmo funciona passo a passo e adicione docstrings completas.',
    Tool.codeDebug => 'Encontre o bug neste trecho que causa loop infinito ou estouro de memória e forneça a correção.',
    Tool.codeTests => 'Escreva testes unitários para a classe de autenticação cobrindo login bem-sucedido, senha inválida e timeout de rede.',
    Tool.codeConvert => 'Converta esta função escrita em Python para TypeScript com tipagem estrita.',
    Tool.ideas => 'Sugira cinco temas para uma oficina de criatividade com poucos recursos.',
    Tool.extract => 'Extraia data e responsável: Ana apresenta o plano no dia 12 de novembro.',
    Tool.mediaGenerate => 'Crie um roteiro visual curto sobre um café de bairro em uma manhã chuvosa.',
    Tool.audioGenerate =>
      'Escreva uma locução de abertura para um podcast de ciência.',
    _ => 'Explique como dividir um projeto grande em etapas.',
  };
}

typedef Entry = ({Tool tool, String input, String output});

class ModelProfile {
  const ModelProfile({
    required this.id,
    required this.name,
    this.path,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final String? path;
  final bool isBuiltIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'isBuiltIn': isBuiltIn,
  };

  factory ModelProfile.fromJson(Map<String, dynamic> json) => ModelProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    path: json['path'] as String?,
    isBuiltIn: json['isBuiltIn'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ModelProfile &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

enum ToolCategory {
  text(0, 'Texto & Ideias', Icons.text_fields_rounded),
  media(1, 'Mídia & Visão', Icons.image_outlined),
  audio(2, 'Áudio & Som', Icons.graphic_eq_rounded),
  code(3, 'Código & Dev', Icons.code_rounded),
  chat(4, 'Chat & Assistente', Icons.chat_bubble_outline_rounded);

  const ToolCategory(this.id, this.title, this.icon);
  final int id;
  final String title;
  final IconData icon;

  static ToolCategory fromId(int id) => switch (id) {
    1 => ToolCategory.media,
    2 => ToolCategory.audio,
    3 => ToolCategory.code,
    4 => ToolCategory.chat,
    _ => ToolCategory.text,
  };
}
