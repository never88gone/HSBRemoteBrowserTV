import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu Remote'**
  String get appTitle;

  /// No description provided for @launchTagline.
  ///
  /// In en, this message translates to:
  /// **'Smart Cross-Platform TV & Desktop Hub'**
  String get launchTagline;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get commonConnect;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get commonSwitch;

  /// No description provided for @commonGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got It'**
  String get commonGotIt;

  /// No description provided for @commonNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get commonNotNow;

  /// No description provided for @commonOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get commonOffline;

  /// No description provided for @commonReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get commonReady;

  /// No description provided for @commonLinking.
  ///
  /// In en, this message translates to:
  /// **'Linking...'**
  String get commonLinking;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generating...'**
  String get commonGenerate;

  /// No description provided for @homeQuickControlCenter.
  ///
  /// In en, this message translates to:
  /// **'QUICK CONTROL CENTER'**
  String get homeQuickControlCenter;

  /// No description provided for @homeOpenDualRemote.
  ///
  /// In en, this message translates to:
  /// **'Open Dual-Mode Remote'**
  String get homeOpenDualRemote;

  /// No description provided for @homeScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get homeScanQr;

  /// No description provided for @homeAiChat.
  ///
  /// In en, this message translates to:
  /// **'AI Chat'**
  String get homeAiChat;

  /// No description provided for @homeAiModels.
  ///
  /// In en, this message translates to:
  /// **'AI Models'**
  String get homeAiModels;

  /// No description provided for @homeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// No description provided for @homeDevicesTitle.
  ///
  /// In en, this message translates to:
  /// **'TV & Desktop'**
  String get homeDevicesTitle;

  /// No description provided for @homeDevicesAvailable.
  ///
  /// In en, this message translates to:
  /// **'{count} found'**
  String homeDevicesAvailable(int count);

  /// No description provided for @homeScanningHint.
  ///
  /// In en, this message translates to:
  /// **'Scanning for Apple TV, Windows / Mac hosts & TV browsers...'**
  String get homeScanningHint;

  /// No description provided for @homeScanningSubHint.
  ///
  /// In en, this message translates to:
  /// **'Ensure all devices are on the same Wi-Fi, or tap \"Open Dual-Mode Remote\" / \"Scan QR\".'**
  String get homeScanningSubHint;

  /// No description provided for @homeConnectByIp.
  ///
  /// In en, this message translates to:
  /// **'Connect by IP'**
  String get homeConnectByIp;

  /// No description provided for @homeWearableHardware.
  ///
  /// In en, this message translates to:
  /// **'Wearable & Hardware'**
  String get homeWearableHardware;

  /// No description provided for @homeWearableSummary.
  ///
  /// In en, this message translates to:
  /// **'Watch Hub · Actions {count}/{target} · Apps & Radar'**
  String homeWearableSummary(int count, int target);

  /// No description provided for @homeDeviceType.
  ///
  /// In en, this message translates to:
  /// **'Device Type'**
  String get homeDeviceType;

  /// No description provided for @homeDesktopHostPort.
  ///
  /// In en, this message translates to:
  /// **'Desktop Host (56890)'**
  String get homeDesktopHostPort;

  /// No description provided for @homeMacAirPlayPort.
  ///
  /// In en, this message translates to:
  /// **'Mac AirPlay (7000)'**
  String get homeMacAirPlayPort;

  /// No description provided for @homeIpAddress.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get homeIpAddress;

  /// No description provided for @homeIpHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.50'**
  String get homeIpHint;

  /// No description provided for @homePort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get homePort;

  /// No description provided for @remoteTabMain.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get remoteTabMain;

  /// No description provided for @remoteTabApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get remoteTabApps;

  /// No description provided for @remoteTabSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get remoteTabSystem;

  /// No description provided for @remoteTabTouch.
  ///
  /// In en, this message translates to:
  /// **'Touch'**
  String get remoteTabTouch;

  /// No description provided for @remoteTabIptv.
  ///
  /// In en, this message translates to:
  /// **'IPTV'**
  String get remoteTabIptv;

  /// No description provided for @remoteTabPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get remoteTabPdf;

  /// No description provided for @remoteStatusTv.
  ///
  /// In en, this message translates to:
  /// **'TV: {status}'**
  String remoteStatusTv(String status);

  /// No description provided for @remoteStatusSys.
  ///
  /// In en, this message translates to:
  /// **'Sys: {status}'**
  String remoteStatusSys(String status);

  /// No description provided for @remotePairPrompt.
  ///
  /// In en, this message translates to:
  /// **'TV not linked? Tap to scan pairing QR'**
  String get remotePairPrompt;

  /// No description provided for @remotePairReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to TV... Tap to rescan QR'**
  String get remotePairReconnecting;

  /// No description provided for @remotePairCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter pairing code shown on screen'**
  String get remotePairCodeHint;

  /// No description provided for @remotePairSubmit.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get remotePairSubmit;

  /// No description provided for @remoteSeekBack10.
  ///
  /// In en, this message translates to:
  /// **'-10s'**
  String get remoteSeekBack10;

  /// No description provided for @remoteSeekForward10.
  ///
  /// In en, this message translates to:
  /// **'+10s'**
  String get remoteSeekForward10;

  /// No description provided for @remotePlayPauseLines.
  ///
  /// In en, this message translates to:
  /// **'Play /\nPause'**
  String get remotePlayPauseLines;

  /// No description provided for @remoteHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get remoteHome;

  /// No description provided for @remoteMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get remoteMute;

  /// No description provided for @remoteSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get remoteSleep;

  /// No description provided for @remoteWake.
  ///
  /// In en, this message translates to:
  /// **'Wake'**
  String get remoteWake;

  /// No description provided for @remoteVolDown.
  ///
  /// In en, this message translates to:
  /// **'Vol -'**
  String get remoteVolDown;

  /// No description provided for @remoteVolUp.
  ///
  /// In en, this message translates to:
  /// **'Vol +'**
  String get remoteVolUp;

  /// No description provided for @remoteManageReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get remoteManageReconnect;

  /// No description provided for @remoteManageRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan Pairing QR'**
  String get remoteManageRescan;

  /// No description provided for @remoteManageDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect & Forget'**
  String get remoteManageDisconnect;

  /// No description provided for @keyboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Send text to Mac / TV'**
  String get keyboardTitle;

  /// No description provided for @keyboardDel.
  ///
  /// In en, this message translates to:
  /// **'Del'**
  String get keyboardDel;

  /// No description provided for @keyboardSpace.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get keyboardSpace;

  /// No description provided for @keyboardEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get keyboardEnter;

  /// No description provided for @keyboardHint.
  ///
  /// In en, this message translates to:
  /// **'Type to send to active focus...'**
  String get keyboardHint;

  /// No description provided for @touchpadSystemHint.
  ///
  /// In en, this message translates to:
  /// **'System Touch · Swipe focus · Tap to select'**
  String get touchpadSystemHint;

  /// No description provided for @touchpadCursorHint.
  ///
  /// In en, this message translates to:
  /// **'1-finger move cursor · 2-finger smooth scroll'**
  String get touchpadCursorHint;

  /// No description provided for @touchpadModeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get touchpadModeSystem;

  /// No description provided for @touchpadModeCursor.
  ///
  /// In en, this message translates to:
  /// **'Cursor'**
  String get touchpadModeCursor;

  /// No description provided for @touchpadNavBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get touchpadNavBack;

  /// No description provided for @touchpadNavForward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get touchpadNavForward;

  /// No description provided for @touchpadNavReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get touchpadNavReload;

  /// No description provided for @touchpadNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get touchpadNavHome;

  /// No description provided for @touchpadNavZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get touchpadNavZoom;

  /// No description provided for @touchpadLeftClick.
  ///
  /// In en, this message translates to:
  /// **'Left Click'**
  String get touchpadLeftClick;

  /// No description provided for @touchpadRightBack.
  ///
  /// In en, this message translates to:
  /// **'Right / Back'**
  String get touchpadRightBack;

  /// No description provided for @appsEcosystemHeader.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu Ecosystem'**
  String get appsEcosystemHeader;

  /// No description provided for @appsEcosystemTag.
  ///
  /// In en, this message translates to:
  /// **'One link · Instant'**
  String get appsEcosystemTag;

  /// No description provided for @appsSystemHeader.
  ///
  /// In en, this message translates to:
  /// **'System & TV Apps'**
  String get appsSystemHeader;

  /// No description provided for @appBrowserName.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu Browser'**
  String get appBrowserName;

  /// No description provided for @appBrowserSub.
  ///
  /// In en, this message translates to:
  /// **'4K WebKit · 5.5x Precision Cursor'**
  String get appBrowserSub;

  /// No description provided for @appTvName.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu TV'**
  String get appTvName;

  /// No description provided for @appTvSub.
  ///
  /// In en, this message translates to:
  /// **'Live TV · EPG Guide · Instant Switch'**
  String get appTvSub;

  /// No description provided for @appPdfName.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu PDF'**
  String get appPdfName;

  /// No description provided for @appPdfSub.
  ///
  /// In en, this message translates to:
  /// **'Presentations · Wireless Laser Pen'**
  String get appPdfSub;

  /// No description provided for @appAppleTvSub.
  ///
  /// In en, this message translates to:
  /// **'Streaming movies & shows'**
  String get appAppleTvSub;

  /// No description provided for @appStoreSub.
  ///
  /// In en, this message translates to:
  /// **'TV app marketplace'**
  String get appStoreSub;

  /// No description provided for @appSettingsName.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get appSettingsName;

  /// No description provided for @appSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'Core TV preferences'**
  String get appSettingsSub;

  /// No description provided for @appMusicSub.
  ///
  /// In en, this message translates to:
  /// **'Lossless living room audio'**
  String get appMusicSub;

  /// No description provided for @appYoutubeSub.
  ///
  /// In en, this message translates to:
  /// **'Global videos & clips'**
  String get appYoutubeSub;

  /// No description provided for @appPhotosName.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get appPhotosName;

  /// No description provided for @appPhotosSub.
  ///
  /// In en, this message translates to:
  /// **'4K slideshows & albums'**
  String get appPhotosSub;

  /// No description provided for @guideBrowserTitle.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu TV Browser Control'**
  String get guideBrowserTitle;

  /// No description provided for @guideBrowserSub.
  ///
  /// In en, this message translates to:
  /// **'Scan the TV QR code for precision cursor & live translation'**
  String get guideBrowserSub;

  /// No description provided for @guideBrowserStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Open Tanghulu Browser on TV'**
  String get guideBrowserStep1Title;

  /// No description provided for @guideBrowserStep1Detail.
  ///
  /// In en, this message translates to:
  /// **'Launch the app on Apple TV or Android TV using your remote.'**
  String get guideBrowserStep1Detail;

  /// No description provided for @guideBrowserStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Show the pairing QR code'**
  String get guideBrowserStep2Title;

  /// No description provided for @guideBrowserStep2Detail.
  ///
  /// In en, this message translates to:
  /// **'Open the Tanghulu Remote QR code from the sidebar or settings.'**
  String get guideBrowserStep2Detail;

  /// No description provided for @guideBrowserStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Scan to pair instantly'**
  String get guideBrowserStep3Title;

  /// No description provided for @guideBrowserStep3Detail.
  ///
  /// In en, this message translates to:
  /// **'Tap below to scan and establish an encrypted TLS 1.2 PSK link.'**
  String get guideBrowserStep3Detail;

  /// No description provided for @guideBrowserPrimary.
  ///
  /// In en, this message translates to:
  /// **'Scan TV QR Code'**
  String get guideBrowserPrimary;

  /// No description provided for @guideSystemTitle.
  ///
  /// In en, this message translates to:
  /// **'Native TV Remote Pairing'**
  String get guideSystemTitle;

  /// No description provided for @guideSystemSub.
  ///
  /// In en, this message translates to:
  /// **'Control TV home screen, volume, system keys and apps'**
  String get guideSystemSub;

  /// No description provided for @guideSystemStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Same local Wi-Fi network'**
  String get guideSystemStep1Title;

  /// No description provided for @guideSystemStep1Detail.
  ///
  /// In en, this message translates to:
  /// **'Ensure your phone and Apple TV / Android TV share the same Wi-Fi.'**
  String get guideSystemStep1Detail;

  /// No description provided for @guideSystemStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Check the code on TV screen'**
  String get guideSystemStep2Title;

  /// No description provided for @guideSystemStep2Detail.
  ///
  /// In en, this message translates to:
  /// **'Apple TV shows a 4-digit PIN; Android TV shows a 6-char hex code.'**
  String get guideSystemStep2Detail;

  /// No description provided for @guideSystemStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Enter code to pair permanently'**
  String get guideSystemStep3Title;

  /// No description provided for @guideSystemStep3Detail.
  ///
  /// In en, this message translates to:
  /// **'Enter the code on your phone once for automatic reconnection.'**
  String get guideSystemStep3Detail;

  /// No description provided for @guideSystemPrimary.
  ///
  /// In en, this message translates to:
  /// **'Connect & Enter Code'**
  String get guideSystemPrimary;

  /// No description provided for @iptvImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import M3U / IPTV Source'**
  String get iptvImportTitle;

  /// No description provided for @iptvSourceName.
  ///
  /// In en, this message translates to:
  /// **'Source Name'**
  String get iptvSourceName;

  /// No description provided for @iptvM3uUrl.
  ///
  /// In en, this message translates to:
  /// **'M3U URL'**
  String get iptvM3uUrl;

  /// No description provided for @iptvEpgUrl.
  ///
  /// In en, this message translates to:
  /// **'EPG URL (optional)'**
  String get iptvEpgUrl;

  /// No description provided for @iptvImportBtn.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get iptvImportBtn;

  /// No description provided for @iptvManageSources.
  ///
  /// In en, this message translates to:
  /// **'Manage Sources & EPG'**
  String get iptvManageSources;

  /// No description provided for @iptvAddSource.
  ///
  /// In en, this message translates to:
  /// **'+ Import'**
  String get iptvAddSource;

  /// No description provided for @iptvNoSources.
  ///
  /// In en, this message translates to:
  /// **'No synced sources yet. Tap \"+ Import\" to add an M3U playlist.'**
  String get iptvNoSources;

  /// No description provided for @iptvChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String iptvChannelCount(int count);

  /// No description provided for @iptvSelectChannel.
  ///
  /// In en, this message translates to:
  /// **'Select a channel below'**
  String get iptvSelectChannel;

  /// No description provided for @iptvConnectToBrowse.
  ///
  /// In en, this message translates to:
  /// **'Connect TV to select'**
  String get iptvConnectToBrowse;

  /// No description provided for @iptvTvOffline.
  ///
  /// In en, this message translates to:
  /// **'TV Not Connected'**
  String get iptvTvOffline;

  /// No description provided for @iptvTowerChannel.
  ///
  /// In en, this message translates to:
  /// **'CHANNEL CH'**
  String get iptvTowerChannel;

  /// No description provided for @iptvTowerVolume.
  ///
  /// In en, this message translates to:
  /// **'VOLUME VOL'**
  String get iptvTowerVolume;

  /// No description provided for @iptvMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get iptvMute;

  /// No description provided for @iptvPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get iptvPlay;

  /// No description provided for @iptvPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get iptvPause;

  /// No description provided for @iptvEpg.
  ///
  /// In en, this message translates to:
  /// **'EPG'**
  String get iptvEpg;

  /// No description provided for @iptvList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get iptvList;

  /// No description provided for @iptvRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get iptvRefresh;

  /// No description provided for @iptvFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get iptvFavorites;

  /// No description provided for @iptvFavoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Favorite channels on TV or below for instant one-tap access.'**
  String get iptvFavoritesEmpty;

  /// No description provided for @iptvDirectoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Channel Directory'**
  String get iptvDirectoryTitle;

  /// No description provided for @iptvGroupAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get iptvGroupAll;

  /// No description provided for @iptvSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search channels'**
  String get iptvSearchHint;

  /// No description provided for @iptvNoMatching.
  ///
  /// In en, this message translates to:
  /// **'No matching channels. Check TV playlist or search filter.'**
  String get iptvNoMatching;

  /// No description provided for @iptvConnectToLoad.
  ///
  /// In en, this message translates to:
  /// **'Connect TV to load channels.'**
  String get iptvConnectToLoad;

  /// No description provided for @iptvLoadTimeout.
  ///
  /// In en, this message translates to:
  /// **'Channel list timed out. Make sure Tanghulu TV is open.'**
  String get iptvLoadTimeout;

  /// No description provided for @iptvRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get iptvRetry;

  /// No description provided for @iptvNumberPad.
  ///
  /// In en, this message translates to:
  /// **'Number Pad'**
  String get iptvNumberPad;

  /// No description provided for @iptvEnterChannelNum.
  ///
  /// In en, this message translates to:
  /// **'Enter channel #'**
  String get iptvEnterChannelNum;

  /// No description provided for @iptvAutoSwitchHint.
  ///
  /// In en, this message translates to:
  /// **'{digits} · auto switch in 2s'**
  String iptvAutoSwitchHint(String digits);

  /// No description provided for @iptvWaitingPlay.
  ///
  /// In en, this message translates to:
  /// **'Connected · Ready'**
  String get iptvWaitingPlay;

  /// No description provided for @iptvPlayingNow.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get iptvPlayingNow;

  /// No description provided for @iptvChannelUnit.
  ///
  /// In en, this message translates to:
  /// **'CH {digits}'**
  String iptvChannelUnit(String digits);

  /// No description provided for @pdfPrevPage.
  ///
  /// In en, this message translates to:
  /// **'Prev Page'**
  String get pdfPrevPage;

  /// No description provided for @pdfNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next Page'**
  String get pdfNextPage;

  /// No description provided for @pdfJumpFirst.
  ///
  /// In en, this message translates to:
  /// **'First'**
  String get pdfJumpFirst;

  /// No description provided for @pdfUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get pdfUndo;

  /// No description provided for @pdfClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get pdfClear;

  /// No description provided for @pdfJumpLast.
  ///
  /// In en, this message translates to:
  /// **'Last'**
  String get pdfJumpLast;

  /// No description provided for @pdfLaserTitle.
  ///
  /// In en, this message translates to:
  /// **'Laser & Canvas'**
  String get pdfLaserTitle;

  /// No description provided for @pdfWideLaserTitle.
  ///
  /// In en, this message translates to:
  /// **'16:9 Live Laser & Canvas'**
  String get pdfWideLaserTitle;

  /// No description provided for @pdfLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get pdfLinked;

  /// No description provided for @pdfOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get pdfOffline;

  /// No description provided for @pdfLaserActive.
  ///
  /// In en, this message translates to:
  /// **'Laser Spot'**
  String get pdfLaserActive;

  /// No description provided for @pdfPermanentInk.
  ///
  /// In en, this message translates to:
  /// **'Permanent Ink'**
  String get pdfPermanentInk;

  /// No description provided for @pdfStrokeStats.
  ///
  /// In en, this message translates to:
  /// **'{count} strokes · {width}pt'**
  String pdfStrokeStats(int count, int width);

  /// No description provided for @pdfBrushSettings.
  ///
  /// In en, this message translates to:
  /// **'Color & Stroke'**
  String get pdfBrushSettings;

  /// No description provided for @pdfLaserModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Laser Spotlight Mode'**
  String get pdfLaserModeLabel;

  /// No description provided for @pdfInkModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Persistent Annotation Mode'**
  String get pdfInkModeLabel;

  /// No description provided for @pdfTimerLabel.
  ///
  /// In en, this message translates to:
  /// **'Speaker Timer'**
  String get pdfTimerLabel;

  /// No description provided for @pdfCanvasHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe here to draw or highlight on TV'**
  String get pdfCanvasHint;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAi.
  ///
  /// In en, this message translates to:
  /// **'AI & Automation'**
  String get settingsSectionAi;

  /// No description provided for @settingsModelCenter.
  ///
  /// In en, this message translates to:
  /// **'AI Model Center'**
  String get settingsModelCenter;

  /// No description provided for @settingsModelCenterSub.
  ///
  /// In en, this message translates to:
  /// **'Custom API & on-device catalog'**
  String get settingsModelCenterSub;

  /// No description provided for @settingsAiLab.
  ///
  /// In en, this message translates to:
  /// **'On-Device AI Lab'**
  String get settingsAiLab;

  /// No description provided for @settingsAiLabSub.
  ///
  /// In en, this message translates to:
  /// **'Live translate · TV control · Assistant'**
  String get settingsAiLabSub;

  /// No description provided for @settingsSectionLang.
  ///
  /// In en, this message translates to:
  /// **'Language & Preferences'**
  String get settingsSectionLang;

  /// No description provided for @settingsAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get settingsAppLanguage;

  /// No description provided for @settingsFollowSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow System'**
  String get settingsFollowSystem;

  /// No description provided for @settingsSrcLang.
  ///
  /// In en, this message translates to:
  /// **'Source Language'**
  String get settingsSrcLang;

  /// No description provided for @settingsDstLang.
  ///
  /// In en, this message translates to:
  /// **'Target Language'**
  String get settingsDstLang;

  /// No description provided for @settingsAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Auto Detect'**
  String get settingsAutoDetect;

  /// No description provided for @settingsPickSrcTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Source Language'**
  String get settingsPickSrcTitle;

  /// No description provided for @settingsPickDstTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Target Language'**
  String get settingsPickDstTitle;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About & Support'**
  String get settingsSectionAbout;

  /// No description provided for @settingsOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Open Source Libraries'**
  String get settingsOpenSource;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingsPrivacy;

  /// No description provided for @settingsContact.
  ///
  /// In en, this message translates to:
  /// **'Contact Us'**
  String get settingsContact;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About Us'**
  String get settingsAbout;

  /// No description provided for @aiModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Models'**
  String get aiModelsTitle;

  /// No description provided for @aiModelsApiConfig.
  ///
  /// In en, this message translates to:
  /// **'API Config'**
  String get aiModelsApiConfig;

  /// No description provided for @aiModelsAddModel.
  ///
  /// In en, this message translates to:
  /// **'Add Model'**
  String get aiModelsAddModel;

  /// No description provided for @aiModelsSectionEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine & Translation'**
  String get aiModelsSectionEngine;

  /// No description provided for @aiModelsActiveEngine.
  ///
  /// In en, this message translates to:
  /// **'Active AI Engine'**
  String get aiModelsActiveEngine;

  /// No description provided for @aiModelsEngineBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in AI Engine (Ready)'**
  String get aiModelsEngineBuiltIn;

  /// No description provided for @aiModelsEngineCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom API · {model}'**
  String aiModelsEngineCustom(String model);

  /// No description provided for @aiModelsCustomApi.
  ///
  /// In en, this message translates to:
  /// **'Custom LLM API Mode'**
  String get aiModelsCustomApi;

  /// No description provided for @aiModelsCustomApiSub.
  ///
  /// In en, this message translates to:
  /// **'Connect directly to Ollama / LMStudio / DeepSeek or OpenAI APIs.'**
  String get aiModelsCustomApiSub;

  /// No description provided for @aiModelsNativeTrans.
  ///
  /// In en, this message translates to:
  /// **'System Translation Engine'**
  String get aiModelsNativeTrans;

  /// No description provided for @aiModelsNativeTransSub.
  ///
  /// In en, this message translates to:
  /// **'Prefer native translation; reserve local LLM for JS scripting.'**
  String get aiModelsNativeTransSub;

  /// No description provided for @aiModelsSectionCatalog.
  ///
  /// In en, this message translates to:
  /// **'On-Device Model Catalog'**
  String get aiModelsSectionCatalog;

  /// No description provided for @aiModelsDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get aiModelsDownload;

  /// No description provided for @aiModelsDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'Model {name} ({size}) download is hosted on the desktop companion.'**
  String aiModelsDownloadHint(String name, String size);

  /// No description provided for @aiModelsAddHint.
  ///
  /// In en, this message translates to:
  /// **'Recommended: configure LAN Ollama or cloud APIs via \"API Config\".'**
  String get aiModelsAddHint;

  /// No description provided for @aiModelsConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom LLM API Settings'**
  String get aiModelsConfigTitle;

  /// No description provided for @aiModelsConfigSub.
  ///
  /// In en, this message translates to:
  /// **'Supports Ollama / LMStudio / DeepSeek / OpenAI-compatible endpoints'**
  String get aiModelsConfigSub;

  /// No description provided for @aiModelsPresetLabel.
  ///
  /// In en, this message translates to:
  /// **'Provider Preset'**
  String get aiModelsPresetLabel;

  /// No description provided for @aiModelsEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'API Endpoint'**
  String get aiModelsEndpointLabel;

  /// No description provided for @aiModelsModelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model Name'**
  String get aiModelsModelLabel;

  /// No description provided for @aiModelsKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API Key (encrypted)'**
  String get aiModelsKeyLabel;

  /// No description provided for @aiModelsSaveBtn.
  ///
  /// In en, this message translates to:
  /// **'Save Configuration'**
  String get aiModelsSaveBtn;

  /// No description provided for @aiModelsSavedToast.
  ///
  /// In en, this message translates to:
  /// **'LLM API configuration saved securely'**
  String get aiModelsSavedToast;

  /// No description provided for @aiModelsSyncedFrom.
  ///
  /// In en, this message translates to:
  /// **'Synced from desktop host \"{name}\"'**
  String aiModelsSyncedFrom(String name);

  /// No description provided for @aiLabTitle.
  ///
  /// In en, this message translates to:
  /// **'On-Device AI Lab'**
  String get aiLabTitle;

  /// No description provided for @aiAssistantTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Assistant'**
  String get aiAssistantTitle;

  /// No description provided for @aiLabEngineReadyBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in AI Engine Ready (Instant Response)'**
  String get aiLabEngineReadyBuiltIn;

  /// No description provided for @aiLabEngineReadyCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom LLM API Ready ({model})'**
  String aiLabEngineReadyCustom(String model);

  /// No description provided for @aiLabTabTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get aiLabTabTranslate;

  /// No description provided for @aiLabTabControl.
  ///
  /// In en, this message translates to:
  /// **'TV Control'**
  String get aiLabTabControl;

  /// No description provided for @aiLabTabAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get aiLabTabAssistant;

  /// No description provided for @aiLabFrom.
  ///
  /// In en, this message translates to:
  /// **'From: {lang}'**
  String aiLabFrom(String lang);

  /// No description provided for @aiLabTo.
  ///
  /// In en, this message translates to:
  /// **'To: {lang}'**
  String aiLabTo(String lang);

  /// No description provided for @aiLabPromptTrans1.
  ///
  /// In en, this message translates to:
  /// **'Translate: \'Hello world\''**
  String get aiLabPromptTrans1;

  /// No description provided for @aiLabPromptTrans2.
  ///
  /// In en, this message translates to:
  /// **'Translate: \'Enjoy the movie\''**
  String get aiLabPromptTrans2;

  /// No description provided for @aiLabPromptTrans3.
  ///
  /// In en, this message translates to:
  /// **'Translate: \'See you soon\''**
  String get aiLabPromptTrans3;

  /// No description provided for @aiLabPromptCtrl1.
  ///
  /// In en, this message translates to:
  /// **'Open TV browser'**
  String get aiLabPromptCtrl1;

  /// No description provided for @aiLabPromptCtrl2.
  ///
  /// In en, this message translates to:
  /// **'Volume up twice'**
  String get aiLabPromptCtrl2;

  /// No description provided for @aiLabPromptCtrl3.
  ///
  /// In en, this message translates to:
  /// **'Mute and pause'**
  String get aiLabPromptCtrl3;

  /// No description provided for @aiLabPromptAsst1.
  ///
  /// In en, this message translates to:
  /// **'Recommend a sci-fi film'**
  String get aiLabPromptAsst1;

  /// No description provided for @aiLabPromptAsst2.
  ///
  /// In en, this message translates to:
  /// **'How to pair TV?'**
  String get aiLabPromptAsst2;

  /// No description provided for @aiLabPromptAsst3.
  ///
  /// In en, this message translates to:
  /// **'List TV features'**
  String get aiLabPromptAsst3;

  /// No description provided for @aiLabInputHint.
  ///
  /// In en, this message translates to:
  /// **'Enter text to translate with on-device AI...'**
  String get aiLabInputHint;

  /// No description provided for @aiLabStartBtn.
  ///
  /// In en, this message translates to:
  /// **'Start AI Generation'**
  String get aiLabStartBtn;

  /// No description provided for @aiLabDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Note: AI output is generated locally for reference only.'**
  String get aiLabDisclaimer;

  /// No description provided for @aiLabEmptyChatHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a quick prompt or ask {name}'**
  String aiLabEmptyChatHint(String name);

  /// No description provided for @aiLabChatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get aiLabChatInputHint;

  /// No description provided for @watchPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Wearable & Hardware'**
  String get watchPageTitle;

  /// No description provided for @watchHintIos.
  ///
  /// In en, this message translates to:
  /// **'Keep this app open while using your Watch.'**
  String get watchHintIos;

  /// No description provided for @watchHintOther.
  ///
  /// In en, this message translates to:
  /// **'Keep your phone and TV on the same Wi-Fi.'**
  String get watchHintOther;

  /// No description provided for @watchSyncEngineIos.
  ///
  /// In en, this message translates to:
  /// **'WATCH SYNC ENGINE'**
  String get watchSyncEngineIos;

  /// No description provided for @watchSyncEngineOther.
  ///
  /// In en, this message translates to:
  /// **'CROSS-PLATFORM ENGINE'**
  String get watchSyncEngineOther;

  /// No description provided for @watchTvLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'TV HARDWARE LINK'**
  String get watchTvLinkTitle;

  /// No description provided for @watchTvLinkConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected · {name}'**
  String watchTvLinkConnected(String name);

  /// No description provided for @watchTvLinkOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · Tap for pairing guide'**
  String get watchTvLinkOffline;

  /// No description provided for @watchLatestAction.
  ///
  /// In en, this message translates to:
  /// **'LATEST ACTION'**
  String get watchLatestAction;

  /// No description provided for @watchActionsProgress.
  ///
  /// In en, this message translates to:
  /// **'Actions {count}/{target}'**
  String watchActionsProgress(int count, int target);

  /// No description provided for @watchWaitingSignal.
  ///
  /// In en, this message translates to:
  /// **'Waiting for next gesture or button event...'**
  String get watchWaitingSignal;

  /// No description provided for @watchGoalDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Interaction Goal'**
  String get watchGoalDialogTitle;

  /// No description provided for @watchGoalDialogDesc.
  ///
  /// In en, this message translates to:
  /// **'Track daily watch gestures and remote interactions.'**
  String get watchGoalDialogDesc;

  /// No description provided for @watchGoalSave.
  ///
  /// In en, this message translates to:
  /// **'Save Goal'**
  String get watchGoalSave;

  /// No description provided for @watchGesturesTitleIos.
  ///
  /// In en, this message translates to:
  /// **'Apple Watch Gestures'**
  String get watchGesturesTitleIos;

  /// No description provided for @watchGesturesTitleOther.
  ///
  /// In en, this message translates to:
  /// **'Low-Latency LAN Link'**
  String get watchGesturesTitleOther;

  /// No description provided for @watchActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get watchActive;

  /// No description provided for @watchMetricLatency.
  ///
  /// In en, this message translates to:
  /// **'Latency'**
  String get watchMetricLatency;

  /// No description provided for @watchMetricProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get watchMetricProtocol;

  /// No description provided for @watchMetricSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get watchMetricSync;

  /// No description provided for @watchMetricFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get watchMetricFull;

  /// No description provided for @watchGesturesDescIos.
  ///
  /// In en, this message translates to:
  /// **'Use Digital Crown to switch channels, double-tap to confirm, or shake to refresh.'**
  String get watchGesturesDescIos;

  /// No description provided for @watchGesturesDescOther.
  ///
  /// In en, this message translates to:
  /// **'Direct BouncyCastle TLS 1.2 PSK link with NsdManager auto discovery.'**
  String get watchGesturesDescOther;

  /// No description provided for @watchEcosystemTitle.
  ///
  /// In en, this message translates to:
  /// **'Ecosystem Apps'**
  String get watchEcosystemTitle;

  /// No description provided for @watchQuickLaunch.
  ///
  /// In en, this message translates to:
  /// **'Quick Launch'**
  String get watchQuickLaunch;

  /// No description provided for @watchRadarTitle.
  ///
  /// In en, this message translates to:
  /// **'mDNS Zero-Config Radar'**
  String get watchRadarTitle;

  /// No description provided for @watchRadarDesc.
  ///
  /// In en, this message translates to:
  /// **'Supports Apple TV, Windows / Mac hosts & Tanghulu TV/Browser.'**
  String get watchRadarDesc;

  /// No description provided for @macAirPlayDirect.
  ///
  /// In en, this message translates to:
  /// **'AirPlay Direct'**
  String get macAirPlayDirect;

  /// No description provided for @macPlayingStatus.
  ///
  /// In en, this message translates to:
  /// **'Playing · Native macOS AirPlay Audio'**
  String get macPlayingStatus;

  /// No description provided for @macIdleStatus.
  ///
  /// In en, this message translates to:
  /// **'macOS Native AirPlay Media Control'**
  String get macIdleStatus;

  /// No description provided for @macZeroInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Native macOS AirPlay · 100% Zero-Install'**
  String get macZeroInstallHint;

  /// No description provided for @macHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'macOS Native AirPlay'**
  String get macHelpTitle;

  /// No description provided for @macHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Enable the built-in receiver on your Mac:\n\nSystem Settings → General → AirDrop & Handoff → turn on AirPlay Receiver to control playback and volume.'**
  String get macHelpBody;

  /// No description provided for @desktopHostLinked.
  ///
  /// In en, this message translates to:
  /// **'{os} Host Linked'**
  String desktopHostLinked(String os);

  /// No description provided for @desktopTabTouch.
  ///
  /// In en, this message translates to:
  /// **'Touch'**
  String get desktopTabTouch;

  /// No description provided for @desktopTabKeys.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get desktopTabKeys;

  /// No description provided for @desktopTabPanel.
  ///
  /// In en, this message translates to:
  /// **'Panel'**
  String get desktopTabPanel;

  /// No description provided for @desktopTabView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get desktopTabView;

  /// No description provided for @desktopTabChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get desktopTabChat;

  /// No description provided for @desktopTrackpadHint.
  ///
  /// In en, this message translates to:
  /// **'Trackpad · 1-finger move/click · 2-finger scroll/right-click'**
  String get desktopTrackpadHint;

  /// No description provided for @desktopActionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get desktopActionBack;

  /// No description provided for @desktopActionPlayPause.
  ///
  /// In en, this message translates to:
  /// **'Play/Pause'**
  String get desktopActionPlayPause;

  /// No description provided for @desktopActionDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get desktopActionDesktop;

  /// No description provided for @desktopTelemetryTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Telemetry'**
  String get desktopTelemetryTitle;

  /// No description provided for @desktopBatteryCharging.
  ///
  /// In en, this message translates to:
  /// **'Charging {percent}%'**
  String desktopBatteryCharging(int percent);

  /// No description provided for @desktopBatteryLevel.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%'**
  String desktopBatteryLevel(int percent);

  /// No description provided for @desktopCpuLoad.
  ///
  /// In en, this message translates to:
  /// **'CPU Load'**
  String get desktopCpuLoad;

  /// No description provided for @desktopMemory.
  ///
  /// In en, this message translates to:
  /// **'RAM ({percent}%)'**
  String desktopMemory(int percent);

  /// No description provided for @desktopDiskFree.
  ///
  /// In en, this message translates to:
  /// **'Disk Free'**
  String get desktopDiskFree;

  /// No description provided for @desktopNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get desktopNetwork;

  /// No description provided for @desktopActiveApp.
  ///
  /// In en, this message translates to:
  /// **'Active app: {app}'**
  String desktopActiveApp(String app);

  /// No description provided for @desktopDefaultApp.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get desktopDefaultApp;

  /// No description provided for @desktopUptime.
  ///
  /// In en, this message translates to:
  /// **'Up {hours}h{minutes}m'**
  String desktopUptime(int hours, int minutes);

  /// No description provided for @desktopAudioDisplay.
  ///
  /// In en, this message translates to:
  /// **'Audio & Display'**
  String get desktopAudioDisplay;

  /// No description provided for @desktopMutedRestore.
  ///
  /// In en, this message translates to:
  /// **'Muted · Restore'**
  String get desktopMutedRestore;

  /// No description provided for @desktopMuteAll.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get desktopMuteAll;

  /// No description provided for @desktopPowerTitle.
  ///
  /// In en, this message translates to:
  /// **'Power & Display'**
  String get desktopPowerTitle;

  /// No description provided for @desktopPowerLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get desktopPowerLock;

  /// No description provided for @desktopPowerDisplaySleep.
  ///
  /// In en, this message translates to:
  /// **'Display Off'**
  String get desktopPowerDisplaySleep;

  /// No description provided for @desktopPowerSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get desktopPowerSleep;

  /// No description provided for @desktopPowerReboot.
  ///
  /// In en, this message translates to:
  /// **'Reboot'**
  String get desktopPowerReboot;

  /// No description provided for @desktopPowerShutdown.
  ///
  /// In en, this message translates to:
  /// **'Shutdown'**
  String get desktopPowerShutdown;

  /// No description provided for @desktopConfirmSleepTitle.
  ///
  /// In en, this message translates to:
  /// **'Put computer to sleep?'**
  String get desktopConfirmSleepTitle;

  /// No description provided for @desktopConfirmSleepMsg.
  ///
  /// In en, this message translates to:
  /// **'The desktop host will pause while sleeping until woken up.'**
  String get desktopConfirmSleepMsg;

  /// No description provided for @desktopConfirmRebootTitle.
  ///
  /// In en, this message translates to:
  /// **'Reboot computer now?'**
  String get desktopConfirmRebootTitle;

  /// No description provided for @desktopConfirmRebootMsg.
  ///
  /// In en, this message translates to:
  /// **'Unsaved files may be lost during restart.'**
  String get desktopConfirmRebootMsg;

  /// No description provided for @desktopConfirmShutdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Shut down computer now?'**
  String get desktopConfirmShutdownTitle;

  /// No description provided for @desktopConfirmShutdownMsg.
  ///
  /// In en, this message translates to:
  /// **'The computer will go offline immediately.'**
  String get desktopConfirmShutdownMsg;

  /// No description provided for @desktopConfirmExec.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get desktopConfirmExec;

  /// No description provided for @desktopClipboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Clipboard & Quick Actions'**
  String get desktopClipboardTitle;

  /// No description provided for @desktopPushClipboard.
  ///
  /// In en, this message translates to:
  /// **'Send Clipboard'**
  String get desktopPushClipboard;

  /// No description provided for @desktopPullClipboard.
  ///
  /// In en, this message translates to:
  /// **'Get Clipboard'**
  String get desktopPullClipboard;

  /// No description provided for @desktopSyncAiConfig.
  ///
  /// In en, this message translates to:
  /// **'Sync Desktop AI Config'**
  String get desktopSyncAiConfig;

  /// No description provided for @desktopMonitorWaiting.
  ///
  /// In en, this message translates to:
  /// **'Establishing secure stream...'**
  String get desktopMonitorWaiting;

  /// No description provided for @desktopMonitorTapToStart.
  ///
  /// In en, this message translates to:
  /// **'Tap below to start screen monitor'**
  String get desktopMonitorTapToStart;

  /// No description provided for @desktopDirectTouchOn.
  ///
  /// In en, this message translates to:
  /// **'Direct Touch: ON'**
  String get desktopDirectTouchOn;

  /// No description provided for @desktopViewOnly.
  ///
  /// In en, this message translates to:
  /// **'View Only'**
  String get desktopViewOnly;

  /// No description provided for @desktopSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Snapshot'**
  String get desktopSnapshot;

  /// No description provided for @desktopSnapshotSaved.
  ///
  /// In en, this message translates to:
  /// **'Snapshot saved to Photos'**
  String get desktopSnapshotSaved;

  /// No description provided for @desktopSnapshotFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save snapshot'**
  String get desktopSnapshotFailed;

  /// No description provided for @scannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan Pairing QR'**
  String get scannerTitle;

  /// No description provided for @scannerPasteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste URL'**
  String get scannerPasteTooltip;

  /// No description provided for @scannerPasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste Pairing URL'**
  String get scannerPasteTitle;

  /// No description provided for @scannerPasteHint.
  ///
  /// In en, this message translates to:
  /// **'hsbremote://pair?... or hsbremote://desktop?...'**
  String get scannerPasteHint;

  /// No description provided for @scannerHint.
  ///
  /// In en, this message translates to:
  /// **'Point camera at the QR code on Tanghulu TV Browser or Desktop Host'**
  String get scannerHint;

  /// No description provided for @scannerInvalidQr.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized pairing QR: {raw}'**
  String scannerInvalidQr(String raw);

  /// No description provided for @deviceKindAppleTv.
  ///
  /// In en, this message translates to:
  /// **'Apple TV Native'**
  String get deviceKindAppleTv;

  /// No description provided for @deviceKindAndroidTv.
  ///
  /// In en, this message translates to:
  /// **'Android TV'**
  String get deviceKindAndroidTv;

  /// No description provided for @deviceKindBrowserTv.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu TV Browser'**
  String get deviceKindBrowserTv;

  /// No description provided for @deviceKindMacAirPlay.
  ///
  /// In en, this message translates to:
  /// **'Mac AirPlay'**
  String get deviceKindMacAirPlay;

  /// No description provided for @deviceKindDesktopHost.
  ///
  /// In en, this message translates to:
  /// **'Desktop Host'**
  String get deviceKindDesktopHost;

  /// No description provided for @scannerPairFailed.
  ///
  /// In en, this message translates to:
  /// **'Invalid pairing data or connection failed'**
  String get scannerPairFailed;

  /// No description provided for @settingsOpenSourceSub.
  ///
  /// In en, this message translates to:
  /// **'Flutter · BouncyCastle · cryptography, etc.'**
  String get settingsOpenSourceSub;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu Remote Version'**
  String get settingsVersionLabel;

  /// No description provided for @settingsFooterArchitecture.
  ///
  /// In en, this message translates to:
  /// **'Flutter Cross-Platform · Adaptive Dual-Pane Layout'**
  String get settingsFooterArchitecture;

  /// No description provided for @langNameChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get langNameChinese;

  /// No description provided for @langNameEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langNameEnglish;

  /// No description provided for @langNameJapanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get langNameJapanese;

  /// No description provided for @langNameKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get langNameKorean;

  /// No description provided for @langNameFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get langNameFrench;

  /// No description provided for @langNameGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get langNameGerman;

  /// No description provided for @langNameSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get langNameSpanish;

  /// No description provided for @langNameRussian.
  ///
  /// In en, this message translates to:
  /// **'Russian'**
  String get langNameRussian;

  /// No description provided for @contactIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Official Support & Community'**
  String get contactIntroTitle;

  /// No description provided for @contactIntroSub.
  ///
  /// In en, this message translates to:
  /// **'Feedback, tvOS browser suggestions, or open-source collaboration.'**
  String get contactIntroSub;

  /// No description provided for @contactOfficialWebsite.
  ///
  /// In en, this message translates to:
  /// **'Official Website'**
  String get contactOfficialWebsite;

  /// No description provided for @contactTelegramGroup.
  ///
  /// In en, this message translates to:
  /// **'Telegram Group'**
  String get contactTelegramGroup;

  /// No description provided for @contactSupportEmail.
  ///
  /// In en, this message translates to:
  /// **'Support Email'**
  String get contactSupportEmail;

  /// No description provided for @contactGitHubRepo.
  ///
  /// In en, this message translates to:
  /// **'GitHub Repository'**
  String get contactGitHubRepo;

  /// No description provided for @contactFooterHint.
  ///
  /// In en, this message translates to:
  /// **'Tap any channel to open directly or copy contact address.'**
  String get contactFooterHint;

  /// No description provided for @contactCopiedToast.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard: {value}'**
  String contactCopiedToast(String value);

  /// No description provided for @contactAlertAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get contactAlertAddressLabel;

  /// No description provided for @contactCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy Address'**
  String get contactCopyAddress;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'Smart interactive companion bridging wrist and palm.'**
  String get aboutTagline;

  /// No description provided for @aboutVersionBadge.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersionBadge(String version);

  /// No description provided for @aboutVersionCopied.
  ///
  /// In en, this message translates to:
  /// **'Version copied to clipboard'**
  String get aboutVersionCopied;

  /// No description provided for @aboutCopyright.
  ///
  /// In en, this message translates to:
  /// **'Copyright © 2026 THL. All rights reserved.'**
  String get aboutCopyright;

  /// No description provided for @aboutHighlightsHeader.
  ///
  /// In en, this message translates to:
  /// **'CORE ARCHITECTURE'**
  String get aboutHighlightsHeader;

  /// No description provided for @aboutFeature1Title.
  ///
  /// In en, this message translates to:
  /// **'Native Companion & AirPlay Bridge'**
  String get aboutFeature1Title;

  /// No description provided for @aboutFeature1Detail.
  ///
  /// In en, this message translates to:
  /// **'SRP authentication with Apple TV, Android TV, zero-config Mac media bridge & Tanghulu TV Browser.'**
  String get aboutFeature1Detail;

  /// No description provided for @aboutFeature2Title.
  ///
  /// In en, this message translates to:
  /// **'On-Device & Cloud AI Synergy'**
  String get aboutFeature2Title;

  /// No description provided for @aboutFeature2Detail.
  ///
  /// In en, this message translates to:
  /// **'Local/LAN custom LLM API and real-time bilingual translation with zero-cloud privacy protection.'**
  String get aboutFeature2Detail;

  /// No description provided for @aboutFeature3Title.
  ///
  /// In en, this message translates to:
  /// **'Dual-Platform Adaptive Layout'**
  String get aboutFeature3Title;

  /// No description provided for @aboutFeature3Detail.
  ///
  /// In en, this message translates to:
  /// **'Flutter responsive dual-pane layout for Android & iOS, optimized for compact and wide screens.'**
  String get aboutFeature3Detail;

  /// No description provided for @aboutLocalFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Local-First Privacy Guarantee'**
  String get aboutLocalFirstTitle;

  /// No description provided for @aboutLocalFirstDetail.
  ///
  /// In en, this message translates to:
  /// **'Zero telemetry, zero cloud accounts. All commands stay 100% on your local network.'**
  String get aboutLocalFirstDetail;

  /// No description provided for @privacyBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Tanghulu Remote Privacy Policy'**
  String get privacyBannerTitle;

  /// No description provided for @privacyBannerSub.
  ///
  /// In en, this message translates to:
  /// **'Zero cloud uploads. 100% local area network direct communication.'**
  String get privacyBannerSub;

  /// No description provided for @privacyClause1Title.
  ///
  /// In en, this message translates to:
  /// **'1. Data Collection & Usage'**
  String get privacyClause1Title;

  /// No description provided for @privacyClause1Body.
  ///
  /// In en, this message translates to:
  /// **'This app operates as a remote control and motion tracker companion. We solemnly promise that this app does NOT collect, store, or upload any of your personal identifiable information.\nAll control communications are transmitted directly between your devices over your local area network.'**
  String get privacyClause1Body;

  /// No description provided for @privacyClause2Title.
  ///
  /// In en, this message translates to:
  /// **'2. Permissions Description'**
  String get privacyClause2Title;

  /// No description provided for @privacyClause2Body.
  ///
  /// In en, this message translates to:
  /// **'• Local Network: Used strictly to discover and connect to smart TV or large display devices within your local network.\n• Camera: Used solely to scan pairing QR codes on the TV screen.\n• Microphone & Speech: Used only when you actively invoke voice assistant commands.'**
  String get privacyClause2Body;

  /// No description provided for @privacyClause3Title.
  ///
  /// In en, this message translates to:
  /// **'3. Information Sharing'**
  String get privacyClause3Title;

  /// No description provided for @privacyClause3Body.
  ///
  /// In en, this message translates to:
  /// **'We do not share any data with third parties. All processing is handled locally on-device.'**
  String get privacyClause3Body;

  /// No description provided for @privacyClause4Title.
  ///
  /// In en, this message translates to:
  /// **'4. Contact Us'**
  String get privacyClause4Title;

  /// No description provided for @privacyClause4Body.
  ///
  /// In en, this message translates to:
  /// **'If you have any questions, please contact developer support via Settings -> Contact Us.'**
  String get privacyClause4Body;

  /// No description provided for @ossBannerHeader.
  ///
  /// In en, this message translates to:
  /// **'INTEGRATED COMPONENTS ({count} ITEMS)'**
  String ossBannerHeader(int count);

  /// No description provided for @ossBannerSub.
  ///
  /// In en, this message translates to:
  /// **'Strictly adheres to open-source licenses for secure communications & cross-platform UI.'**
  String get ossBannerSub;

  /// No description provided for @ossLicenseDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'License Details'**
  String get ossLicenseDetailsTitle;

  /// No description provided for @ossAuthorLabel.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get ossAuthorLabel;

  /// No description provided for @ossVisitProject.
  ///
  /// In en, this message translates to:
  /// **'Visit Project Page'**
  String get ossVisitProject;

  /// No description provided for @ossDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get ossDone;

  /// No description provided for @ossSummaryFlutter.
  ///
  /// In en, this message translates to:
  /// **'Google\'s cross-platform UI toolkit powering Android & iOS with a unified experience.'**
  String get ossSummaryFlutter;

  /// No description provided for @ossSummaryBouncyCastle.
  ///
  /// In en, this message translates to:
  /// **'Battle-tested Java TLS 1.2 PSK & cryptography library securing direct TV connections.'**
  String get ossSummaryBouncyCastle;

  /// No description provided for @ossSummaryProvider.
  ///
  /// In en, this message translates to:
  /// **'Recommended lightweight reactive state management and DI package for Flutter.'**
  String get ossSummaryProvider;

  /// No description provided for @ossSummaryCryptography.
  ///
  /// In en, this message translates to:
  /// **'Modern end-to-end cryptography primitives including ChaCha20-Poly1305 and Curve25519.'**
  String get ossSummaryCryptography;

  /// No description provided for @ossSummaryPointyCastle.
  ///
  /// In en, this message translates to:
  /// **'Pure Dart cryptography library powering SRP-6a and local RSA-2048 cert generation.'**
  String get ossSummaryPointyCastle;

  /// No description provided for @ossSummaryHttp.
  ///
  /// In en, this message translates to:
  /// **'Official Dart asynchronous HTTP client for custom LLM APIs and local requests.'**
  String get ossSummaryHttp;

  /// No description provided for @ossSummaryMobileScanner.
  ///
  /// In en, this message translates to:
  /// **'High-performance cross-platform QR scanner powered by CameraX and AVFoundation.'**
  String get ossSummaryMobileScanner;

  /// No description provided for @ossSummarySharedPrefs.
  ///
  /// In en, this message translates to:
  /// **'Cross-platform persistent key-value store for language preferences and settings.'**
  String get ossSummarySharedPrefs;

  /// No description provided for @ossSummarySecureStorage.
  ///
  /// In en, this message translates to:
  /// **'Encrypted keystore/keychain storage protecting device pairing keys.'**
  String get ossSummarySecureStorage;

  /// No description provided for @touchpadDraggingHint.
  ///
  /// In en, this message translates to:
  /// **'Dragging window / text (release to drop)'**
  String get touchpadDraggingHint;

  /// No description provided for @touchpadMiddleClick.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get touchpadMiddleClick;

  /// No description provided for @touchpadKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get touchpadKeyboard;

  /// No description provided for @desktopKeyUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get desktopKeyUndo;

  /// No description provided for @desktopKeyCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get desktopKeyCopy;

  /// No description provided for @desktopKeyPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get desktopKeyPaste;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
