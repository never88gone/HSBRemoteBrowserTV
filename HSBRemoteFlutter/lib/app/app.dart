import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../data/protocols/desktop/desktop_host_client.dart';
import '../data/repositories/iptv_repository.dart';
import '../data/repositories/llm_repository.dart';
import '../data/services/platform_bridge.dart';
import '../l10n/app_localizations.dart';
import '../ui/core/duo_theme.dart';
import '../ui/features/launch/launch_animation_view.dart';
import 'app_locale.dart';
import 'app_router.dart';

class HSBRemoteApp extends StatefulWidget {
  const HSBRemoteApp({
    super.key,
    this.showLaunchSplash = true,
    this.initialLocale,
  });

  final bool showLaunchSplash;
  final Locale? initialLocale;

  @override
  State<HSBRemoteApp> createState() => _HSBRemoteAppState();
}

class _HSBRemoteAppState extends State<HSBRemoteApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  late final DualModeRemoteCoordinator _coordinator;
  late final IPTVRepository _iptvRepository;
  late final LLMRepository _llmRepository;
  late final AppLocaleController _localeController;
  late bool _showLaunch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showLaunch = widget.showLaunchSplash;
    _localeController = AppLocaleController(
      initialLocale: widget.initialLocale,
    );
    _coordinator = DualModeRemoteCoordinator();
    _iptvRepository = IPTVRepository(screenClient: _coordinator.screenClient);
    _llmRepository = LLMRepository();

    _coordinator.desktopClient.onLlmConfigSynced = (cfg) {
      _llmRepository.applyDesktopSyncedConfig(cfg);
    };

    _checkInitialDeepLink();
  }

  Future<void> _checkInitialDeepLink() async {
    final link = await PlatformBridge.instance.getInitialDeepLink();
    if (link == null || link.isEmpty) return;
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme.toLowerCase() != 'hsbremote') return;
    final host = uri.host.toLowerCase();
    if (host == 'pair' || host == 'desktop') {
      final ok = await _coordinator.handleScannedPairingUrl(uri);
      if (ok) {
        _navKey.currentState?.pushNamed(AppRoutes.remote);
      }
    } else if (host == 'key') {
      final keyName = uri.queryParameters['name'] ?? '';
      if (keyName.isNotEmpty) _coordinator.sendCommandNamed(keyName);
    } else if (host == 'pin') {
      final code = uri.queryParameters['code'] ?? '';
      if (code.isNotEmpty) _coordinator.submitPin(code);
    } else if (host == 'page') {
      final page = (uri.queryParameters['name'] ?? '').toLowerCase();
      final route = switch (page) {
        'remote' => AppRoutes.remote,
        'settings' => AppRoutes.settings,
        'contact' => AppRoutes.contactUs,
        'privacy' => AppRoutes.privacyPolicy,
        'about' => AppRoutes.about,
        'opensource' || 'components' => AppRoutes.openSourceLibraries,
        'ai' || 'ai_center' => AppRoutes.aiModelCenter,
        'avatar' || 'chat' => AppRoutes.aiAvatarChat,
        'watch' || 'hardware' => AppRoutes.watchAndHardware,
        'scanner' => AppRoutes.scanner,
        _ => AppRoutes.home,
      };
      _navKey.currentState?.pushNamed(route);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkInitialDeepLink();
      _coordinator.screenClient.verifyOrReconnect();
      _coordinator.startAutoDiscoveryAndConnect();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _iptvRepository.dispose();
    _llmRepository.dispose();
    _coordinator.dispose();
    _localeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppLocaleController>.value(
          value: _localeController,
        ),
        ChangeNotifierProvider<DualModeRemoteCoordinator>.value(
          value: _coordinator,
        ),
        ChangeNotifierProvider<DesktopHostClient>.value(
          value: _coordinator.desktopClient,
        ),
        ChangeNotifierProvider<IPTVRepository>.value(value: _iptvRepository),
        ChangeNotifierProvider<LLMRepository>.value(value: _llmRepository),
      ],
      child: Consumer<AppLocaleController>(
        builder: (context, localeCtrl, _) => MaterialApp(
          navigatorKey: _navKey,
          locale: localeCtrl.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          onGenerateTitle: (ctx) => ctx.l10n.appTitle,
          debugShowCheckedModeBanner: false,
          theme: buildDuoDarkTheme(),
          initialRoute: AppRoutes.home,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, child) {
            return Stack(
              children: [
                ?child,
                if (_showLaunch)
                  Positioned.fill(
                    child: LaunchAnimationView(
                      onFinished: () {
                        if (mounted) setState(() => _showLaunch = false);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
