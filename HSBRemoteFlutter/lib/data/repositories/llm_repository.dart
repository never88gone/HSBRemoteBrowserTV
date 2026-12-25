import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../domain/models/desktop_models.dart';
import '../../domain/models/llm_models.dart';
import '../services/storage_service.dart';

/// AI 模型中心、自定义 OpenAI 兼容 API 与数字人对话仓库
class LLMRepository extends ChangeNotifier {
  LLMRepository({StorageService? storage})
    : _storage = storage ?? StorageService() {
    _loadConfigs();
  }

  final StorageService _storage;

  final List<LocalLLMModelInfo> catalogModels = const [
    LocalLLMModelInfo(
      id: 'qwen1.5-0.5b',
      name: 'Qwen1.5-0.5B-Chat (4-bit)',
      sizeLabel: '380 MB',
      description: '轻量快速中文对话与大屏遥控指令解析（iOS MLX / Android 待接入）',
      engineTag: 'Edge MLX',
    ),
    LocalLLMModelInfo(
      id: 'smollm-135m',
      name: 'SmolLM-135M-Instruct',
      sizeLabel: '110 MB',
      description: '超低内存占用的极速英文翻译与摘要模型',
      engineTag: 'Edge MLX',
    ),
    LocalLLMModelInfo(
      id: 'gemma-2-2b-it',
      name: 'Gemma-2-2B-IT (4-bit)',
      sizeLabel: '1.4 GB',
      description: '高质量多语言同声传译与智能客厅问答',
      engineTag: 'Edge MLX',
    ),
  ];

  String providerId = LLMProviderPreset.deepseek.id;
  String endpoint = LLMProviderPreset.deepseek.defaultEndpoint;
  String apiKey = '';
  String model = LLMProviderPreset.deepseek.defaultModel;
  String avatarName = '小葫芦';
  String systemPrompt = '你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。';
  String syncedFromHostName = '';

  bool isGenerating = false;
  String? lastError;
  final List<LLMChatMessage> messages = [];

  bool get isApiReady =>
      endpoint.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      (apiKey.trim().isNotEmpty ||
          providerId == 'ollama' ||
          endpoint.contains('11434'));

  Future<void> _loadConfigs() async {
    final custom = await _storage.loadCustomLlmConfig();
    if (custom != null) {
      providerId = custom['providerId']?.toString() ?? providerId;
      endpoint = custom['endpoint']?.toString() ?? endpoint;
      apiKey = custom['apiKey']?.toString() ?? apiKey;
      model = custom['model']?.toString() ?? model;
      avatarName = custom['avatarName']?.toString() ?? avatarName;
      systemPrompt = custom['systemPrompt']?.toString() ?? systemPrompt;
    } else {
      final synced = await _storage.loadSyncedLlmConfig();
      if (synced != null) {
        applyDesktopSyncedConfig(DesktopSyncedLlmConfig.fromJson(synced));
      }
    }
    notifyListeners();
  }

  void applyDesktopSyncedConfig(DesktopSyncedLlmConfig cfg) {
    if (!cfg.enabled) return;
    providerId = cfg.providerId;
    endpoint = cfg.endpoint;
    apiKey = cfg.apiKey;
    model = cfg.model;
    avatarName = cfg.avatarName;
    systemPrompt = cfg.systemPrompt;
    syncedFromHostName = cfg.syncedFromHostName;
    notifyListeners();
  }

  Future<void> saveCustomConfig({
    required String providerId,
    required String endpoint,
    required String apiKey,
    required String model,
    String? avatarName,
    String? systemPrompt,
  }) async {
    this.providerId = providerId;
    this.endpoint = endpoint.trim();
    this.apiKey = apiKey.trim();
    this.model = model.trim();
    if (avatarName != null && avatarName.trim().isNotEmpty) {
      this.avatarName = avatarName.trim();
    }
    if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
      this.systemPrompt = systemPrompt.trim();
    }
    await _storage.saveCustomLlmConfig({
      'providerId': this.providerId,
      'endpoint': this.endpoint,
      'apiKey': this.apiKey,
      'model': this.model,
      'avatarName': this.avatarName,
      'systemPrompt': this.systemPrompt,
    });
    notifyListeners();
  }

  Future<String> sendChat(String prompt) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return '';

    final userMsg = LLMChatMessage(
      id: const Uuid().v4(),
      role: 'user',
      content: trimmed,
      createdAt: DateTime.now(),
    );
    messages.add(userMsg);
    lastError = null;
    isGenerating = true;
    notifyListeners();

    try {
      final reply = await _callOpenAICompatible(trimmed);
      messages.add(
        LLMChatMessage(
          id: const Uuid().v4(),
          role: 'assistant',
          content: reply,
          createdAt: DateTime.now(),
        ),
      );
      return reply;
    } catch (e) {
      lastError = e.toString();
      final fallback = '当前未能连接到大模型 API（$e）。请在「AI 模型中心」配置 API Key，或连接桌面端自动同步配置。';
      messages.add(
        LLMChatMessage(
          id: const Uuid().v4(),
          role: 'assistant',
          content: fallback,
          createdAt: DateTime.now(),
        ),
      );
      return fallback;
    } finally {
      isGenerating = false;
      notifyListeners();
    }
  }

  Future<String> _callOpenAICompatible(String userPrompt) async {
    if (!isApiReady) {
      throw StateError('尚未配置 API Endpoint / Model / API Key');
    }
    final uri = Uri.parse(endpoint.trim());
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (apiKey.trim().isNotEmpty) 'Authorization': 'Bearer ${apiKey.trim()}',
    };
    final history = messages.take(10).map((m) => {
      'role': m.role,
      'content': m.content,
    });
    final body = jsonEncode({
      'model': model.trim(),
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        ...history,
      ],
      'temperature': 0.7,
    });

    final resp = await http
        .post(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 30));

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('HTTP ${resp.statusCode}: ${resp.body}');
    }

    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final choices = decoded['choices'];
    if (choices is List && choices.isNotEmpty) {
      final content = choices.first['message']?['content']?.toString() ?? '';
      return content.trim();
    }
    throw StateError('响应格式异常');
  }

  void clearMessages() {
    messages.clear();
    lastError = null;
    notifyListeners();
  }
}
