import 'dart:math' as math;

import 'mesh.dart';

/// Text printed on a model, such as the label of a milk carton.
class Decal {
  final String text;
  final V3 origin;
  final V3 right;

  const Decal(this.text, this.origin, this.right);
}

/// A 3D model for an item on the shopping list.
class Grocery {
  final Mesh mesh;

  /// Size of the model relative to a list row.
  final double scale;

  /// Colours of the bits that fly off when it pops out of its crate.
  final List<int> burst;
  final List<Decal> decals;

  Grocery(
    MeshBuilder builder,
    this.scale,
    this.burst, {
    double gloss = .3,
    this.decals = const [],
  }) : mesh = builder.build(gloss: gloss);

  /// Colour of the light trail behind it.
  int get trail => _light(burst.first, .2);

  static final _cache = <String, Grocery>{};

  /// The model that best fits [name]. Anything unknown gets packaging whose
  /// shape and colour depend on the name, so it always looks the same.
  static Grocery forName(String name) =>
      _cache.putIfAbsent(name.trim().toLowerCase(), () {
        final words = name.toLowerCase().split(RegExp('[^a-z]+'));
        for (final MapEntry(key: keywords, value: create) in _models.entries) {
          if (keywords.split(' ').any((k) => words.any((w) => _is(w, k)))) {
            return create();
          }
        }
        // Not String.hashCode, which may differ between runs.
        final hash = name.toLowerCase().codeUnits.fold(
          7,
          (h, unit) => (h * 31 + unit) & 0xffffff,
        );
        final tint = _tints[hash % _tints.length];
        return [_can, _packet, _jar][hash ~/ 7 % 3](tint);
      });

  /// Whether [word] is [keyword] or its plural.
  static bool _is(String word, String keyword) =>
      word == keyword ||
      word == '${keyword}s' ||
      word == '${keyword}es' ||
      word == '${keyword.replaceFirst(RegExp(r'y$'), '')}ies';
}

const _tints = [0xd8432e, 0x2f7fc4, 0x4f9a2c, 0xf0a020, 0x8a4fb0, 0x18928a];

/// The first match counts, so 'ice cream' has to come before 'cream'.
final _models = <String, Grocery Function()>{
  'pineapple': _pineapple,
  'watermelon melon': _watermelon,
  'strawberry raspberry': _strawberry,
  'avocado guacamole': _avocado,
  'pizza': _pizza,
  'burger hamburger cheeseburger': _burger,
  'donut doughnut': _donut,
  'ice icecream gelato sorbet': _iceCream,
  'cupcake muffin cake': _cupcake,
  'chilli chili jalapeno jalape paprika cayenne': _chilli,
  'aubergine eggplant': _aubergine,
  'chicken turkey drumstick thigh wing': _drumstick,
  'bacon ham prosciutto': _bacon,
  'fish salmon trout cod sardine mackerel': _fish,
  'juice smoothie': () => _bottle(0xf59a1c, 0x4f9a2c),
  'wine vinegar': () => _bottle(0x5a1226, 0xe8d9b0),
  'beer cola coke soy': () => _bottle(0x5b2c10, 0xd8432e),
  'oil': () => _bottle(0xc9b21c, 0x4a6b1c),
  'ketchup sauce sriracha': () => _bottle(0xc8281c, 0xf4f0e4),
  'water soda lemonade': () => _bottle(0x9fd4ee, 0x2f7fc4),
  'jam honey pickle mayo mustard': () => _jar(0xe08a18),
  'bean tuna corn soup chickpea lentil': () => _can(0x2f7fc4),
  'pasta spaghetti rice flour sugar cereal oat cracker biscuit cookie tea '
      'coffee noodle': () =>
      _packet(0xf0a020),
  'cheese cheddar gouda parmesan feta': _cheese,
  'milk': () => _carton('MILK'),
  'cream yoghurt yogurt kefir': () => _carton(null),
  'egg': _eggs,
  'bread loaf toast baguette bun roll': _loaf,
  'banana plantain': _bananas,
  'carrot parsnip': _carrot,
  'tomato': () => _apple(0xd8281c, 0xe8482c, 0xff7a50),
  'pear': () => _apple(0x9db83a, 0xd0c860, 0xb8c850),
  'apple peach plum nectarine': () => _apple(0xb8141c, 0xf2c14a, 0xe8503a),
  'orange tangerine mandarin clementine': () => _citrus(0xf58a14),
  'lemon': () => _citrus(0xf8d820),
  'lime': () => _citrus(0x7ab82c),
  'potato': () => _potato(0xc89a5c),
  'onion shallot': () => _potato(0xb8642c),
  'garlic mushroom': () => _potato(0xe8dcc8),
  'broccoli lettuce spinach kale salad cabbage parsley basil coriander herb':
      _greens,
};

