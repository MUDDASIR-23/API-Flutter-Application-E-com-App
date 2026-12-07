import 'package:api_flutter_application_test/main.dart';
import 'package:api_flutter_application_test/models/pokedex.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the storefront after the product feed loads', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(
        loadProducts: () async =>
            Pokedex(products: [], total: 0, skip: 0, limit: 0),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MIRA'), findsOneWidget);
    expect(find.text('Find your next\nfavorite thing.'), findsOneWidget);
    expect(find.text('Shop by category'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
  });
}
