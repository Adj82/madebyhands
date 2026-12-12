import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/theme/app_theme.dart';
import 'package:madebyhands/features/buyer/data/mock_buyer_repository.dart';
import 'package:madebyhands/features/buyer/domain/entities/product.dart';
import 'package:madebyhands/features/buyer/presentation/bloc/buyer_bloc.dart';
import 'package:madebyhands/features/buyer/presentation/pages/category_details_page.dart';
import 'package:madebyhands/features/buyer/presentation/views/search_tab.dart';
import 'package:madebyhands/features/buyer/presentation/widgets/product_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _product(String id, {int stock = 5, bool available = true}) => Product(
  id: id,
  name: 'Item $id',
  artisan: 'Studio',
  category: 'Pottery',
  description: 'Handmade',
  price: 500,
  rating: 0,
  color: Colors.brown,
  icon: Icons.local_florist,
  stock: stock,
  isAvailable: available,
);

final _catalogue = [
  _product('in'),
  _product('sold-out', stock: 0, available: false),
];

Widget _withBloc(Widget child) => MaterialApp(
  theme: AppTheme.lightThemeMode,
  home: BlocProvider(
    create: (_) =>
        BuyerBloc(repository: MockBuyerRepository(products: _catalogue))
          ..add(BuyerWatchProducts()),
    child: child,
  ),
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('inStock needs both availability and stock', () {
    expect(_product('a').inStock, isTrue);
    expect(_product('b', stock: 0).inStock, isFalse);
    expect(_product('c', available: false).inStock, isFalse);
  });

  testWidgets('sold-out cards carry an Out of stock tag', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            for (final product in _catalogue)
              SizedBox(
                width: 170,
                height: 260,
                child: ProductCard(product: product, isSaved: false),
              ),
          ],
        ),
      ),
    );
    expect(find.text('Out of stock'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ProductCard, 'Item sold-out'),
        matching: find.byType(OutOfStockTag),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Search: the In stock chip hides sold-out items', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _withBloc(
        Scaffold(
          body: SearchTab(userId: 'b1', onProductTap: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Item sold-out'), findsOneWidget);
    expect(find.text('2 pieces'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'In stock'));
    await tester.pumpAndSettle();
    expect(find.text('Item sold-out'), findsNothing);
    expect(find.text('Item in'), findsOneWidget);
    expect(find.text('1 piece'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Category: the In stock chip hides sold-out items', (
    tester,
  ) async {
    await _phone(tester);
    await tester.pumpWidget(
      _withBloc(
        CategoryDetailsPage(
          categoryTitle: 'Pottery',
          userId: 'b1',
          onProductTap: (_) {},
          onOpenCart: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 items'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'In stock'));
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Item sold-out'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