const _x = V3(1, 0, 0), _y = V3(0, 1, 0), _z = V3(0, 0, 1);
const _green = 0x3f7d22, _label = 0xf6f0e0;

double _sin(double a) => math.sin(a);
double _cos(double a) => math.cos(a);

int _light(int color, [double k = .5]) => mixRgb(color, 0xffffff, k);
int _dark(int color, [double k = .15]) => mixRgb(color, 0x000000, k);

/// The same colour, or the same radius, all over.
T Function(double, double) _all<T>(T value) =>
    (_, _) => value;

double _ramp(double x, double from, double to) =>
    ((x - from) / (to - from)).clamp(0.0, 1.0);

/// Whether a point of a grid is one of those spread out like bricks in a wall.
bool _dotted((int, int) grid, double u, double a) {
  final row = (u * grid.$1).round(),
      column = (a * grid.$2 / 2 / math.pi).round();
  return row.isEven && (column + row ~/ 2).isEven;
}

void _leaf(MeshBuilder b, double length, double width, Placement place) =>
    b.surface(
      (5, 4),
      (u, a) {
        final w = width * _sin(math.pi * math.pow(u, .8));
        final arch = _sin(u * math.pi) * length + _cos(a).abs() * w;
        return V3(u * length, arch * .22 + _sin(a) * .008, _cos(a) * w);
      },
      (u, a) => mixRgb(_green, 0x9ccc52, _cos(a).abs() * .7),
      place,
    );

/// Leaves in a circle at height [y], [lift]ed by an angle.
void _crown(
  MeshBuilder b,
  int count,
  double y,
  double lift,
  double length,
  double width,
) {
  for (var i = 0; i < count; i++) {
    final turn = i / count * 2 * math.pi + y * 9;
    _leaf(b, length, width, (p) => p.rotateZ(lift).rotateY(turn) + _y * y);
  }
}

/// Bits of sugar. [place] puts them on a surface, one by one.
void _sprinkle(MeshBuilder b, int count, V3 Function(int i, V3 p) place) {
  const colors = [0xffffff, 0x4fc3f7, 0xffd54f, 0x81c784, 0xba68c8];
  const size = V3(.03, .009, .009);
  for (var i = 0; i < count; i++) {
    final color = colors[i % colors.length];
    b.box(size * -1, size, color, place: (p) => place(i, p.rotateZ(i * 2.1)));
  }
}

void _cherry(MeshBuilder b, double y) {
  V3 stem(double u) => V3(.1 * u * u, y + .06 + .17 * u, 0);
  b.ball(
    (10, 12),
    const V3(.09, .085, .09),
    _all(0xd0102c),
    place: (p) => p + _y * y,
  );
  b.tube((5, 5), stem, _all(.01), _all(0x5f7a22));
}

/// A piece of a pie, with its tip at the origin.
List<V3> _slice(double radius, double from, double to, [int steps = 12]) => [
  V3.zero,
  for (var i = 0; i <= steps; i++)
    (_x * radius).rotateZ(from + (to - from) * i / steps),
];

Grocery _pineapple() {
  final b = MeshBuilder((p) => p + _y * -.16);
  const grid = (20, 24);
  b.ball(
    grid,
    const V3(.3, .4, .3),
    (u, a) => _dotted(grid, u, a) ? 0xffcf44 : 0xb06a1c,
    bump: (t, a) => _dotted(grid, t / math.pi, a) ? 1.05 : 1,
  );
  _crown(b, 5, .36, .75, .3, .06);
  _crown(b, 5, .4, 1.1, .36, .055);
  _crown(b, 3, .44, 1.4, .36, .045);
  return Grocery(b, .56, const [0xffc93c, 0x4f9440, 0xfff0a0]);
}

