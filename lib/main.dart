import 'package:flutter/material.dart';
import 'pages/homepage.dart';

void main() {
  runApp(const AITextDetectorApp());
}

class AITextDetectorApp extends StatelessWidget {
  const AITextDetectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ==============================================================
    // BRAND COLOR SCHEME
    // ==============================================================
    // A single seed color drives a cohesive Material 3 palette
    // (primary, secondary, surfaces, etc.) across the whole app.
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4F46E5), // indigo — professional, techy
      brightness: Brightness.light,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI Text Detector',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),

        // ----------------------------------------------------------
        // TYPOGRAPHY
        // ----------------------------------------------------------
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          titleMedium: TextStyle(fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(height: 1.5),
        ),

        // ----------------------------------------------------------
        // COMPONENT THEMES
        // ----------------------------------------------------------
        appBarTheme: const AppBarTheme(
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF111827),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),

        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),

        inputDecorationTheme: const InputDecorationTheme(
          border: InputBorder.none,
        ),
      ),
      home: const HomePage(),
    );
  }
}
