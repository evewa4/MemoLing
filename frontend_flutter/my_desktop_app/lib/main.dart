import 'dart:io';
import 'package:flutter/material.dart' as material;
import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;
import 'package:path/path.dart' as p;
import 'providers/app_provider.dart';
import 'pages/home_page.dart';

Process? _backendProcess;
bool _backendStartedByUs = false;
final ValueNotifier<bool> backendAvailable = ValueNotifier<bool>(false);

Future<bool> _ensureBackendRunning() async {
  // Check if backend is already running
  try {
    final socket = await Socket.connect('localhost', 3000, timeout: const Duration(seconds: 1));
    socket.destroy();
    backendAvailable.value = true;
    return true; // Backend already running
  } catch (_) {}

  // Find backend exe relative to current executable
  final exeDir = p.dirname(Platform.resolvedExecutable);
  final backendPath = p.join(exeDir, 'language_learning_backend.exe');

  if (!File(backendPath).existsSync()) {
    backendAvailable.value = false;
    return false;
  }

  // Start backend with hidden console window
  _backendProcess = await Process.start(
    backendPath,
    [],
    workingDirectory: exeDir,
    mode: ProcessStartMode.detached,
  );
  _backendStartedByUs = true;

  // Wait for backend to be ready
  for (int i = 0; i < 30; i++) {
    await Future.delayed(const Duration(milliseconds: 200));
    try {
      final socket = await Socket.connect('localhost', 3000, timeout: const Duration(seconds: 1));
      socket.destroy();
      backendAvailable.value = true;
      return true;
    } catch (_) {}
  }

  backendAvailable.value = false;
  return false;
}

void main() async {
  material.WidgetsFlutterBinding.ensureInitialized();

  final backendReady = await _ensureBackendRunning();

  await windowManager.ensureInitialized();

  WindowOptions windowOptions = const WindowOptions(
    size: Size(1280, 720),
    minimumSize: Size(800, 500),
    center: true,
    backgroundColor: material.Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
    title: '记译 MemoLing',
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await acrylic.Window.initialize();
    await acrylic.Window.setEffect(
      effect: acrylic.WindowEffect.acrylic,
      color: const material.Color(0xDDFAFAFF),
    );
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(MyApp(backendReady: backendReady));
}

class MyApp extends StatefulWidget {
  final bool backendReady;

  const MyApp({super.key, required this.backendReady});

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
    _appProvider.setBackendAvailable(widget.backendReady);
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
    if (_backendStartedByUs && _backendProcess != null) {
      try {
        _backendProcess!.kill();
      } catch (_) {
        // Process might have already exited
      }
      _backendProcess = null;
      _backendStartedByUs = false;
    }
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
              fontFamily: 'Segoe UI Variable',
            ),
            darkTheme: FluentThemeData(
              brightness: Brightness.dark,
              accentColor: Colors.blue,
              visualDensity: VisualDensity.standard,
              fontFamily: 'Segoe UI Variable',
            ),
            themeMode: provider.themeMode == material.ThemeMode.dark
                ? ThemeMode.dark
                : ThemeMode.light,
            home: const HomePage(),
          );
        },
      ),
    );
  }
}