Grocery _watermelon() {
  const from = 3.4, to = 6.03, red = 0xf0384a;
  final b = MeshBuilder(
    (p) => (p + const V3(0, .28, -.1)).rotateY(-.3).rotateX(.15),
  );
  b.prism(
    _slice(.62, from, to),
    .2,
    red,
    (side) => side == 0 || side == 13 ? red : 0x2e7d32,
  );
  // The pale rim of both sides, and the seeds.
  for (final (z, right) in [(.2, _x), (0.0, _x * -1)]) {
    for (var i = 0; i < 12; i++) {
      V3 rim(double r, int i) =>
          V3(r, 0, z).rotateZ(from + (to - from) * i / 12);
      b.face(
        [rim(.62, i), rim(.62, i + 1), rim(.53, i + 1), rim(.53, i)],
        0xe6f4c0,
        const V3(0, -.3, .1),
        overlay: true,
      );
    }
    for (final (r, a) in const [
      (.2, .5), (.38, .24), (.4, .5), (.38, .76), (.28, .36), (.28, .64), //
    ]) {
      final at = V3(r, 0, z).rotateZ(from + (to - from) * a);
      b.disc(at, right, _y, .025, 0x2a1510);
    }
  }
  return Grocery(b, .6, const [red, 0x2e7d32, 0xf6f3d8], gloss: .6);
}

Grocery _strawberry() {
  final b = MeshBuilder();
  const grid = (18, 20);
  b.ball(
    grid,
    const V3(.4, .46, .4),
    (u, a) => u > .15 && _dotted(grid, u, a)
        ? 0xffe07a
        : mixRgb(0xff5a4a, 0xd8102c, _ramp(u, 0, .4)),
    bump: (t, _) => 1 - .3 * _ramp(t, 1.2, 3) + .12 * _ramp(t, .9, 0),
  );
  _crown(b, 6, .43, -.25, .32, .09);
  b.tube((4, 6), (u) => V3(.06 * u, .42 + .2 * u, 0), _all(.028), _all(_green));
  return Grocery(b, .54, const [0xe8203a, 0xffe07a, 0x6aa83a], gloss: 1);
}

Grocery _avocado() {
  final b = MeshBuilder((p) => p.rotateZ(-.35).rotateX(-.2));
  b.surface(
    (14, 20),
    (u, a) {
      final t = u * math.pi, r = _sin(t) * (.36 - .1 * _cos(t));
      // The front is cut off flat.
      return V3(_cos(a) * r, _cos(t) * .5, math.min(_sin(a), .1) * r * .9);
    },
    (u, a) {
      final depth = _sin(u * math.pi) * _sin(a);
      if (depth < .1) return depth < 0 ? 0x2f4a22 : 0x5f8f2c;
      return mixRgb(0xa8cc50, 0xf4eda0, _ramp(depth, .15, .5));
    },
  );
  b.ball(
    (8, 12),
    const V3(.17, .17, .15),
    _all(0x8a5428),
    place: (p) => p + const V3(0, -.14, .06),
  );
  return Grocery(b, .58, const [0xa8cc50, 0xf4eda0, 0x8a5428], gloss: .7);
}

Grocery _pizza() {
  final b = MeshBuilder(
    (p) => (p.rotateZ(math.pi) + _y * -.5).rotateX(-.35).rotateY(-.2),
  );
  const from = 4.29, to = 5.13;
  b.prism(_slice(.9, from, to), .07, 0xffc84a, (_) => 0xe0a050);
  b.tube(
    (14, 8),
    (u) => V3(.93, 0, .05).rotateZ(from + (to - from) * u),
    (u, _) => .075 + .008 * _sin(u * 30),
    (u, a) => mixRgb(0xc47a30, 0xecb566, .5 + .5 * _sin(a + u * 25)),
  );
  for (final (x, y) in const [(.16, -.7), (-.16, -.64), (.02, -.4)]) {
    b.disc(V3(x, y, .071), _x, _y, .115, 0xa82418);
    b.disc(V3(x, y, .072), _x, _y, .095, 0xd8402e);
  }
  for (final (x, y, turn) in const [(-.06, -.8, .4), (-.02, -.54, 2.4)]) {
    _leaf(b, .17, .05, (p) => p.rotateX(1.57).rotateZ(turn) + V3(x, y, .1));
  }
  return Grocery(b, .62, const [0xffc84a, 0xd0382a, 0x4f9a2c], gloss: .5);
}

