import 'dart:math' as math;
import 'dart:typed_data';

/// A point or direction in 3D space.
class V3 {
  final double x;
  final double y;
  final double z;

  const V3(this.x, this.y, this.z);

  static const zero = V3(0, 0, 0);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));

  V3 get normalized {
    final l = length;
    return l < 1e-9 ? const V3(0, 0, 1) : this * (1 / l);
  }

  V3 rotateX(double a) {
    final c = math.cos(a), s = math.sin(a);
    return V3(x, y * c - z * s, y * s + z * c);
  }

  V3 rotateY(double a) {
    final c = math.cos(a), s = math.sin(a);
    return V3(x * c + z * s, y, -x * s + z * c);
  }

  V3 rotateZ(double a) {
    final c = math.cos(a), s = math.sin(a);
    return V3(x * c - y * s, x * s + y * c, z);
  }
}

/// Blends two 0xRRGGBB colours.
int mixRgb(int a, int b, double t) {
  final k = t.clamp(0.0, 1.0);
  int channel(int shift) {
    final from = (a >> shift) & 0xff, to = (b >> shift) & 0xff;
    return (from + (to - from) * k).round() << shift;
  }

  return channel(16) | channel(8) | channel(0);
}

/// Triangles with a normal and a colour per vertex, wound to face outwards.
class Mesh {
  final Float32List positions;
  final Float32List normals;
  final Uint8List colors;
  final Uint16List indices;

  /// Triangles from here on are printed on the surface: they are drawn last.
  final int overlayStart;

  /// Strength of the highlight, from 0 (matte) to 1 (glossy).
  final double gloss;

  Mesh._(
    this.positions,
    this.normals,
    this.colors,
    this.indices,
    this.overlayStart,
    this.gloss,
  );

  /// Distance from the origin to the farthest vertex.
  late final double radius = () {
    var farthest = 0.0;
    for (var i = 0; i < positions.length; i += 3) {
      final x = positions[i], y = positions[i + 1], z = positions[i + 2];
      farthest = math.max(farthest, x * x + y * y + z * z);
    }
    return math.sqrt(farthest);
  }();

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;
}

typedef Placement = V3 Function(V3 point);

V3 _inPlace(V3 p) => p;

/// The point at [angle] around the y axis.
V3 polar(double radius, double angle, [double y = 0]) =>
    V3(math.cos(angle) * radius, y, math.sin(angle) * radius);

/// Collects closed shapes into one [Mesh]. Each has a place in the model, and
/// the one given to the builder itself turns the model as a whole.
class MeshBuilder {
  final Placement _model;

  MeshBuilder([this._model = _inPlace]);

  final _positions = <double>[];
  final _normals = <double>[];
  final _colors = <int>[];
  final _indices = <int>[];
  final _overlay = <int>[];

  int _vertex(V3 p, V3 n, int rgb) {
    _positions.addAll([p.x, p.y, p.z]);
    _normals.addAll([n.x, n.y, n.z]);
    _colors.addAll([(rgb >> 16) & 0xff, (rgb >> 8) & 0xff, rgb & 0xff]);
    return _positions.length ~/ 3 - 1;
  }

  /// A closed surface: [point] runs pole to pole along `u`, from 0 to 1, and
  /// around the shape by the angle `a`.
  void surface(
    (int rows, int columns) grid,
    V3 Function(double u, double a) point,
    int Function(double u, double a) color, [
    Placement place = _inPlace,
  ]) {
    final (rows, columns) = grid;
    double angle(int j) => j / columns * 2 * math.pi;
    final points = [
      for (var i = 0; i <= rows; i++)
        for (var j = 0; j < columns; j++)
          _model(place(point(i / rows, angle(j)))),
    ];
    final center = points.reduce((a, b) => a + b) * (1 / points.length);

    final triangles = <int>[];
    for (var i = 0; i < rows * columns; i += columns) {
      for (var j = 0; j < columns; j++) {
        final a = i + j, b = i + (j + 1) % columns;
        triangles.addAll([a, b, a + columns, b, b + columns, a + columns]);
      }
    }

    final normals = List.filled(points.length, V3.zero);
    var volume = 0.0;
    for (var t = 0; t < triangles.length; t += 3) {
      final [a, b, c] = [for (var k = 0; k < 3; k++) points[triangles[t + k]]];
      final n = (b - a).cross(c - a);
      volume += (a - center).dot(n);
      for (var k = 0; k < 3; k++) {
        normals[triangles[t + k]] += n;
      }
    }
    final sign = volume < 0 ? -1.0 : 1.0;

    // Where the ends of a ring meet, the normals must meet too.
    final last = rows * columns;
    if ((points[1] - points[last + 1]).length < 1e-6) {
      for (var j = 0; j < columns; j++) {
        normals[j] = normals[last + j] = normals[j] + normals[last + j];
      }
    }
    // The points of a pole coincide, so they must share one normal.
    for (final start in [0, last]) {
      final end = start + columns;
      final width = (points[start] - points[start + columns ~/ 2]).length;
      if (width > 1e-6) continue;
      final sum = normals.sublist(start, end).reduce((a, b) => a + b);
      normals.fillRange(start, end, sum);
    }

    final base = _positions.length ~/ 3;
    for (var i = 0; i < points.length; i++) {
      final rgb = color((i ~/ columns) / rows, angle(i % columns));
      _vertex(points[i], normals[i].normalized * sign, rgb);
    }
    final inOrder = sign > 0 ? triangles : triangles.reversed;
    _indices.addAll(inOrder.map((i) => base + i));
  }

