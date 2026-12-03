import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

import 'services/auth_store.dart';
import 'services/asset_store.dart';
import 'services/locale_store.dart';
import 'services/ticket_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize application stores
  final tickets = TicketStore();
  final auth = AuthStore();
  final assets = AssetStore();
  final locale = LocaleStore();

  // Load existing application data
  await Future.wait([
    tickets.load(),
    auth.load(),
    assets.load(),
    locale.load(),
  ]);

  runApp(
    HelpdeskApp(
      tickets: tickets,
      auth: auth,
      assets: assets,
      locale: locale,
    ),
  );
}

class HelpdeskApp extends StatefulWidget {
  const HelpdeskApp({
    super.key,
    required this.tickets,
    required this.auth,
    required this.assets,
    required this.locale,
  });

  final TicketStore tickets;
  final AuthStore auth;
  final AssetStore assets;
  final LocaleStore locale;

  @override
  State<HelpdeskApp> createState() => _HelpdeskAppState();
}

class _HelpdeskAppState extends State<HelpdeskApp> {
  @override
  void initState() {
    super.initState();

    widget.auth.addListener(refresh);
    widget.locale.addListener(refresh);
  }

  @override
  void dispose() {
    widget.auth.removeListener(refresh);
    widget.locale.removeListener(refresh);

    super.dispose();
  }

  void refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF006B5F);

    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: widget.locale.isArabic
          ? 'مركز الدعم'
          : 'Helpdesk Center',

      locale: Locale(widget.locale.languageCode),

      builder: (context, child) {
        return Directionality(
          textDirection: widget.locale.isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: child!,
        );
      },

      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
        ),
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),

      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),

      themeMode: ThemeMode.system,

      home: widget.auth.currentUser == null
          ? LoginScreen(
              auth: widget.auth,
              locale: widget.locale,
            )
          : HomeScreen(
              store: widget.tickets,
              auth: widget.auth,
              assets: widget.assets,
              locale: widget.locale,
            ),
    );
  }
}
