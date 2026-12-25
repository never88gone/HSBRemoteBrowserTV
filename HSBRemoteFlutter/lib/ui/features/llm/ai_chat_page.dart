import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/repositories/llm_repository.dart';
import '../../../data/services/platform_bridge.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生截图 `05_端侧AI同声传译与大屏管家.png`
class AIChatPage extends StatefulWidget {
  const AIChatPage({super.key, this.isAvatarMode = true});

  final bool isAvatarMode;

  @override
  State<AIChatPage> createState() => _AIChatPageState();
}

class _AIChatPageState extends State<AIChatPage> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  int _selectedMode = 0; // 0=同声传译, 1=电视控制, 2=智能管家
  bool _autoTts = true;
  bool _isListening = false;
  String _srcLang = 'Auto';
  String _dstLang = 'Chinese';

  List<String> _promptsFor(AppLocalizations l10n, int mode) => switch (mode) {
    0 => [l10n.aiLabPromptTrans1, l10n.aiLabPromptTrans2, l10n.aiLabPromptTrans3],
    1 => [l10n.aiLabPromptCtrl1, l10n.aiLabPromptCtrl2, l10n.aiLabPromptCtrl3],
    _ => [l10n.aiLabPromptAsst1, l10n.aiLabPromptAsst2, l10n.aiLabPromptAsst3],
  };

  @override
  void dispose() {
    PlatformBridge.instance.stopSpeaking();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (overrideText == null) _inputCtrl.clear();
    final reply = await context.read<LLMRepository>().sendChat(text);
    if (!mounted) return;
    if (_autoTts && reply.isNotEmpty) {
      PlatformBridge.instance.speakText(reply);
    }
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _voiceInput() async {
    if (_isListening) return;
    setState(() => _isListening = true);
    final text = await PlatformBridge.instance.recognizeSpeechOnce();
    if (!mounted) return;
    setState(() => _isListening = false);
    if (text != null && text.trim().isNotEmpty) {
      await _send(text);
    }
  }

  void _swapLanguages() {
    setState(() {
      final tmp = _srcLang;
      _srcLang = _dstLang == 'Auto' ? 'English' : _dstLang;
      _dstLang = tmp == 'Auto' ? 'Chinese' : tmp;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = context.watch<LLMRepository>();
    final prompts = _promptsFor(l10n, _selectedMode);
    final isLabStyle = _selectedMode == 0 && repo.messages.isEmpty;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(
                title: widget.isAvatarMode
                    ? l10n.aiLabTitle
                    : l10n.aiAssistantTitle,
                trailing: TactilePressable(
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.aiModelCenter),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF282A33).withValues(alpha: 0.9),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.slider_horizontal_3,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF191B22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: DuoPalette.readyGreen,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          repo.isApiReady
                              ? l10n.aiLabEngineReadyCustom(repo.model)
                              : l10n.aiLabEngineReadyBuiltIn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() => _autoTts = !_autoTts);
                          if (!_autoTts) PlatformBridge.instance.stopSpeaking();
                        },
                        child: Icon(
                          _autoTts
                              ? CupertinoIcons.speaker_2_fill
                              : CupertinoIcons.speaker_slash_fill,
                          size: 16,
                          color: _autoTts
                              ? DuoPalette.warmOrange
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22242D),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                      width: 0.7,
                    ),
                  ),
                  child: Row(
                    children: [
                      _modeTab(0, l10n.aiLabTabTranslate),
                      _modeTab(1, l10n.aiLabTabControl),
                      _modeTab(2, l10n.aiLabTabAssistant),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (_selectedMode == 0) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _langChip(l10n.aiLabFrom(_srcLang), _swapLanguages),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: GestureDetector(
                          onTap: _swapLanguages,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: DuoPalette.brandBlue.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(
                              CupertinoIcons.arrow_right,
                              size: 14,
                              color: Color(0xFF7CB7FF),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _langChip(l10n.aiLabTo(_dstLang), _swapLanguages),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: prompts.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final p = prompts[idx];
                    return TactilePressable(
                      onTap: () {
                        _inputCtrl.text = p;
                        if (!isLabStyle) _send(p);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          color: DuoPalette.accentRed.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: DuoPalette.accentRed.withValues(alpha: 0.24),
                            width: 0.7,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            p,
                            style: const TextStyle(
                              color: DuoPalette.accentRed,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: isLabStyle
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Container(
                              height: 112,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16181F),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 0.8,
                                ),
                              ),
                              child: TextField(
                                controller: _inputCtrl,
                                maxLines: null,
                                expands: true,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: l10n.aiLabInputHint,
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.34),
                                    fontSize: 14,
                                  ),
                                  border: InputBorder.none,
                                  isCollapsed: true,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: TactilePressable(
                                onTap: repo.isGenerating ? () {} : () => _send(),
                                pressedScale: 0.97,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE12D39),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Center(
                                    child: Text(
                                      repo.isGenerating
                                          ? l10n.commonGenerate
                                          : l10n.aiLabStartBtn,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Text(
                                l10n.aiLabDisclaimer,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.38),
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: repo.messages.isEmpty
                                ? Center(
                                    child: Text(
                                      l10n.aiLabEmptyChatHint(repo.avatarName),
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.42),
                                        fontSize: 13,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollCtrl,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    itemCount: repo.messages.length,
                                    itemBuilder: (_, idx) {
                                      final m = repo.messages[idx];
                                      return Align(
                                        alignment: m.isUser
                                            ? Alignment.centerRight
                                            : Alignment.centerLeft,
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          constraints: BoxConstraints(
                                            maxWidth: MediaQuery.of(context)
                                                    .size
                                                    .width *
                                                0.78,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: m.isUser
                                                ? const Color(0xFFE12D39)
                                                : const Color(0xFF1D1F28),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: m.isUser
                                                ? null
                                                : Border.all(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.08,
                                                        ),
                                                  ),
                                          ),
                                          child: Text(
                                            m.content,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _inputCtrl,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _send(),
                                    style: const TextStyle(color: Colors.white),
                                    decoration: InputDecoration(
                                      hintText: l10n.aiLabChatInputHint,
                                      filled: true,
                                      fillColor: const Color(0xFF191B22),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.08),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.08),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TactilePressable(
                                  onTap: _isListening ? () {} : _voiceInput,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF232530),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _isListening
                                          ? CupertinoIcons.waveform
                                          : CupertinoIcons.mic_fill,
                                      size: 19,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TactilePressable(
                                  onTap:
                                      repo.isGenerating ? () {} : () => _send(),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE12D39),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.arrow_up,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeTab(int idx, String label) {
    final active = _selectedMode == idx;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedMode = idx),
        child: Container(
          decoration: BoxDecoration(
            color: active ? const Color(0xFFE12D39) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: active
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.7),
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _langChip(String text, VoidCallback onTap) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1C23),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.7,
          ),
        ),
        child: Center(
          child: Text(
            text,
            style: const TextStyle(
              color: DuoPalette.accentRed,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
