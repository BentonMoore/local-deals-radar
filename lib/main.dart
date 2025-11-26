import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'screens/home_page.dart';
import 'screens/sign_in_page.dart';

// 🔹 App-wide color constants
const Color kPrimaryGreen = Color.fromARGB(255, 32, 128, 11);
const Color kTextBlack = Colors.black;
const Color kTextWhite = Colors.white;
const Color kScaffoldBg = Colors.white;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const LocalDealsApp());
}

class LocalDealsApp extends StatelessWidget {
  const LocalDealsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Local Deals Radar',
      theme: ThemeData(
        // Overall color scheme
        colorScheme: const ColorScheme.light(
          primary: kPrimaryGreen,
          secondary: kTextBlack,
          surface: kScaffoldBg,
          background: kScaffoldBg,
          onPrimary: kTextWhite,
          onSecondary: kTextWhite,
          onSurface: kTextBlack,
        ),

        scaffoldBackgroundColor: kScaffoldBg,

        // App bar
        appBarTheme: const AppBarTheme(
          backgroundColor: kPrimaryGreen,
          foregroundColor: kTextWhite,
          elevation: 2,
        ),

        // Text buttons (default)
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: kTextBlack,
          ),
        ),

        // Elevated buttons (default)
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimaryGreen,
            foregroundColor: kTextWhite,
            padding: const EdgeInsets.symmetric(vertical: 14),
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),

        // Text fields (default)
        inputDecorationTheme: const InputDecorationTheme(
          labelStyle: TextStyle(color: kTextBlack),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: kTextBlack),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: kTextBlack),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: kTextBlack),
          ),
        ),

        // Text theme
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: kTextBlack),
          bodyLarge: TextStyle(color: kTextBlack),
        ),
      ),

      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // still checking auth
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          // not signed in
          if (!snapshot.hasData) {
            return const SignInPage();
          }

          // signed in → Home
          return const HomePage();
        },
      ),
    );
  }
}
