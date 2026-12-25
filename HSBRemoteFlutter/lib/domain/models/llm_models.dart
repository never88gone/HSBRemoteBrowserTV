/// AI 模型中心、对话消息与自定义 API 提供商模型
enum LLMProviderPreset {
  deepseek('deepseek', 'DeepSeek', 'https://api.deepseek.com/v1/chat/completions', 'deepseek-chat'),
  openai('openai', 'OpenAI', 'https://api.openai.com/v1/chat/completions', 'gpt-4o-mini'),
  qwen('qwen', '通义千问 (Qwen)', 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions', 'qwen-plus'),
  ollama('ollama', '本地 Ollama', 'http://127.0.0.1:11434/v1/chat/completions', 'qwen2.5:3b'),
  custom('custom', '自定义 OpenAI 兼容', '', '');

  const LLMProviderPreset(this.id, this.label, this.defaultEndpoint, this.defaultModel);
  final String id;
  final String label;
  final String defaultEndpoint;
  final String defaultModel;
}

class LLMChatMessage {
  const LLMChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String role; // 'user' | 'assistant' | 'system'
  final String content;
  final DateTime createdAt;

  bool get isUser => role == 'user';
}

class LocalLLMModelInfo {
  const LocalLLMModelInfo({
    required this.id,
    required this.name,
    required this.sizeLabel,
    required this.description,
    required this.engineTag,
    this.isInstalled = false,
  });

  final String id;
  final String name;
  final String sizeLabel;
  final String description;
  final String engineTag;
  final bool isInstalled;
}