  /// A surface around the y axis, closed at both ends. [profile] gives the
  /// radius and the height.
  void round(
    (int, int) grid,
    (num, double) Function(double u, double a) profile,
    int Function(double u, double a) color, [
    Placement place = _inPlace,
  ]) => surface(
    grid,
    (u, a) {
      final (radius, y) = profile(u, a);
      return polar(u <= 0 || u >= 1 ? 0 : radius.toDouble(), a, y);
    },
    color,
    place,
  );

  /// A ball stretched to [size], with dents and bumps where [bump] is not 1.
  void ball(
    (int, int) grid,
    V3 size,
    int Function(double u, double a) color, {
    double Function(double t, double a)? bump,
    Placement place = _inPlace,
  }) => surface(
    grid,
    (u, a) {
      final t = u * math.pi, p = polar(math.sin(t), a, math.cos(t));
      return V3(p.x * size.x, p.y * size.y, p.z * size.z) *
          (bump?.call(t, a) ?? 1);
    },
    color,
    place,
  );

  /// A round tube along [path], which must stay in a plane of constant z. It
  /// is closed at both ends, unless they meet in a [ring].
  void tube(
    (int, int) grid,
    V3 Function(double u) path,
    double Function(double u, double a) radius,
    int Function(double u, double a) color, {
    Placement place = _inPlace,
    bool ring = false,
  }) => surface(
    grid,
    (u, a) {
      final d = ring
          ? path(u + .01) - path(u - .01)
          : path(math.min(u + .01, 1)) - path(math.max(u - .01, 0));
      final r = !ring && (u <= 0 || u >= 1) ? 0.0 : radius(u, a);
      final side = V3(-d.y, d.x, 0).normalized;
      return path(u) + side * (math.cos(a) * r) + V3(0, 0, math.sin(a) * r);
    },
    color,
    place,
  );

  /// A flat convex polygon facing away from [inside]. An [overlay] is printed
  /// on top of the shape instead of being part of it.
  void face(
    List<V3> points,
    int rgb,
    V3 inside, {
    bool overlay = false,
    Placement place = _inPlace,
  }) {
    var corners = [for (final p in points) _model(place(p))];
    var n = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized;
    if (n.dot(corners[0] - _model(place(inside))) < 0) {
      corners = corners.reversed.toList();
      n = n * -1;
    }
    final base = _positions.length ~/ 3;
    for (final p in corners) {
      _vertex(p, n, rgb);
    }
    for (var i = 1; i < corners.length - 1; i++) {
      (overlay ? _overlay : _indices).addAll([base, base + i, base + i + 1]);
    }
  }

  /// A flat shape with an [outline] and some thickness along z, from 0.
  void prism(
    List<V3> outline,
    double depth,
    int front,
    int Function(int side) side, [
    Placement place = _inPlace,
  ]) {
    final far = V3(0, 0, depth), n = outline.length;
    final inside = outline.reduce((a, b) => a + b) * (1 / n) + far * .5;
    face([for (final p in outline) p + far], front, inside, place: place);
    face(outline, front, inside, place: place);
    for (var i = 0; i < n; i++) {
      final a = outline[i], b = outline[(i + 1) % n];
      face([a, b, b + far, a + far], side(i), inside, place: place);
    }
  }

  /// A round spot printed on a surface that faces along [right] x [up].
  void disc(V3 center, V3 right, V3 up, double radius, int rgb) {
    final n = right.cross(up);
    face(
      [
        for (var a = 0.0; a < 6.2; a += math.pi / 6)
          center + n * .004 + (right * math.cos(a) + up * math.sin(a)) * radius,
      ],
      rgb,
      center - n,
      overlay: true,
    );
  }

  /// A box between two corners. The side that faces the front may have a
  /// colour of its own.
  void box(
    V3 low,
    V3 high,
    int rgb, {
    int? front,
    Placement place = _inPlace,
  }) => prism(
    [
      low,
      V3(high.x, low.y, low.z),
      V3(high.x, high.y, low.z),
      V3(low.x, high.y, low.z),
    ],
    high.z - low.z,
    front ?? rgb,
    (_) => rgb,
    place,
  );

  /// A solid of revolution with a crisp edge at every point of the [profile].
  /// Each point is followed by the colour of what lies below it.
  void lathe(
    List<(double radius, double y, int color)> profile, {
    int sides = 20,
    Placement place = _inPlace,
  }) {
    V3 at(V3 p) => _model(place(p));
    for (var s = 0; s < profile.length - 1; s++) {
      final (r0, y0, color) = profile[s];
      final (r1, y1, _) = profile[s + 1];
      final base = _positions.length ~/ 3;
      for (var j = 0; j < sides; j++) {
        final angle = j / sides * 2 * math.pi;
        // Profiles run from top to bottom.
        final n = polar(y0 - y1, angle, r1 - r0).normalized;
        final normal = (at(n) - at(V3.zero)).normalized;
        _vertex(at(polar(r0, angle, y0)), normal, color);
        _vertex(at(polar(r1, angle, y1)), normal, color);
        final a = base + j * 2, b = base + (j + 1) % sides * 2;
        _indices.addAll([a, b, a + 1, b, b + 1, a + 1]);
      }
    }
  }

  Mesh build({double gloss = .5}) => Mesh._(
    Float32List.fromList(_positions),
    Float32List.fromList(_normals),
    Uint8List.fromList(_colors),
    Uint16List.fromList([..._indices, ..._overlay]),
    _indices.length ~/ 3,
    gloss,
  );
}
