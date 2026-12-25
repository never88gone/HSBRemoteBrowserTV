import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../data/repositories/llm_repository.dart';
import '../../../domain/models/llm_models.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生截图 `04_端侧纯血MLX大模型矩阵.png`
class AIModelCenterPage extends StatefulWidget {
  const AIModelCenterPage({super.key});

  @override
  State<AIModelCenterPage> createState() => _AIModelCenterPageState();
}

class _AIModelCenterPageState extends State<AIModelCenterPage> {
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _keyCtrl;
  late String _providerId;
  bool _customApiMode = false;
  bool _useNativeTranslation = false;

  @override
  void initState() {
    super.initState();
    final repo = context.read<LLMRepository>();
    _providerId = repo.providerId;
    _endpointCtrl = TextEditingController(text: repo.endpoint);
    _modelCtrl = TextEditingController(text: repo.model);
    _keyCtrl = TextEditingController(text: repo.apiKey);
    _customApiMode = repo.isApiReady;
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _modelCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _openApiConfigSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1B23),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final l10n = ctx.l10n;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.aiModelsConfigTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.aiModelsConfigSub,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: LLMProviderPreset.values
                            .any((p) => p.id == _providerId)
                        ? _providerId
                        : LLMProviderPreset.custom.id,
                    dropdownColor: const Color(0xFF232530),
                    decoration: _inputDecoration(l10n.aiModelsPresetLabel),
                    items: LLMProviderPreset.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text(p.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      final preset = LLMProviderPreset.values.firstWhere(
                        (p) => p.id == v,
                      );
                      setSheetState(() {
                        _providerId = v;
                        if (preset.defaultEndpoint.isNotEmpty) {
                          _endpointCtrl.text = preset.defaultEndpoint;
                        }
                        if (preset.defaultModel.isNotEmpty) {
                          _modelCtrl.text = preset.defaultModel;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _endpointCtrl,
                    decoration: _inputDecoration(l10n.aiModelsEndpointLabel),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _modelCtrl,
                    decoration: _inputDecoration(l10n.aiModelsModelLabel),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _keyCtrl,
                    obscureText: true,
                    decoration: _inputDecoration(l10n.aiModelsKeyLabel),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: TactilePressable(
                      onTap: () async {
                        await context.read<LLMRepository>().saveCustomConfig(
                          providerId: _providerId,
                          endpoint: _endpointCtrl.text,
                          apiKey: _keyCtrl.text,
                          model: _modelCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        setState(() => _customApiMode = true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.l10n.aiModelsSavedToast)),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: DuoPalette.accentRed,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Center(
                          child: Text(
                            l10n.aiModelsSaveBtn,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color(0xFF232530),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
    ),
  );

  void _showAddModelHint() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.aiModelsAddHint)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repo = context.watch<LLMRepository>();
    final engineLabel = _customApiMode && repo.isApiReady
        ? l10n.aiModelsEngineCustom(
            repo.model.isEmpty ? l10n.commonReady : repo.model,
          )
        : l10n.aiModelsEngineBuiltIn;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(
                title: l10n.aiModelsTitle,
                centerTitle: false,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _headerPill(l10n.aiModelsApiConfig, _openApiConfigSheet),
                    const SizedBox(width: 8),
                    _headerPill(l10n.aiModelsAddModel, _showAddModelHint),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    _sectionHeader(l10n.aiModelsSectionEngine),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF191B22),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.07),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  color: DuoPalette.readyGreen,
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.aiModelsActiveEngine,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        engineLabel,
                                        style: const TextStyle(
                                          color: DuoPalette.accentRed,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _hairline(),
                          _switchRow(
                            title: l10n.aiModelsCustomApi,
                            subtitle: l10n.aiModelsCustomApiSub,
                            value: _customApiMode,
                            onTap: _openApiConfigSheet,
                            onChanged: (v) {
                              setState(() => _customApiMode = v);
                              if (v && !repo.isApiReady) {
                                _openApiConfigSheet();
                              }
                            },
                          ),
                          _hairline(),
                          _switchRow(
                            title: l10n.aiModelsNativeTrans,
                            subtitle: l10n.aiModelsNativeTransSub,
                            value: _useNativeTranslation,
                            onChanged: (v) =>
                                setState(() => _useNativeTranslation = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _sectionHeader(l10n.aiModelsSectionCatalog),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF191B22),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.07),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < repo.catalogModels.length; i++) ...[
                            if (i > 0) _hairline(),
                            _modelRow(repo.catalogModels[i]),
                          ],
                        ],
                      ),
                    ),
                    if (repo.syncedFromHostName.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          l10n.aiModelsSyncedFrom(repo.syncedFromHostName),
                          style: const TextStyle(
                            color: DuoPalette.readyGreen,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerPill(String label, VoidCallback onTap) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF282A33).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
    child: Text(
      title,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.56),
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _hairline() => Divider(
    height: 1,
    thickness: 0.6,
    indent: 14,
    color: Colors.white.withValues(alpha: 0.08),
  );

  Widget _switchRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.48),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            CupertinoSwitch(
              value: value,
              activeTrackColor: DuoPalette.readyGreen,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _modelRow(LocalLLMModelInfo m) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  m.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.50),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TactilePressable(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.aiModelsDownloadHint(m.name, m.sizeLabel)),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: DuoPalette.accentRed.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: DuoPalette.accentRed.withValues(alpha: 0.25),
                  width: 0.7,
                ),
              ),
              child: Text(
                l10n.aiModelsDownload,
                style: const TextStyle(
                  color: DuoPalette.accentRed,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
