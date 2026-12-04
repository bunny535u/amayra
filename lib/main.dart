import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/chat_screen.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await StorageService.init();
  runApp(AmayraApp(storage: storage));
}

class AmayraApp extends StatefulWidget {
  final StorageService storage;
  const AmayraApp({super.key, required this.storage});

  @override
  State<AmayraApp> createState() => _AmayraAppState();
}

class _AmayraAppState extends State<AmayraApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.storage.themeMode;
  }

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF6C63FF);

    final darkScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.dark,
      surface: const Color(0xFF0A0A0E),
    );

    final lightScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Amayra AI',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: lightScheme,
        textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkScheme,
        scaffoldBackgroundColor: const Color(0xFF0A0A0E),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          ThemeData.dark().textTheme,
        ),
      ),
      home: ChatScreen(
        storage: widget.storage,
        onThemeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}
