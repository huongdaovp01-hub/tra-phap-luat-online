import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home_shell.dart';
import 'services/api_client.dart';
import 'state/chat_provider.dart';
import 'state/domains_provider.dart';
import 'state/settings_provider.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(TraCuuPhapLuatApp(prefs: prefs));
}

class TraCuuPhapLuatApp extends StatefulWidget {
  final SharedPreferences? prefs;
  final LegalApiClient? apiClientOverride;

  const TraCuuPhapLuatApp({
    super.key,
    this.prefs,
    this.apiClientOverride,
  });

  @override
  State<TraCuuPhapLuatApp> createState() => _TraCuuPhapLuatAppState();
}

class _TraCuuPhapLuatAppState extends State<TraCuuPhapLuatApp> {
  late final SettingsProvider _settingsProvider;
  late final LegalApiClient _apiClient;
  late final bool _ownsApiClient;
  late final DomainsProvider _domainsProvider;
  late final ChatProvider _chatProvider;

  @override
  void initState() {
    super.initState();
    _settingsProvider = SettingsProvider(prefs: widget.prefs);
    _ownsApiClient = widget.apiClientOverride == null;
    _apiClient = widget.apiClientOverride ??
        LegalApiClient(baseUrl: _settingsProvider.apiBaseUrl);
    _domainsProvider = DomainsProvider(_apiClient);
    _chatProvider = ChatProvider(_apiClient, prefs: widget.prefs);

    _settingsProvider.addListener(_syncApiBaseUrl);

    if (widget.prefs == null) {
      _settingsProvider.load().then((_) {
        _syncApiBaseUrl();
        _domainsProvider.loadDomains();
      });
      _chatProvider.load();
    } else {
      _domainsProvider.loadDomains();
    }
  }

  void _syncApiBaseUrl() {
    _apiClient.updateBaseUrl(_settingsProvider.apiBaseUrl);
  }

  @override
  void dispose() {
    _settingsProvider.removeListener(_syncApiBaseUrl);
    _chatProvider.dispose();
    _domainsProvider.dispose();
    _settingsProvider.dispose();
    if (_ownsApiClient) {
      _apiClient.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<LegalApiClient>.value(value: _apiClient),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: _settingsProvider,
        ),
        ChangeNotifierProvider<DomainsProvider>.value(
          value: _domainsProvider,
        ),
        ChangeNotifierProvider<ChatProvider>.value(value: _chatProvider),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: 'Tra Pháp Luật Online',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
