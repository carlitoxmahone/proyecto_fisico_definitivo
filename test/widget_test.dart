import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/main.dart';

void main() {
  testWidgets('La aplicación abre la bienvenida', (tester) async {
    await tester.pumpWidget(const ProyectoFisicoApp());
    expect(find.text('Proyecto Físico Definitivo'), findsOneWidget);
  });
}
