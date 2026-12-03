import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/main.dart';
import 'package:proyecto_fisico_definitivo/screens/assessment_screen.dart';
import 'package:proyecto_fisico_definitivo/screens/dashboard_screen.dart';
import 'package:proyecto_fisico_definitivo/services/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('La primera apertura muestra la bienvenida', (tester) async {
    await tester.pumpWidget(const ProyectoFisicoApp());
    await tester.pumpAndSettle();
    expect(find.text('Proyecto Físico Definitivo'), findsOneWidget);
  });

  testWidgets('La evaluación se guarda y la reapertura muestra el panel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: AssessmentScreen()));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Prueba');
    await tester.enterText(fields.at(1), '42');
    await tester.enterText(fields.at(3), '75,5');
    await tester.tap(find.text('Generar diagnóstico'));
    await tester.pumpAndSettle();

    final saved = await LocalStorageService.getSavedAssessment();
    expect(saved?.name, 'Prueba');
    expect(saved?.age, '42');
    expect(saved?.weightKg, '75,5');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const ProyectoFisicoApp());
    await tester.pumpAndSettle();
    final dashboard = tester.widget<DashboardScreen>(
      find.byType(DashboardScreen),
    );
    expect(dashboard.data.toJson(), saved?.toJson());
  });
}
