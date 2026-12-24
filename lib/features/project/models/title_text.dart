class TitleText {
  const TitleText({this.brand = '', this.product = '', this.ingredients = ''});

  final String brand;
  final String product;
  final String ingredients;

  bool get isEmpty => brand.isEmpty && product.isEmpty && ingredients.isEmpty;
}