Grocery _burger() {
  final b = MeshBuilder((p) => p.rotateX(.25));
  const bun = 0xe09a44, crust = 0xb8681c, meat = 0x4a2410;
  b.lathe(const [
    (.42, -.2, bun), (.45, -.28, crust), (.36, -.38, crust), (0, -.38, 0), //
  ]);
  b.lathe(const [
    (0, -.06, 0x6a3418), (.44, -.06, 0x6a3418), (.47, -.13, meat), //
    (.44, -.2, meat), (0, -.2, 0),
  ]);
  b.box(
    const V3(-.37, -.06, -.37),
    const V3(.37, -.03, .37),
    0xffb81c,
    place: (p) => p.rotateY(.5),
  );
  b.lathe(const [(0, .03, 0xe03a28), (.42, .03, 0xc82818), (.42, -.03, 0)]);
  // Lettuce with a wavy edge.
  b.round((3, 36), (u, a) {
    final edge = _sin(u * math.pi);
    return (
      .51 * edge,
      .05 + .02 * _cos(u * math.pi) + .035 * _sin(a * 9) * edge,
    );
  }, (_, a) => mixRgb(0x5aa832, 0xa4d85a, .5 + .5 * _sin(a * 18)));
  b.round((9, 20), (u, _) {
    final y = _cos(u * math.pi);
    return (.46 * _sin(u * math.pi), .09 + (y > 0 ? .3 : .03) * y);
  }, (u, _) => mixRgb(0xc87628, bun, _ramp(u, 0, .6)));
  for (var i = 0; i < 14; i++) {
    final t = .16 + .23 * math.sqrt(i);
    final at = V3(_sin(t) * .46, .1 + _cos(t) * .3, 0);
    b.ball(
      (3, 4),
      const V3(.03, .014, .02),
      _all(0xfff0c8),
      place: (p) => (p + at).rotateY(i * 2.4),
    );
  }
  return Grocery(b, .58, const [bun, 0x5aa832, 0xe03a28], gloss: .45);
}

Grocery _donut() {
  final b = MeshBuilder((p) => p.rotateX(-.35).rotateY(.25));
  V3 path(double u) => (_x * .31).rotateZ(u * 2 * math.pi);
  bool iced(double u, double a) => _sin(a) > .1 + .22 * _sin(u * 14 * math.pi);
  b.tube(
    (28, 12),
    path,
    (u, a) => iced(u, a) ? .202 : .19,
    (u, a) => iced(u, a) ? 0xf56aa8 : 0xdf9a4c,
    ring: true,
  );
  _sprinkle(b, 18, (i, p) {
    final u = i * .618, a = .6 + (i * .37 % 1) * 1.9;
    final out = V3(_cos(a), 0, _sin(a)) * .205;
    return p + path(u) + out.rotateZ(u * 2 * math.pi);
  });
  return Grocery(b, .58, const [0xf56aa8, 0xffd54f, 0x4fc3f7], gloss: .8);
}

Grocery _iceCream() {
  final b = MeshBuilder();
  b.round(
    (10, 18),
    (u, _) => (.255 - .24 * u, .02 - .6 * u),
    (u, a) => _dotted((10, 18), u, a) ? 0xb87030 : 0xeab060,
  );
  for (final (y, r, color) in const [
    (.12, .27, 0xf8a8c4),
    (.38, .21, 0xa8e0c8),
  ]) {
    b.ball(
      (9, 14),
      V3(r, r, r),
      (u, a) => _light(color, .25 * _sin(a * 5 + u * 17).abs()),
      bump: (t, a) =>
          1 +
          .035 * _sin(a * 5 + t * 7) +
          .1 * _ramp(t, 1.7, 2) * _sin(a * 6).abs(),
      place: (p) => p + _y * y,
    );
  }
  _cherry(b, .62);
  return Grocery(b, .52, const [0xf8a8c4, 0xa8e0c8, 0xeab060], gloss: .5);
}

Grocery _cupcake() {
  final b = MeshBuilder();
  b.round((6, 48), (u, a) {
    final pleat = 1 + .05 * _cos(a * 24).sign;
    return ((.34 - .1 * u) * pleat, -.02 - .42 * _ramp(u, .15, .85));
  }, (_, a) => (a * 12 / math.pi).floor().isEven ? 0x3ab0c8 : 0xe8f8fc);
  // One long swirl of frosting.
  double ridge(double u, double a) => _sin(u * 7 * math.pi + a).abs();
  b.round((28, 14), (u, a) {
    final r = .4 * math.pow(u, .8) * (1 - _ramp(u, .9, 1.05));
    return (r + .05 * ridge(u, a), .47 - .52 * u);
  }, (u, a) => mixRgb(0xffd0e4, 0xff8fbc, ridge(u, a)));
  _sprinkle(b, 12, (i, p) {
    final u = .3 + i / 24;
    final at = V3(.42 * math.pow(u, .8) + .02, .48 - .52 * u, 0);
    return (p + at).rotateY(i * 2.4);
  });
  _cherry(b, .5);
  return Grocery(b, .54, const [0xff8fbc, 0x3ab0c8, 0xffd54f], gloss: .45);
}

