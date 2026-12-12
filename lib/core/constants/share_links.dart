/// Public links to products and creator shops.
///
/// Shared links use short paths (`/p/<productId>`, `/s/<creatorId>`) so the
/// server can add a link preview (title and photo) for WhatsApp and other
/// apps; see `api/share-preview.js`. Older `/?product=` and `/?creator=`
/// links still open the same screens.
abstract final class ShareLinks {
  static const host = 'www.madebyhands.shop';

  static Uri product(String productId) =>
      Uri(scheme: 'https', host: host, pathSegments: ['p', productId]);

  static Uri creator(String creatorId) =>
      Uri(scheme: 'https', host: host, pathSegments: ['s', creatorId]);

  /// The product or creator a shared link points to, if any.
  static ({String? productId, String? creatorId}) parse(Uri uri) {
    String? clean(String? value) {
      final trimmed = value?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length == 2 && segments.first == 'p') {
      return (productId: clean(segments[1]), creatorId: null);
    }
    if (segments.length == 2 && segments.first == 's') {
      return (productId: null, creatorId: clean(segments[1]));
    }
    return (
      productId: clean(uri.queryParameters['product']),
      creatorId: clean(uri.queryParameters['creator']),
    );
  }
}
