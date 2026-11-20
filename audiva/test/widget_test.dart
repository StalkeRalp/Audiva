import 'package:flutter_test/flutter_test.dart';
import 'package:audiva/app/audiva_app.dart';

void main() {
  testWidgets('Audiva mobile affiche son accueil et sa navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const AudivaMobileApp());

    expect(find.text('VOTRE MUSIQUE'), findsOneWidget);
    expect(find.text('Découvrir'), findsOneWidget);
    expect(find.text('Shazam'), findsOneWidget);
    expect(find.text('Bibliothèque'), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
  });
}