Grocery _chilli() {
  final b = MeshBuilder((p) => (p + const V3(.05, .05, 0)).rotateZ(.5));
  b.tube(
    (12, 9),
    (u) => V3(.18 * _sin(u * 2.6) - .1, .34 - .86 * u, 0),
    (u, _) => .13 * math.pow(1 - u, .55) * _ramp(u, -.12, .1),
    (u, _) => mixRgb(0xe8201c, 0xb00c18, u),
  );
  b.lathe(const [
    (.05, .4, _green),
    (.125, .34, _green),
    (.11, .29, 0),
  ], place: (p) => p + _x * -.1);
  b.tube(
    (6, 7),
    (u) => V3(-.1 - .1 * u * u, .36 + .26 * u, 0),
    _all(.028),
    _all(0x5a9a30),
  );
  return Grocery(b, .56, const [0xe8201c, 0xffa030, 0x5a9a30], gloss: 1);
}

Grocery _aubergine() {
  final b = MeshBuilder((p) => p.rotateZ(.4));
  b.ball(
    (12, 14),
    const V3(.27, .48, .27),
    _all(0x4a1a5c),
    bump: (t, _) => 1 - .28 * _ramp(t, 1.7, 0),
  );
  _crown(b, 6, .4, -.8, .24, .07);
  b.tube(
    (5, 7),
    (u) => V3(.05 * u, .35 + .22 * u, 0),
    _all(.045),
    _all(_green),
  );
  return Grocery(b, .56, const [0x6a2a80, 0xb070c8, 0x6aa83a], gloss: 1);
}

Grocery _drumstick() {
  final b = MeshBuilder((p) => p.rotateZ(-.7));
  b.ball(
    (11, 14),
    const V3(.3, .36, .28),
    (u, a) => mixRgb(
      0xb8601c,
      0xe89a3c,
      .5 + .5 * _sin(a * 3 + u * 13) * _sin(u * 17), //
    ),
    bump: (t, a) => 1 - .3 * _ramp(t, 1.8, 3) + .02 * _sin(a * 4 + t * 6),
    place: (p) => p + _y * .14,
  );
  b.tube((6, 8), (u) => _y * (-.05 - .42 * u), _all(.055), _all(0xf6ecd8));
  for (final x in const [-.05, .05]) {
    b.ball(
      (5, 6),
      const V3(.07, .065, .065),
      _all(0xfff6e4),
      place: (p) => p + V3(x, -.46, 0),
    );
  }
  return Grocery(b, .58, const [0xe89a3c, 0xb8601c, 0xf6ecd8], gloss: .9);
}

Grocery _bacon() {
  final b = MeshBuilder();
  for (final x in const [-.16, .15]) {
    b.surface(
      (16, 10),
      (u, a) {
        final open = u == 0 || u == 1 ? 0 : 1;
        final wave = .07 * _sin(u * 13 + x * 9);
        return V3(
          _cos(a) * .14 * open + .025 * _sin(u * 9),
          .5 - u,
          _sin(a) * .028 * open + wave,
        );
      },
      (u, a) => _sin(_cos(a) * 6.5 + .8 * _sin(u * 11) + 1) > .35
          ? 0xf8d0b0
          : 0xc03a30,
      (p) => (p + V3(x, 0, x * .4)).rotateZ(-.25 + x),
    );
  }
  return Grocery(b, .56, const [0xd84a3c, 0xf8d0b0, 0x8a2018], gloss: .6);
}

Grocery _fish() {
  final b = MeshBuilder((p) => p.rotateZ(.25));
  b.ball((18, 16), const V3(.2, .46, .11), (u, a) {
    final skin = mixRgb(0x3f7fa8, 0xf4b8a0, _ramp(_cos(a), .5, -.6));
    if (u < .2) return _dark(skin, .1);
    return _dotted((18, 16), u, a) ? _light(skin, .35) : skin;
  }, place: (p) => p.rotateZ(math.pi / 2) + _x * -.08);
  for (final fin in const [
    [V3(.3, 0, 0), V3(.58, .24, 0), V3(.5, 0, 0), V3(.58, -.24, 0)],
    [V3(-.2, .16, 0), V3(.02, .32, 0), V3(.14, .14, 0)],
  ]) {
    b.prism(fin, .03, 0xf08a70, (_) => 0xd86a50, (p) => p + _z * -.015);
  }
  for (final side in const [1.0, -1.0]) {
    b.disc(V3(-.42, .05, .073 * side), _x * side, _y, .045, 0xffffff);
    b.disc(V3(-.42, .05, .075 * side), _x * side, _y, .025, 0x101820);
  }
  return Grocery(b, .66, const [0x6aa8c8, 0xf4b8a0, 0xffffff], gloss: 1);
}

