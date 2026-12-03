# AI Tools — Suíte Multimodal de Inteligência Artificial Local

O **AI Tools** é um aplicativo multiplataforma de alta performance desenvolvido em **Flutter**, projetado para executar modelos de linguagem e visão generativa com **inferência 100% on-device (local)** por meio do **Flutter Edge AI** e da biblioteca **LiteRT-LM** (Google LiteRT), utilizando por padrão o modelo **Gemma 4 E2B**.

O foco primário do projeto é garantir **privacidade total e soberania de dados**: nenhuma informação, conversa, documento ou arquivo de mídia é transmitido para servidores remotos na nuvem. Toda a extração multimodal, análise contextual e geração ocorrem diretamente no hardware do dispositivo do usuário.

---

## Sumário

- [Visão Geral e Diferenciais](#visão-geral-e-diferenciais)
- [Capturas de Tela](#capturas-de-tela)
- [Funcionalidades Principais](#funcionalidades-principais)
- [Catálogo de Ferramentas](#catálogo-de-ferramentas)
- [Entradas Multimodais e Documentos](#entradas-multimodais-e-documentos)
- [Motor de IA e Gerenciamento de Modelos](#motor-de-ia-e-gerenciamento-de-modelos)
- [Pipeline de Exportação e Mídia](#pipeline-de-exportação-e-mídia)
- [Arquitetura e Estrutura do Código](#arquitetura-e-estrutura-do-código)
- [Compatibilidade por Plataforma](#compatibilidade-por-plataforma)
- [Pré-requisitos e Dependências de Sistema](#pré-requisitos-e-dependências-de-sistema)
- [Como Executar e Compilar](#como-executar-e-compilar)
- [Preferências e Configurações](#preferências-e-configurações)
- [CI/CD e GitHub Releases](#cicd-e-github-releases)
- [Licença](#licença)

---

## Visão Geral e Diferenciais

- 🔒 **Zero Telemetria / 100% Offline**: As consultas aos modelos de IA, documentos anexados e arquivos multimídia não saem do dispositivo.
- ⚡ **Aceleração por Hardware**: Suporte a execução em GPU/NPU via motor de inferência LiteRT-LM.
- 🧩 **Multimodalidade Completa**: Capacidade de processar texto, imagens, múltiplos quadros de vídeo e áudio PCM em uma única interface unificada.
- 🔀 **Gestão Multi-Modelo e Roteamento por Categoria**: Cadastre múltiplos modelos `.litertlm`, `.bin` ou `.task` e atribua modelos específicos para cada frente de trabalho (Texto, Mídia, Áudio ou Chat).
- 🔍 **Detecção Automática no Disco**: Varredura inteligente de modelos de IA já baixados nas pastas do usuário (Downloads, Documents, cache e diretórios de sistema).
- 🎨 **Design System Moderno**: Interface construída com tema escuro refinado (Dark Mode), paleta com acentos direcionais por categoria, cards ergonômicos e suporte responsivo (telas móveis e desktop widescreen).
- 📦 **Exportações Nativas**: Gerador de cartaz animado em vídeo MP4, conversor de áudio MP3 de taxa variável, cortador de vídeo e sintetizador de voz (TTS).

---

## Capturas de Tela

Capturas reais da interface gráfica do AI Tools em execução no ambiente desktop (Windows):

### Boas-vindas e Configuração Inicial
Orientação simplificada sobre a operação offline, funcionamento dos anexos locais e download inicial dos pesos do Gemma:

![Tela de boas-vindas com orientações sobre arquivos e download do Gemma](docs/screenshots/boas-vindas.jpg)

### Chat Local Multimodal
Conversação interativa com campo para inserção de texto, seletor de anexos universais (documentos, fotos, vídeos e gravações) e status do modelo em tempo real:

![Chat local com campo de mensagem, botão de anexo e acesso à configuração do modelo](docs/screenshots/chat-local.jpg)

---

## Funcionalidades Principais

### 1. Assistente de Chat Local
- Conversação aberta e contínua com streaming de respostas token a token.
- Memória de contexto configurável (de 0 até 5 turnos prévios mantidos com resumo para otimização de janela de contexto).
- Suporte a anexar imagens, áudios, vídeos e documentos simultaneamente ao prompt de diálogo.

### 2. Modo Estúdio (Studio Mode)
- Ativação de diretrizes de alta profundidade analítica.
- Força o modelo a realizar checagens cruzadas, verificação de consistência, estruturação detalhada e justificativa lógica das respostas.

### 3. Favoritos e Histórico Persistente
- Sistema de marcação rápida de ferramentas prediletas diretamente nos cards do catálogo.
- Histórico completo de execuções com persistência local criptograficamente segura via `SharedPreferences`, com busca e cópia facilitada.

### 4. Agentes com ferramentas MCP
- Cadastre servidores locais por `stdio` no desktop ou servidores remotos por Streamable HTTP; também é possível importar configurações conhecidas do Claude Desktop, Cursor, VS Code, Claude Code, Gemini CLI, Windsurf, Cline, Roo Code e Zed.
- Configure argumentos, pasta de trabalho, variáveis de ambiente e cabeçalhos HTTP. Teste cada conexão para conferir as ferramentas anunciadas antes de associar o servidor a um agente.
- Selecione servidores por agente. O modelo local recebe nomes, descrições e esquemas das ferramentas, pode encadear até seis chamadas MCP e usa os resultados para concluir a tarefa.
- A varredura importa definições de arquivos de configuração conhecidos; ela não localiza pacotes MCP sem configuração nem inicia comandos. Servidores só são executados quando testados ou usados por agentes. HTTP aceita cabeçalhos configurados manualmente; o fluxo interativo OAuth não está implementado.

### Edição de vídeo
- A ferramenta **Editar vídeo** exporta o intervalo definido pelo usuário como um novo MP4, preservando o arquivo original e o áudio por padrão.
- O usuário pode remover o áudio na exportação. No Android, o corte inicial avança até o próximo keyframe do vídeo.

---

## Catálogo de Ferramentas

O aplicativo organiza 18 ferramentas especializadas em quatro grandes categorias de atuação:

### 📝 Categoria 0: Texto & Ideias (`text`)
Acento visual: **Verde Menta (`#2EE59D`)**

| Ferramenta | Identificador | Função |
| :--- | :--- | :--- |
| **Assistente** | `Tool.chat` | Conversa flexível para organizar ideias, tirar dúvidas e estruturar pensamentos. |
| **Gerar texto** | `Tool.write` | Redação de e-mails, relatórios, comunicados e artigos com tom sob medida. |
| **Resumo** | `Tool.summary` | Condensação de textos longos preservando pontos factuais e conclusões. |
| **Tradução** | `Tool.translate` | Tradução preservando contexto semântico e expressões idiomáticas naturais. |
| **Editar texto** | `Tool.revise` | Revisão gramatical, clareza, concisão e aprimoramento de estilo. |
| **Verificar texto** | `Tool.verifyText` | Análise crítica de coerência, argumentos fracos e verificação de alegações. |
| **Brainstorm** | `Tool.ideas` | Geração de ideias divergentes categorizadas com primeiros passos de ação. |
| **Extrair informações** | `Tool.extract` | Conversão de dados desestruturados em tópicos ou tabelas formatadas. |
| **Código** | `Tool.code` | Geração, refatoração, documentação e depuração de código em diversas linguagens. |

### 🎬 Categoria 1: Mídia & Visão (`media`)
Acento visual: **Lavanda Vibrante (`#9381FF`)**

| Ferramenta | Identificador | Entrada Aceita | Função |
| :--- | :--- | :--- | :--- |
| **Criar conceito visual** | `Tool.mediaGenerate` | Texto | Criação de prompts descritivos para geradores de imagem e roteiros de vídeo cena a cena. |
| **Planejar edição de imagem** | `Tool.imageEdit` | Imagem (JPG/PNG/WEBP) | Análise da imagem anexada e proposição de ajustes concretos de cor, corte e iluminação. |
| **Planejar edição de vídeo** | `Tool.videoEdit` | Vídeo (MP4/MKV/MOV) | Amostragem de quadros do vídeo para sugerir montagem, ritmo e cortes visuais. |
| **Verificar imagem** | `Tool.imageVerify` | Imagem | Inspeção técnica de legibilidade de texto, ruídos e elementos composicionais. |
| **Verificar vídeo** | `Tool.videoVerify` | Vídeo | Avaliação de até três quadros amostrados para identificar anomalias e consistência visual. |
| **Legendas e descrição** | `Tool.captions` | Imagem | Geração de descrições acessíveis de texto alternativo (alt-text) e legendas para redes. |

### 🎙️ Categoria 2: Áudio & Som (`audio`)
Acento visual: **Âmbar Quente (`#FFB066`)**

| Ferramenta | Identificador | Entrada Aceita | Função |
| :--- | :--- | :--- | :--- |
| **Criar roteiro de áudio** | `Tool.audioGenerate` | Texto | Roteirização de locuções, spots publicitários e podcasts com marcações de entonação. |
| **Planejar edição de áudio** | `Tool.audioEdit` | Áudio (WAV/MP3/M4A) | Análise de inteligibilidade do clipe e sugestões de corte, equalização e ritmo. |
| **Verificar áudio** | `Tool.audioVerify` | Áudio | Avaliação de ruídos de fundo, clareza acústica e transcrição textual de trechos. |

---

## Entradas Multimodais e Documentos

O módulo `lib/attachment.dart` implementa processamento prévio robusto para alimentar o modelo de IA com total compatibilidade:

```mermaid
flowchart LR
    A[Arquivo do Usuário] --> B{Tipo de Mídia}
    B -->|Imagem| C[Redimensionamento para max 768px PNG]
    B -->|Vídeo| D[Extração de Quadros Nativos até 768x768]
    B -->|Áudio| E[Decodificação para WAV PCM 16kHz Mono]
    B -->|Documento| F[Extração de Texto JSON até 6.000 chars]
    C --> G[Flutter Edge AI / LiteRT-LM]
    D --> G
    E --> G
    F --> G
```

- **Imagens**: Suporta formatos JPG, JPEG, PNG, WEBP, BMP e GIF. As imagens passam por redimensionamento proporcional para no máximo 768 pixels na maior dimensão, reduzindo consumo de memória sem perda de acurácia visual.
- **Vídeos**: Suporta MP4, MOV, M4V, WEBM, MKV e AVI. O leitor extrai nativamente miniaturas de quadros representativos via `fc_native_video_thumbnail`.
- **Áudio**: Suporta WAV, MP3, M4A, AAC e FLAC. O áudio é decodificado e validado para o padrão exigido pelo modelo: **WAV PCM de 16 bits, canal mono a 16.000 Hz**, respeitando o limite de até 30 segundos (960.000 amostras).
- **Documentos**:
  - Formatos: TXT, Markdown (`.md`), CSV, TSV, JSON e documentos do Microsoft Word (`.docx`).
  - Arquivos `.docx` têm seu conteúdo textual extraído diretamente via descompactação do contêiner ZIP interno e parsing da árvore XML (`word/document.xml`).
  - Limite de arquivo de até 8 MiB, com truncamento inteligente em até 6.000 caracteres estruturados em JSON para não exceder o limite de tokens.

---

## Motor de IA e Gerenciamento de Modelos

O subsistema `lib/local_ai.dart` gerencia o ciclo de vida completo da inteligência artificial:

### Especificações do Modelo Padrão
- **Família**: Gemma 4 E2B (`gemma-4-E2B-it.litertlm`).
- **Engine**: LiteRT-LM Engine (`flutter_edge_ai_litertlm`).
- **Tamanho dos Pesos**: ~2,6 GB.
- **Janela de Tokens**: até 4.096 tokens com backend preferencial em GPU.
- **Repositório Oficial**: Distribuição oficial no Hugging Face pela comunidade LiteRT.

### Perfis e Roteamento Especializado
1. **Cadastro Múltiplo**: Permite registrar vários perfis de modelos locais nomeados individualmente.
2. **Atribuição por Categoria**: O usuário pode determinar que um modelo específico (ex: finetunado para código ou especializado em síntese visual) atenda a categoria *Texto*, enquanto outro modelo atenda *Mídia*, *Áudio* ou o *Chat*.
3. **Escaneamento Automático**: O botão de varredura busca recursivamente arquivos `.litertlm`, `.bin` e `.task` no diretório do usuário, Downloads, Documentos, `.cache` e pastas de aplicação (`LOCALAPPDATA`).

---

## Pipeline de Exportação e Mídia

O AI Tools não apenas analisa, mas também sintetiza e exporta mídias finalizadas por meio de `lib/media_export.dart` e `lib/desktop_media.dart`:

| Recurso | Plataformas Desktop (Windows / Mac / Linux) | Plataformas Móveis (Android / iOS) |
| :--- | :--- | :--- |
| **Cartaz em Vídeo (MP4)** | Loop da imagem estática via pipeline FFmpeg (`libx264`, `yuv420p`, 15 fps) com duração personalizada. | Pipeline nativo Android via MethodChannel / renderização iOS. |
| **Corte de Vídeo (MP4)** | Recorte rápido por timestamp sem recompressão destrutiva via FFmpeg (`-t`). | Recorte acelerado por hardware nativo no SO móvel. |
| **Áudio MP3** | Codificação MP3 via `libmp3lame` com taxas selecionáveis de 64, 96, 128 ou 160 kbps. | Codificação integrada via `flutter_lame` (iOS) e canal nativo Android. |
| **Narração Text-to-Speech (TTS)** | - **Windows**: `System.Speech.Synthesis` via PowerShell integrado.<br>- **macOS**: utilitário nativo `/usr/bin/say`.<br>- **Linux**: sintetizador `espeak-ng`. | APIs de acessibilidade e fala do sistema operacional móvel. |
| **Imagens (PNG / JPG)** | Exportação direta do canvas ou conversão via pacote `image` com compressão a 92% de qualidade. | Exportação direta para armazenamento e galeria de fotos. |

---

## Arquitetura e Estrutura do Código

Os recursos do aplicativo são organizados em serviços locais, sem depender de um backend remoto:

- `LocalAi` inicializa os modelos LiteRT-LM, gerencia perfis e transmite respostas locais.
- `AppSettingsService` persiste preferências, tela inicial e ferramentas favoritas.
- `HistoryService` guarda até 50 resultados e ignora entradas danificadas sem perder o restante do histórico.
- `AgentExecutionService` executa tarefas com o modelo local e coordena chamadas às ferramentas MCP selecionadas.
- `AgentScheduler` e `AgentRepository` cuidam do agendamento e persistência de agentes/tarefas.
- `McpClient` importa configurações conhecidas e conversa com servidores MCP por `stdio` e Streamable HTTP, com descoberta de protocolo moderno e fallback para o handshake legado.
- `Attachment`, `MediaExport` e `desktop_media.dart` tratam leitura, conversão e exportação de arquivos.
- `DesktopStartup` e `WindowController` integram inicialização e controles de janela quando disponíveis.

```
AI-Tools/
├── .github/workflows/
│   └── flutter_build.yml          # Pipeline de CI/CD para compilação multi-SO e releases
├── assets/
│   └── branding/app_icon.png      # Ícone oficial em alta resolução da aplicação
├── docs/
│   └── screenshots/               # Imagens de demonstração para a documentação
├── lib/
│   ├── services/
│   │   ├── agent_execution_service.dart # Execução local de agentes e ferramentas MCP
│   │   ├── app_settings_service.dart    # Preferências e favoritos
│   │   └── history_service.dart         # Histórico local de resultados
│   ├── models/
│   │   └── tool_definitions.dart  # Enums Tool, ToolCategory, ModelProfile e ModelAction
│   ├── theme/
│   │   └── app_theme.dart         # Design System, cores escuras, tokens e estilos globais
│   ├── widgets/
│   │   ├── attachment_preview.dart# Componente visual para prévia e remoção de anexos
│   │   ├── chat_bubble.dart       # Balões de conversa do chat com cópia e markdown
│   │   └── tool_card.dart         # Cards do catálogo com status de favorito e tags
│   ├── attachment.dart            # Ingestão, validação e conversão de anexos multimodais
│   ├── desktop_media.dart         # Integração com FFmpeg e TTS para Windows, macOS e Linux
│   ├── local_ai.dart              # Lifecycle do LiteRT-LM, escaneamento e inferência
│   ├── main.dart                  # Interface do Workspace, roteamento de telas e estado
│   ├── media_export.dart          # Fachada unificada de exportação de áudio, vídeo e imagem
│   ├── studio_hero.dart           # Banners ornamentais com geometria algorítmica
│   └── wav.dart                   # Decodificador de baixo nível de chunks WAV PCM e união
├── pubspec.yaml                   # Declaração de dependências e metadados Flutter
└── README.md                      # Documentação completa do projeto
```

---

## Compatibilidade por Plataforma

| Plataforma | Suporte ao Modelo Local | Modos de Inferência | Exportação de Mídia |
| :--- | :---: | :--- | :--- |
| **Windows** (x64) | ✅ | Texto, Imagens, Quadros de Vídeo e Áudio | PNG, JPG, MP3 e MP4 (requer FFmpeg no PATH) |
| **Linux** (amd64) | ✅ | Texto, Imagens, Quadros de Vídeo e Áudio | PNG, JPG, MP3 e MP4 (FFmpeg e eSpeak NG) |
| **macOS** (Apple Silicon / Intel) | ✅ (macOS 14+) | Texto, Imagens, Quadros de Vídeo e Áudio | PNG, JPG, MP3 e MP4 (FFmpeg e say nativo) |
| **Android** (ARM64) | ✅ (Android 11+) | Texto, Imagens, Quadros de Vídeo e Áudio | PNG, JPG, MP3 e MP4 (APIs nativas) |
| **iOS** (arm64) | ✅ (iOS 15+) | Texto, Imagens, Quadros de Vídeo e Áudio | PNG, JPG, MP3 e MP4 (flutter_lame e AVFoundation) |

---

## Pré-requisitos e Dependências de Sistema

### Para Todos os Ambientes
- **Flutter SDK**: versão estável compatível (ex.: 3.24+ / 3.47+).
- **Dart SDK**: ^3.13.7.
- **Espaço em Disco**: Mínimo de 3,5 GB livres (para compilação e armazenamento dos pesos do Gemma).

### Específicos por Sistema Operacional

#### No Windows
- Ter o executável **FFmpeg** instalado e adicionado às Variáveis de Ambiente do Sistema (`PATH`).
- PowerShell ativado para geração de narrações TTS automáticas.

#### No Linux (Ubuntu / Debian)
Instale os pacotes de desenvolvimento gráfico, manipulação multimídia e bibliotecas do GTK:
```bash
sudo apt-get update
sudo apt-get install -y \
  clang cmake ninja-build pkg-config libgtk-3-dev \
  liblzma-dev liblldb-dev libavformat-dev libavcodec-dev \
  libavutil-dev libswscale-dev libjpeg-dev ffmpeg espeak-ng
```

#### No macOS
- macOS 14 (Sonoma) ou superior.
- Xcode instalado com as Command Line Tools configuradas.
- FFmpeg instalado (via `brew install ffmpeg`).

#### No Android
- Dispositivo físico ou emulador com arquitetura **ARM64** e **Android 11 (API level 30)** ou superior.
- Dispositivos com 6 GB+ de memória RAM física recomendados para carregamento dos pesos E2B com aceleração GPU.

---

## Como Executar e Compilar

### 1. Clonar o Repositório e Obter Dependências
```bash
git clone https://github.com/seu-usuario/AI-Tools.git
cd AI-Tools
flutter pub get
```

### 2. Executar em Ambiente de Desenvolvimento
```bash
# Executar no Windows Desktop
flutter run -d windows

# Executar no Linux Desktop
flutter run -d linux

# Executar no macOS Desktop
flutter run -d macos

# Executar em dispositivo Android conectado
flutter run -d <id-do-dispositivo>
```

### 3. Gerar Builds de Produção

#### Android APK (ARM64)
```bash
flutter build apk --release --target-platform android-arm64
```
O arquivo gerado estará localizado em `build/app/outputs/flutter-apk/app-release.apk`.

#### Windows Executável
```bash
flutter build windows --release
```
O pacote executável autônomo é gerado em `build/windows/x64/runner/Release/`.

#### Linux DEB / Binário
```bash
flutter build linux --release
```

#### Atualizar Ícones de Inicialização
Caso os arquivos em `assets/branding/` sejam alterados, propague as novas imagens para todas as plataformas:
```bash
dart run flutter_launcher_icons
```

---

## Preferências e Configurações

Acessíveis através do ícone de engrenagem no cabeçalho ou menu lateral:

- **Modo Estúdio**: Alterna entre inferência concisa padrão ou inferência exaustiva de alta precisão analítica.
- **Taxa de Bits do MP3**: Ajustável entre 64, 96, 128 (padrão) e 160 kbps para equilibrar tamanho de arquivo e qualidade acústica.
- **Contexto do Chat**: Define a memória retroativa (de 0 a 5 turnos passados) alimentada a cada prompt.
- **Gravação de Histórico**: Habilita ou desativa a persistência de respostas no dispositivo.
- **Roteamento de Modelos**: Permite fixar modelos customizados para Texto, Mídia, Áudio e Chat separadamente.
- **Restaurar Padrões**: Reseta com um clique todas as opções para a configuração original de fábrica.

---

## CI/CD e GitHub Releases

O projeto inclui automação completa via **GitHub Actions** em [`.github/workflows/flutter_build.yml`](.github/workflows/flutter_build.yml).

### Fluxo de Release Automatizado:
1. Ao publicar uma tag semântica no formato `v*.*.*` (exemplo: `v1.0.0`) ou disparar o workflow manualmente:
2. Quatro runners simultâneos constroem as versões de forma paralela:
   - **Android**: Compila o APK ARM64 otimizado.
   - **Linux (Ubuntu 24.04)**: Empacota o pacote `.deb` amd64.
   - **Windows (windows-2025)**: Compila os binários de 64 bits e gera o instalador.
   - **Apple (macos-26)**: Compila o arquivo `.dmg` para macOS e o `.ipa` para iOS.
3. Um manifesto de integridade `SHA256SUMS.txt` é gerado automaticamente com os hashes de todos os artefatos.
4. A release oficial no GitHub só é consolidada após o sucesso unificado de todas as plataformas.

---

## Licença

Este projeto é disponibilizado para uso pessoal e profissional sob os termos definidos em seu repositório de origem. As dependências do Gemma e do LiteRT seguem os termos de licença de inteligência artificial de código aberto da Google Inc.
