import 'package:flutter/material.dart';

import 'models/user_assessment_data.dart';
import 'screens/dashboard_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/local_storage_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const ProyectoFisicoApp());
}

class ProyectoFisicoApp extends StatelessWidget {
  const ProyectoFisicoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Proyecto Físico Definitivo',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _StartupScreen(),
    );
  }
}

class _StartupScreen extends StatefulWidget {
  const _StartupScreen();

  @override
  State<_StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<_StartupScreen> {
  late Future<UserAssessmentData?> _assessment =
      LocalStorageService.getSavedAssessment();

  @override
  Widget build(BuildContext context) => FutureBuilder<UserAssessmentData?>(
    future: _assessment,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No se pudo leer la evaluación guardada.'),
                TextButton(
                  onPressed: () => setState(() {
                    _assessment = LocalStorageService.getSavedAssessment();
                  }),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      }
      final data = snapshot.data;
      return data == null ? const WelcomeScreen() : DashboardScreen(data: data);
    },
  );
}
