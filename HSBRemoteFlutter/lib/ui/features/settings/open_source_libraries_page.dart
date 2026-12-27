import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_locale.dart';
import '../../core/duo_theme.dart';

class _OpenSourceItem {
  const _OpenSourceItem({
    required this.name,
    required this.author,
    required this.license,
    required this.summary,
    required this.url,
    required this.licenseText,
  });

  final String name;
  final String author;
  final String license;
  final String summary;
  final String url;
  final String licenseText;
}

/// 1:1 复刻原生 `ModernOpenSourceLibrariesView.swift` 第三方开源组件页面
class OpenSourceLibrariesPage extends StatelessWidget {
  const OpenSourceLibrariesPage({super.key});

  List<_OpenSourceItem> _buildItems(BuildContext context) {
    final l10n = context.l10n;
    return [
      _OpenSourceItem(
        name: 'Flutter SDK',
        author: 'Google LLC',
        license: 'BSD-3',
        summary: l10n.ossSummaryFlutter,
        url: 'https://github.com/flutter/flutter',
        licenseText:
            'BSD 3-Clause License\n\nCopyright 2014 The Flutter Authors. All rights reserved.\nRedistribution and use in source and binary forms, with or without modification, are permitted provided that the license conditions are met.',
      ),
      _OpenSourceItem(
        name: 'BouncyCastle',
        author: 'Legion of the Bouncy Castle',
        license: 'MIT',
        summary: l10n.ossSummaryBouncyCastle,
        url: 'https://github.com/bcgit/bc-java',
        licenseText:
            'MIT License\n\nCopyright (c) 2000-2024 The Legion of the Bouncy Castle Inc.\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files.',
      ),
      _OpenSourceItem(
        name: 'provider',
        author: 'Remi Rousselet',
        license: 'MIT',
        summary: l10n.ossSummaryProvider,
        url: 'https://pub.dev/packages/provider',
        licenseText:
            'MIT License\n\nCopyright (c) 2019 Remi Rousselet\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software.',
      ),
      _OpenSourceItem(
        name: 'cryptography',
        author: 'Dint & Community',
        license: 'Apache-2.0',
        summary: l10n.ossSummaryCryptography,
        url: 'https://pub.dev/packages/cryptography',
        licenseText:
            'Apache License\nVersion 2.0, January 2004\n\nhttp://www.apache.org/licenses/LICENSE-2.0',
      ),
      _OpenSourceItem(
        name: 'pointycastle',
        author: 'PointyCastle Contributors',
        license: 'MIT',
        summary: l10n.ossSummaryPointyCastle,
        url: 'https://pub.dev/packages/pointycastle',
        licenseText:
            'MIT License\n\nCopyright (c) 2013-2024 PointyCastle Authors.\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software.',
      ),
      _OpenSourceItem(
        name: 'http',
        author: 'Dart Team',
        license: 'BSD-3',
        summary: l10n.ossSummaryHttp,
        url: 'https://pub.dev/packages/http',
        licenseText:
            'BSD 3-Clause License\n\nCopyright 2014, the Dart project authors. All rights reserved.',
      ),
      _OpenSourceItem(
        name: 'mobile_scanner',
        author: 'Julian Steenbakker',
        license: 'BSD-3',
        summary: l10n.ossSummaryMobileScanner,
        url: 'https://pub.dev/packages/mobile_scanner',
        licenseText:
            'BSD 3-Clause License\n\nCopyright (c) 2022 Julian Steenbakker. All rights reserved.',
      ),
      _OpenSourceItem(
        name: 'shared_preferences',
        author: 'Flutter Team',
        license: 'BSD-3',
        summary: l10n.ossSummarySharedPrefs,
        url: 'https://pub.dev/packages/shared_preferences',
        licenseText:
            'BSD 3-Clause License\n\nCopyright 2013 The Flutter Authors. All rights reserved.',
      ),
      _OpenSourceItem(
        name: 'flutter_secure_storage',
        author: 'German Saprykin',
        license: 'BSD-3',
        summary: l10n.ossSummarySecureStorage,
        url: 'https://pub.dev/packages/flutter_secure_storage',
        licenseText:
            'BSD 3-Clause License\n\nCopyright (c) 2017 German Saprykin. All rights reserved.',
      ),
    ];
  }

  void _showLicenseSheet(BuildContext context, _OpenSourceItem item) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DuoPalette.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.ossLicenseDetailsTitle,
                      style: const TextStyle(
                        color: DuoPalette.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      l10n.ossDone,
                      style: const TextStyle(color: DuoPalette.brandBlue),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: DuoPalette.cardFill,
                  borderRadius: BorderRadius.circular(
                    DuoMetrics.innerCardRadius,
                  ),
                  border: Border.all(color: DuoPalette.stroke, width: 0.9),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(
                              color: DuoPalette.textPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DuoPalette.hawthornRed.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.license,
                            style: const TextStyle(
                              color: DuoPalette.hawthornRed,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${l10n.ossAuthorLabel}: ${item.author}',
                      style: const TextStyle(
                        color: DuoPalette.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: DuoPalette.cardElevated,
                  borderRadius: BorderRadius.circular(
                    DuoMetrics.innerCardRadius,
                  ),
                  border: Border.all(color: DuoPalette.stroke, width: 0.9),
                ),
                child: Text(
                  item.licenseText,
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 12.5,
                    fontFamily: 'monospace',
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  final uri = Uri.parse(item.url);
                  Navigator.pop(ctx);
                  try {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (_) {}
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: DuoPalette.brandBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(CupertinoIcons.globe, size: 18),
                label: Text(
                  l10n.ossVisitProject,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = _buildItems(context);

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(title: l10n.settingsOpenSource),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide =
                        constraints.maxWidth >= DuoMetrics.wideBreakpoint;
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isWide ? DuoMetrics.outerPadding : 16,
                        8,
                        isWide ? DuoMetrics.trailingPadding : 16,
                        28,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: DuoPalette.cardFill,
                              borderRadius: BorderRadius.circular(
                                DuoMetrics.innerCardRadius,
                              ),
                              border: Border.all(
                                color: DuoPalette.stroke,
                                width: 0.9,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.ossBannerHeader(items.length),
                                  style: const TextStyle(
                                    color: DuoPalette.hawthornRed,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  l10n.ossBannerSub,
                                  style: const TextStyle(
                                    color: DuoPalette.textSecondary,
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (isWide)
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: items.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: DuoMetrics.columnGap,
                                mainAxisExtent: 128,
                              ),
                              itemBuilder: (_, i) =>
                                  _libraryCard(context, items[i]),
                            )
                          else
                            Column(
                              children: [
                                for (var i = 0; i < items.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 12),
                                  _libraryCard(context, items[i]),
                                ],
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _libraryCard(BuildContext context, _OpenSourceItem item) => Material(
    color: DuoPalette.cardFill,
    borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
    child: InkWell(
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      onTap: () => _showLicenseSheet(context, item),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
          border: Border.all(color: DuoPalette.stroke, width: 0.9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: DuoPalette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: DuoPalette.hawthornRed.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.license,
                          style: const TextStyle(
                            color: DuoPalette.hawthornRed,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  CupertinoIcons.chevron_right,
                  color: DuoPalette.textMuted,
                  size: 13,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: DuoPalette.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'By ${item.author}',
              style: const TextStyle(
                color: DuoPalette.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