Grocery _apple(int skin, int crown, int streak) {
  final b = MeshBuilder();
  b.round(
    (18, 22),
    (u, a) {
      final t = u * math.pi;
      final lobes = 1 + .045 * _cos(5 * a) * _ramp(t, 1.7, 2.9);
      final waist = (1 + .07 * _sin(t)) * (1 - .13 * _ramp(t, 1.4, 3.1));
      final dimple = .2 * math.exp(-math.pow(t / .36, 2));
      final base = .1 * math.exp(-math.pow((math.pi - t) / .3, 2));
      return (.5 * _sin(t) * lobes * waist, _cos(t) * .47 - dimple + base);
    },
    (u, a) {
      final s = .5 + .5 * _sin(a * 17 + 3 * _sin(a * 6));
      final base = mixRgb(crown, skin, _ramp(u, .07, .3) + .2 * s * u);
      return mixRgb(base, streak, .3 * s * (1 - (u - .5).abs()));
    },
  );
  b.tube(
    (5, 6),
    (u) => V3(.09 * u * u, .2 + .44 * u, 0),
    (u, _) => .024 + .012 * u * u,
    (u, _) => mixRgb(0x4a2c12, 0x8a5a2a, u),
  );
  _leaf(
    b,
    .36,
    .1,
    (p) => p.rotateZ(.25).rotateY(-.4).rotateX(.3) + const V3(.03, .44, 0),
  );
  return Grocery(b, .5, [skin, streak, 0x6aa83a], gloss: 1);
}

Grocery _bananas() {
  final b = MeshBuilder();
  for (var i = -1; i <= 1; i++) {
    b.tube(
      (16, 10),
      (u) => (_x * .62).rotateZ(-2.55 + u * 1.95) + _y * .48,
      (u, a) {
        final e = 1 - math.min(_ramp(u, 0, .13), _ramp(1 - u, 0, .2));
        return (.028 + .1 * math.sqrt(1 - e * e)) * (1 + .05 * _cos(a * 5));
      },
      (u, a) {
        if (u < .05 || u > .97) return 0x4a3216;
        final skin = mixRgb(0xffd21f, 0xf2b705, .5 + .5 * _cos(a * 5));
        return mixRgb(skin, 0x9aa334, _ramp(u, .82, .97));
      },
      place: (p) => p.rotateX(i * .3).rotateY(i * .3) + _z * (i * .12),
    );
  }
  b.tube(
    (6, 8),
    (u) => V3(.44 + .16 * u, .1 + .2 * u, 0),
    _all(.055),
    _all(0x6f5a22),
  );
  return Grocery(b, .56, const [0xffd21f, 0xfff0a0, 0x9aa334]);
}

Grocery _carrot() {
  final b = MeshBuilder((p) => p.rotateZ(.5));
  b.round(
    (22, 12),
    (u, a) {
      final ridges = 1 + .035 * _sin(u * 58) + .03 * _sin(u * 23 + a * 2);
      final r = (.2 * math.pow(1 - u, .62) + .012) * ridges;
      return (r * _ramp(u, -.004, .06), .3 - u * .98);
    },
    (u, a) => u < .05
        ? 0xbe7a1c
        : mixRgb(0xf47a1c, 0xe05a0c, .5 + .5 * _sin(u * 58 + a)),
  );
  final random = math.Random(5);
  for (var i = 0; i < 7; i++) {
    final d = .1 + .2 * random.nextDouble();
    final h = .34 + .2 * random.nextDouble();
    V3 stem(double u) => V3(d * u * u, .27 + h * u, 0);
    b.tube(
      (4, 5),
      stem,
      (u, _) => .02 * (1 - .6 * u),
      _all(0x4c8425),
      place: (p) => p.rotateY(i * 2.4),
    );
    for (var j = 1; j < 5; j++) {
      final side = j.isOdd ? 1.0 : -1.0;
      _leaf(b, .15, .045, (p) {
        final leaf = p.rotateZ(.7).rotateY(side * .9).rotateX(side);
        return (leaf + stem(.36 + j * .15)).rotateY(i * 2.4);
      });
    }
  }
  return Grocery(b, .5, const [0xf47a1c, 0xffa552, 0x4f9a2c]);
}

