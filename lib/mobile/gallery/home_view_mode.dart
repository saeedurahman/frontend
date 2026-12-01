/// View mode for mobile Home product catalog.
enum HomeProductViewMode {
  grid('grid'),
  list('list');

  const HomeProductViewMode(this.storageValue);
  final String storageValue;

  static HomeProductViewMode? tryParse(String? raw) {
    if (raw == 'grid') return HomeProductViewMode.grid;
    if (raw == 'list') return HomeProductViewMode.list;
    return null;
  }
}

/// Chooses the default Home view mode:
/// 1) Respects the user's saved manual choice on this device if present.
/// 2) Otherwise defaults to List when fewer than 40% of loaded products have
///    an image, and Grid when >= 40% have an image (or catalog is empty).
HomeProductViewMode resolveDefaultHomeViewMode({
  required int totalProducts,
  required int productsWithImages,
  String? savedMode,
}) {
  final remembered = HomeProductViewMode.tryParse(savedMode);
  if (remembered != null) return remembered;
  if (totalProducts <= 0) return HomeProductViewMode.grid;
  return (productsWithImages / totalProducts) < 0.40
      ? HomeProductViewMode.list
      : HomeProductViewMode.grid;
}
