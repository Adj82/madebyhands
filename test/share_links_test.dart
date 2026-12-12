import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/constants/share_links.dart';

void main() {
  test('builds short links', () {
    expect(
      ShareLinks.product('abc123').toString(),
      'https://www.madebyhands.shop/p/abc123',
    );
    expect(
      ShareLinks.creator('uid9').toString(),
      'https://www.madebyhands.shop/s/uid9',
    );
  });

  test('reads short links and the older query links', () {
    final product = ShareLinks.parse(
      Uri.parse('https://www.madebyhands.shop/p/abc123'),
    );
    expect(product.productId, 'abc123');
    expect(product.creatorId, isNull);

    final shop = ShareLinks.parse(
      Uri.parse('https://www.madebyhands.shop/s/uid9'),
    );
    expect(shop.creatorId, 'uid9');

    final old = ShareLinks.parse(
      Uri.parse('https://www.madebyhands.shop/?product=old1'),
    );
    expect(old.productId, 'old1');

    final home = ShareLinks.parse(Uri.parse('https://www.madebyhands.shop/'));
    expect(home.productId, isNull);
    expect(home.creatorId, isNull);
  });
}