Grocery _carton(String? label) {
  final b = MeshBuilder();
  const w = .23, blue = 0x2f7fc4;
  b.box(const V3(-w, -.43, -w), const V3(w, -.24, w), blue);
  b.box(const V3(-w, -.24, -w), const V3(w, -.19, w), 0x8cc4ec);
  b.box(const V3(-w, -.19, -w), const V3(w, .15, w), 0xfdfdf9);
  b.prism(
    const [V3(-w, .15, 0), V3(w, .15, 0), V3(0, .39, 0)],
    w * 2,
    0x256aa6,
    (_) => blue,
    (p) => V3(p.z - w, p.y, -p.x),
  );
  b.box(const V3(-w, .38, -.016), const V3(w, .48, .016), 0xf4f4ee);
  b.lathe(const [
    (0, .04, 0xf06a48),
    (.075, .04, 0xe4572e),
    (.075, -.03, 0),
  ], place: (p) => p.rotateX(.76) + const V3(0, .28, .15));
  return Grocery(
    b,
    .56,
    const [0x9fd0f5, 0xffffff, blue],
    gloss: .6,
    decals: [
      if (label != null)
        for (var a = 0.0; a < 6; a += math.pi / 2)
          Decal(label, const V3(0, -.02, w + .002).rotateY(a), _x.rotateY(a)),
    ],
  );
}

Grocery _cheese() {
  const angle = .92, height = .36;
  final b = MeshBuilder(
    (p) => (p.rotateX(-math.pi / 2) + const V3(-.45, -.18, .2)).rotateX(.42),
  );
  b.prism(
    _slice(.86, 0, angle),
    height,
    0xffc531,
    (side) => side == 0 || side == 13 ? 0xffcf4a : 0xc93a22,
  );
  void hole(V3 center, V3 right, V3 up, double r) {
    b.disc(center, right, up, r, 0xffdc78);
    b.disc(center + (up - right) * (r * .12), right, up, r * .86, 0xc98410);
  }

  for (final (x, y, r) in const [
    (.24, .2, .05), (.43, .1, .045), (.45, .27, .06), (.63, .16, .07), //
    (.76, .29, .04),
  ]) {
    hole(V3(x, 0, y), _x, _z, r);
    hole(V3(x, 0, height - y).rotateZ(angle), _x.rotateZ(angle) * -1, _z, r);
  }
  for (final (d, a, r) in const [
    (.36, .5, .05),
    (.6, .3, .07),
    (.64, .68, .05),
  ]) {
    hole(V3(d, 0, height).rotateZ(a), _x, _y, r);
  }
  return Grocery(b, .56, const [0xffc531, 0xffe08a, 0xc93a22]);
}

Grocery _eggs() {
  final b = MeshBuilder((p) => p.rotateX(.72));
  b.box(const V3(-.5, -.07, -.35), const V3(.5, 0, .35), 0xa9a294);
  for (var i = 0; i < 6; i++) {
    final at = V3((i % 3 - 1) * .31, 0, (i ~/ 3 - .5) * .31);
    b.lathe(const [
      (.15, -.06, 0x9c9588),
      (.1, -.23, 0x8a8478),
      (0, -.23, 0),
    ], place: (p) => p + at);
    const shells = [0xf3dcc0, 0xd99a6c, 0xeecfae];
    b.ball(
      (9, 12),
      const V3(.135, .18, .135),
      _all(shells[(i % 3 + i ~/ 3) % 3]),
      bump: (t, _) => 1 - .1 * _sin(t) * _cos(t),
      place: (p) => p + at + _y * .09,
    );
  }
  return Grocery(b, .54, const [0xf7e6d0, 0xffffff, 0xffc107]);
}

Grocery _loaf() {
  final b = MeshBuilder((p) => p.rotateX(.35));
  double slash(double u, double a) =>
      _sin(a) > .3 ? math.pow(_sin(u * 14), 8).toDouble() : 0;
  b.surface(
    (16, 18),
    (u, a) {
      final end = math.sqrt(1 - math.pow((u - .5).abs() * 2, 5));
      final height =
          _sin(a) * (_sin(a) > 0 ? .34 : .2) - .03 * slash(u, a) - .05;
      return V3((u - .5) * 1.1, height * end, _cos(a) * .27 * end);
    },
    (u, a) {
      final crust = mixRgb(0xe0a860, 0xa8601c, _ramp(_sin(a), -.6, .9));
      return mixRgb(crust, 0xf6dfae, slash(u, a));
    },
  );
  return Grocery(b, .52, const [0xe0a860, 0xf6dfae, 0xa8601c], gloss: .15);
}

