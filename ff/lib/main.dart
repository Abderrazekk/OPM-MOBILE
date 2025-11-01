import 'package:ff/screens/admin/calendar.dart';
import 'package:ff/screens/client/client_dashboard.dart';
import 'package:ff/screens/admin/client_folders.dart';
import 'package:ff/screens/commercial/commercial_dashboard.dart';
import 'package:ff/screens/forgot_password_screen.dart';
import 'package:ff/screens/pmo/pmo_dashboard.dart';
import 'package:ff/screens/admin/profile_screen.dart';
import 'package:ff/screens/signup_screen.dart';
import 'package:ff/screens/admin/type_support.dart';
import 'package:ff/screens/admin/user_management.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import './screens/login_screen.dart';
import 'screens/admin/admin_Dashboard.dart';
import 'package:ff/screens/technicien/Dashboard.dart';
import 'providers/user_provider.dart';
import './providers/auth_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:ff/screens/technicien/calendar_tech.dart';
import 'package:ff/screens/technicien/knowledge_base_screen_tech.dart';
import 'package:ff/screens/technicien/profile_screen_tech.dart';
import 'package:ff/screens/technicien/ticket_list_tech.dart';
import 'dart:io';
import 'screens/splash_screen.dart';
import 'providers/theme_provider.dart';

void main() async {
  await dotenv.load(fileName: ".env");
  HttpOverrides.global = MyHttpOverrides();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        return MaterialApp(
          title: 'OPM Mobile',
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          themeMode: themeProvider.themeMode,
          initialRoute: '/',
          routes: {
            '/': (ctx) => SplashScreen(),
            '/login': (ctx) => LoginScreen(),
            '/signup': (ctx) => SignupScreen(),
            '/calendar': (ctx) => CalendarScreen(),
            '/type-support': (ctx) => TypeSupportScreen(),
            '/client-folders': (ctx) => ClientFoldersScreen(),
            '/user-management': (ctx) => UserManagementScreen(),
            '/admin-dashboard': (ctx) => AdmidashboardScreen(),
            '/dashboard': (context) => const DashboardScreen(),
            '/profile': (context) => const ProfileScreen(),
            '/client_dashboard': (context) => const ClientDashboardScreen(),
            '/pmo_dashboard': (context) => const pmoDashboardScreen(),
            '/commercial_dashboard':
                (context) => const commercialDashboardScreen(),
            '/forgot-password': (context) => ForgotPasswordScreen(),
            '/calendar-tech': (context) => const CalendarTechScreen(),
            '/knowledge-base-tech':
                (context) => const KnowledgeBaseTechScreen(),
            '/profile-tech': (context) => const ProfileTechScreen(),
            '/ticket-list-tech': (context) => const TicketListScreen(),
          },
        );
      },
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: Colors.blue.shade800,
      primaryColorDark: Colors.blue.shade900,
      // ... other light theme configurations
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: Colors.grey.shade900,
      primaryColorDark: Colors.black,
      scaffoldBackgroundColor: Colors.grey.shade900,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.grey.shade900,
        foregroundColor: Colors.white,
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: Colors.white),
        bodySmall: TextStyle(color: Colors.white70),
      ),
      // ... other dark theme configurations
    );
  }
}
