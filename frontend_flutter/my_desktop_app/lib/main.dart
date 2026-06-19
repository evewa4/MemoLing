import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart' as material;
import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path/path.dart' as p;
import 'providers/app_provider.dart';
import 'pages/shell_page.dart';
import 'services/api_service.dart';

Process? _backendProcess;
bool _backendStartedByUs = false;
final ValueNotifier<bool> backendAvailable = ValueNotifier<bool>(false);

Future<void> _startBackend() async {
  try {
    final socket = await Socket.connect('localhost', 3000, timeout: const Duration(seconds: 1));
    socket.destroy();
    backendAvailable.value = true;
    return;
  } catch (_) {}

  final exeDir = p.dirname(Platform.resolvedExecutable);
  final backendPath = p.join(exeDir, 'language_learning_backend.exe');

  if (!File(backendPath).existsSync()) {
    backendAvailable.value = false;
    return;
  }

  _backendProcess = await Process.start(
    backendPath,
    [],
    workingDirectory: exeDir,
    mode: ProcessStartMode.normal,
  );
  _backendStartedByUs = true;

  for (int i = 0; i < 30; i++) {
    await Future.delayed(const Duration(milliseconds: 200));
    try {
      final socket = await Socket.connect('localhost', 3000, timeout: const Duration(seconds: 1));
      socket.destroy();
      backendAvailable.value = true;
      return;
    } catch (_) {}
  }
  backendAvailable.value = false;
}

Future<void> _shutdownBackend() async {
  if (!_backendStartedByUs || _backendProcess == null) return;
  try {
    await ApiService().shutdown();
  } catch (_) {}
  await Future.delayed(const Duration(milliseconds: 300));
  try {
    _backendProcess?.kill();
  } catch (_) {}
  _backendProcess = null;
  _backendStartedByUs = false;
}

void main() async {
  material.WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final windowOptions = const WindowOptions(
    size: Size(1280, 720),
    minimumSize: Size(800, 500),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
    title: '记译 MemoLing',
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(MyApp());

  unawaited(_startBackend());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WindowListener {
  late AppProvider _appProvider;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.setPreventClose(true);
    _appProvider = AppProvider();
    _appProvider.setBackendAvailable(backendAvailable.value);
    backendAvailable.addListener(_onBackendAvailableChanged);
  }

  void _onBackendAvailableChanged() {
    _appProvider.setBackendAvailable(backendAvailable.value);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    backendAvailable.removeListener(_onBackendAvailableChanged);
    _appProvider.dispose();
    super.dispose();
  }

  @override
  void onWindowClose() async {
    await windowManager.hide();
    await _shutdownBackend();
    await windowManager.destroy();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppProvider>.value(
      value: _appProvider,
      child: Consumer<AppProvider>(
        builder: (context, provider, child) {
          return FluentApp(
            title: '记译 MemoLing',
            debugShowCheckedModeBanner: false,
            theme: FluentThemeData(
              brightness: Brightness.light,
              accentColor: Colors.blue,
              visualDensity: VisualDensity.standard,
              fontFamily: 'Microsoft YaHei',
            ),
            darkTheme: FluentThemeData(
              brightness: Brightness.dark,
              accentColor: Colors.blue,
              visualDensity: VisualDensity.standard,
              fontFamily: 'Microsoft YaHei',
            ),
            themeMode: provider.themeMode == material.ThemeMode.dark
                ? ThemeMode.dark
                : ThemeMode.light,
            home: const ShellPage(),
          );
        },
      ),
    );
  }
}