Grocery _citrus(int skin) {
  final b = MeshBuilder();
  b.ball(
    (14, 18),
    const V3(.44, .45, .44),
    (u, a) => _light(skin, .05 + .05 * _sin(a * 11 + u * 60)),
    bump: (t, a) => 1 + .012 * _sin(a * 11 + t * 9) * _sin(t),
  );
  _leaf(b, .34, .1, (p) => p.rotateZ(.3).rotateX(.3) + _y * .43);
  return Grocery(b, .52, [skin, _light(skin), 0x6aa83a], gloss: .6);
}

Grocery _potato(int skin) {
  final b = MeshBuilder((p) => p.rotateZ(-1.17));
  b.ball((13, 16), const V3(.34, .5, .32), (u, a) {
    final spot = _sin(u * 31 + a * 3) * _sin(u * 13 - a * 5);
    return mixRgb(skin, 0x5a3a18, spot > .8 ? .45 : .08 * spot.abs());
  }, bump: (t, a) => 1 + .06 * _sin(a * 2 + 1) * _sin(t));
  return Grocery(b, .54, [skin, _light(skin), 0x8a6a3c], gloss: .15);
}

Grocery _greens() {
  final b = MeshBuilder();
  b.tube(
    (6, 10),
    (u) => _y * (.5 * u - .5),
    (u, _) => .12 + .05 * u,
    (u, _) => mixRgb(0xb8d08a, 0x7aa84a, u),
  );
  for (var i = 0; i < 9; i++) {
    final at = i == 0 ? _y * .28 : polar(.25, i * 2.4, .1 + .1 * _sin(i * 1.7));
    b.ball(
      (8, 10),
      const V3(.19, .19, .19),
      (u, a) => mixRgb(0x3f8a2a, 0x79b84a, .5 + .5 * _sin(a * 4 + u * 19)),
      bump: (t, a) => 1 + .12 * _sin(a * 4) * _sin(t * 5),
      place: (p) => p + at,
    );
  }
  return Grocery(b, .54, const [0x4f9a2c, 0x9ccc52, 0x2f7418], gloss: .15);
}

Grocery _bottle(int liquid, int accent) {
  final b = MeshBuilder();
  b.lathe([
    (0, .56, accent), (.075, .56, accent), (.075, .46, accent), //
    (.06, .46, liquid), (.07, .3, _light(liquid, .12)), (.17, .14, liquid),
    (.18, .04, _label), (.182, .04, _light(accent, .75)), (.182, -.26, _label),
    (.18, -.26, liquid), (.17, -.5, liquid), (0, -.5, 0),
  ]);
  return Grocery(b, .5, [liquid, _light(liquid), accent], gloss: 1);
}

Grocery _can(int tint) {
  final b = MeshBuilder();
  const metal = 0xc4c8cc;
  b.lathe([
    (0, .33, 0xd8dce0), (.25, .33, metal), (.25, .36, 0xe8ecee), //
    (.29, .36, metal), (.29, .3, metal), (.275, .28, tint),
    (.275, .06, _label), (.275, -.06, tint), (.275, -.28, metal),
    (.29, -.3, metal), (.29, -.36, metal), (0, -.36, 0),
  ]);
  return Grocery(b, .56, [tint, _label, metal], gloss: .9);
}

Grocery _jar(int tint) {
  final b = MeshBuilder();
  const lid = 0xd9a441;
  b.lathe([
    (0, .4, 0xf0c060), (.22, .4, lid), (.22, .27, lid), //
    (.2, .25, _light(tint, .35)), (.28, .16, tint), (.283, .05, _label),
    (.283, -.2, tint), (.28, -.3, _dark(tint)), (.24, -.38, tint),
    (0, -.38, 0),
  ]);
  return Grocery(b, .56, [tint, _label, lid], gloss: 1);
}

Grocery _packet(int tint) {
  final b = MeshBuilder(), dark = _dark(tint, .18);
  b.box(const V3(-.28, -.44, -.12), const V3(.28, .44, .12), dark, front: tint);
  for (final side in const [1.0, -1.0]) {
    b.face(
      [
        for (final (x, y) in const [(-.2, -.1), (.2, -.1), (.2, .2), (-.2, .2)])
          V3(x, y, .1205 * side),
      ],
      _label,
      V3.zero,
      overlay: true,
    );
    b.disc(V3(0, .05, .1207 * side), _x * side, _y, .1, dark);
  }
  return Grocery(b, .56, [tint, _label, dark], gloss: .35);
}
