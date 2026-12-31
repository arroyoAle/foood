import 'package:flutter_test/flutter_test.dart';
import 'package:foood/funky/groceries.dart';

void main() {
  test('similar names share a kind of model', () {
    int triangles(String name) => Grocery.forName(name).mesh.triangleCount;

    expect(triangles('Red Apples'), triangles('apple'));
    expect(triangles('Free-range eggs'), triangles('Egg'));
    expect(triangles('Strawberries'), isNot(triangles('Eggs')));
    // Words that merely contain another item are not that item.
    expect(triangles('Eggplant'), isNot(triangles('Eggs')));
    expect(triangles('Pineapple'), isNot(triangles('Apple')));
  });

  test('popular items have a model of their own', () {
    final packaging = {
      for (final name in ['Soup', 'Pasta', 'Honey'])
        Grocery.forName(name).mesh.triangleCount,
    };
    for (final name in [
      'Pineapple', 'Watermelon', 'Strawberries', 'Avocados', 'Pizza', //
      'Burgers', 'Donuts', 'Ice cream', 'Cupcakes', 'Chilli flakes',
      'Aubergine', 'Chicken thighs', 'Bacon', 'Salmon',
    ]) {
      final triangles = Grocery.forName(name).mesh.triangleCount;
      expect(packaging, isNot(contains(triangles)), reason: name);
    }
  });

  test('every name gets a valid model', () {
    for (final name in ['', '   ', '???', '🍌', 'Müsli', 'x' * 500]) {
      final mesh = Grocery.forName(name).mesh;
      expect(mesh.triangleCount, greaterThan(0), reason: name);
      expect(mesh.normals.every((n) => n.isFinite), isTrue, reason: name);
      expect(
        mesh.indices.every((i) => i < mesh.vertexCount),
        isTrue,
        reason: name,
      );
    }
  });
}
