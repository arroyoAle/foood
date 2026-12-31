import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'groceries.dart';
import 'mesh.dart';

/// One unit of 3D space is this many logical pixels when nothing is tilted.
const double unit = 100;

const double restFov = 30;

/// Distance at which the default camera shows the z = 0 plane at 1:1 scale.
double restDistance(Size size) =>
    size.height / 2 / unit / math.tan(restFov * math.pi / 360);

/// A perspective camera that maps 3D space onto a canvas of [size].
class Camera {
  final Size size;
  final V3 eye;
  late final V3 right;
  late final V3 up;
  late final V3 back;
  late final double focal;

  Camera({
    required this.size,
    required this.eye,
    V3 target = V3.zero,
    double roll = 0,
    double fov = restFov,
  }) {
    back = (eye - target).normalized;
    right = V3(math.sin(roll), math.cos(roll), 0).cross(back).normalized;
    up = back.cross(right);
    focal = size.height / 2 / math.tan(fov * math.pi / 360);
  }

  /// Looks straight at the screen, so 3D and Flutter coordinates line up.
  factory Camera.rest(Size size) =>
      Camera(size: size, eye: V3(0, 0, restDistance(size)));

  double depth(V3 p) => (eye - p).dot(back);

  /// Where [p] lands on the canvas. Only valid in front of the camera.
  Offset project(V3 p) {
    final d = p - eye;
    final z = math.max(-d.dot(back), .05);
    return Offset(
      size.width / 2 + focal * d.dot(right) / z,
      size.height / 2 - focal * d.dot(up) / z,
    );
  }

  /// Canvas size of one unit of 3D space at [p].
  double scaleAt(V3 p) => focal / math.max(depth(p), .05);

  /// Whether something at [p] that extends [reach] around it can be in view.
  bool sees(V3 p, double reach) {
    if (depth(p) <= reach + .2) return true;
    final spread = focal * reach / (depth(p) - reach);
    return (Offset.zero & size).inflate(spread).contains(project(p));
  }

  /// Maps 3D space to homogeneous canvas coordinates.
  late final Matrix4 matrix = () {
    final cx = size.width / 2, cy = size.height / 2;
    final tx = -right.dot(eye), ty = -up.dot(eye), tz = -back.dot(eye);
    List<double> column(double r, double u, double b, double z) => [
      focal * r - cx * b,
      -focal * u - cy * b,
      z,
      -b,
    ];
    return Matrix4.fromList([
      ...column(right.x, up.x, back.x, 0),
      ...column(right.y, up.y, back.y, 0),
      ...column(right.z, up.z, back.z, 0),
      ...column(tx, ty, tz, 1),
    ]);
  }();

  /// Transform for a Flutter widget lying on the z = 0 plane.
  Matrix4 get widgetTransform => atCanvasScale(
    matrix.clone()
      ..scaleByDouble(1 / unit, -1 / unit, 1, 1)
      ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1),
    at: size.center(Offset.zero),
  );

  V3 toWorld(Offset p, [double z = 0]) =>
      V3((p.dx - size.width / 2) / unit, (size.height / 2 - p.dy) / unit, z);
}

/// Scales the numbers of [m] to suit the text drawn with it, which does not
/// change what a perspective matrix shows.
///
/// Impeller goes by the numbers alone to decide how large to draw letters
/// before it tilts them. If they are far too large it runs out of space, and
/// all text in the app stays broken from then on. If they change in every
/// frame, it draws every letter again in every frame. So this picks one of
/// three sizes, by how large the text around [at] appears.
Matrix4 atCanvasScale(Matrix4 m, {Offset at = Offset.zero}) {
  final s = m.storage;
  final x = s[0] * at.dx + s[4] * at.dy + s[12];
  final y = s[1] * at.dx + s[5] * at.dy + s[13];
  final w = math.max(s[3] * at.dx + s[7] * at.dy + s[15], .05);
  double shown(int column) =>
      Offset(
        s[column] * w - x * s[column + 3],
        s[column + 1] * w - y * s[column + 3],
      ).distance /
      (w * w);
  // Text that is even larger rushes past too fast to look sharp anyway.
  final size = switch (math.max(shown(0), shown(4))) {
    < .5 => .48,
    < 1.15 => 1,
    _ => 2,
  };
  final basis = math.max(
    Offset(s[0], s[1]).distance,
    Offset(s[4], s[5]).distance,
  );
  if (basis < 1e-9) return m;
  final k = size / basis;
  for (var i = 0; i < 16; i++) {
    s[i] *= k;
  }
  return m;
}

Matrix4 pose({
  V3 position = V3.zero,
  double rx = 0,
  double ry = 0,
  double rz = 0,
  double scale = 1,
}) => Matrix4.translationValues(position.x, position.y, position.z)
  ..rotateX(rx)
  ..rotateY(ry)
  ..rotateZ(rz)
  ..scaleByDouble(scale, scale, scale, 1);

V3 transformPoint(Matrix4 m, V3 p) {
  final s = m.storage;
  return V3(
    s[0] * p.x + s[4] * p.y + s[8] * p.z + s[12],
    s[1] * p.x + s[5] * p.y + s[9] * p.z + s[13],
    s[2] * p.x + s[6] * p.y + s[10] * p.z + s[14],
  );
}

V3 transformDirection(Matrix4 m, V3 p) =>
    transformPoint(m, p) - transformPoint(m, V3.zero);

final _key = const V3(-.32, .52, .8).normalized;
final _half = (_key + const V3(0, 0, 1)).normalized;
final _meshPaint = Paint();

/// Collects triangles and draws them all at once, which is much faster than
/// one by one. It can be used again after that.
class Triangles {
  var _points = Float32List(2048);
  var _colors = Int32List(1024);
  int _count = 0;

  void triangle(Offset a, Offset b, Offset c, Color color) {
    if (_colors.length < _count + 3) {
      _points = Float32List(_points.length * 2)..setAll(0, _points);
      _colors = Int32List(_colors.length * 2)..setAll(0, _colors);
    }
    final value = color.toARGB32();
    for (final p in [a, b, c]) {
      _points[_count * 2] = p.dx;
      _points[_count * 2 + 1] = p.dy;
      _colors[_count++] = value;
    }
  }

  /// A quad with [a] and [d] in opposite corners.
  void quad(Offset a, Offset b, Offset c, Offset d, Color color) {
    triangle(a, b, c, color);
    triangle(c, b, d, color);
  }

  void draw(Canvas canvas, [Paint? paint]) {
    if (_count == 0) return;
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_points, 0, _count * 2),
      colors: Int32List.sublistView(_colors, 0, _count),
    );
    canvas.drawVertices(vertices, BlendMode.dst, paint ?? _meshPaint);
    vertices.dispose();
    _count = 0;
  }
}

/// Records a drawing, so that it can be drawn again in next to no time.
ui.Picture record(void Function(Canvas canvas) draw) {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  return recorder.endRecording();
}

// Working memory for [drawMesh], kept so that a frame leaves little garbage.
const _buckets = 256;
final _heads = Int32List(_buckets);
var _points = Float32List(0), _depths = Float32List(0);
var _colors = Int32List(0), _next = Int32List(0);
var _order = Uint16List(0);

/// Draws [mesh] with lighting, back-to-front.
///
/// [fade] blends it towards [fog], for objects far in the background.
void drawMesh(
  Canvas canvas,
  Camera camera,
  Matrix4 model,
  Mesh mesh, {
  double fade = 0,
  int fog = 0x1a110a,
}) {
  final s = model.storage;
  final scale = V3(s[0], s[1], s[2]).length;
  final inverseScale = scale < 1e-6 ? 0.0 : 1 / scale;

  final origin = V3(s[12], s[13], s[14]);
  final reach = mesh.radius * scale;
  // Skip what is out of view, or so close that it touches the lens.
  if (camera.depth(origin) - reach < .2 || !camera.sees(origin, reach)) return;

  final n = mesh.vertexCount, triangles = mesh.triangleCount;
  if (_depths.length < n) {
    _points = Float32List(n * 2);
    _depths = Float32List(n);
    _colors = Int32List(n);
  }
  if (_next.length < triangles) {
    _next = Int32List(triangles);
    _order = Uint16List(triangles * 3);
  }
  final points = _points, depths = _depths, colors = _colors;
  final positions = mesh.positions, normals = mesh.normals;
  final paint = mesh.colors;

  final m = camera.matrix.multiplied(model).storage;
  double turned(V3 axis, int column) =>
      s[column] * axis.x + s[column + 1] * axis.y + s[column + 2] * axis.z;

  // The lights as seen from the model, so its normals need no turning.
  final kx = turned(_key, 0) * inverseScale;
  final ky = turned(_key, 4) * inverseScale;
  final kz = turned(_key, 8) * inverseScale;
  final hx = turned(_half, 0) * inverseScale;
  final hy = turned(_half, 4) * inverseScale;
  final hz = turned(_half, 8) * inverseScale;
  final gx = s[1] * inverseScale;
  final gy = s[5] * inverseScale;
  final gz = s[9] * inverseScale;
  final gloss = 190 * mesh.gloss;
  final keep = 1 - fade;
  final fogR = ((fog >> 16) & 0xff) * fade;
  final fogG = ((fog >> 8) & 0xff) * fade;
  final fogB = (fog & 0xff) * fade;

  var nearest = double.infinity, farthest = -double.infinity;
  for (var i = 0, j = 0; i < n; i++, j += 3) {
    final px = positions[j], py = positions[j + 1], pz = positions[j + 2];
    final d = m[3] * px + m[7] * py + m[11] * pz + m[15];
    depths[i] = d;
    if (d < nearest) nearest = d;
    if (d > farthest) farthest = d;
    points[i * 2] = (m[0] * px + m[4] * py + m[8] * pz + m[12]) / d;
    points[i * 2 + 1] = (m[1] * px + m[5] * py + m[9] * pz + m[13]) / d;

    final mx = normals[j], my = normals[j + 1], mz = normals[j + 2];
    final lit = mx * kx + my * ky + mz * kz;
    final spec = mx * hx + my * hy + mz * hz;
    final ny = mx * gx + my * gy + mz * gz;
    var shine = 0.0;
    if (spec > .7) {
      final p2 = spec * spec, p4 = p2 * p2, p8 = p4 * p4, p16 = p8 * p8;
      shine = gloss * p16 * p8;
    }
    // Warm bounce light from below keeps the shaded side readable.
    final light = .53 + (lit > 0 ? .56 * lit : 0.0) + (ny > 0 ? .08 * ny : 0.0);
    final bounce = ny < 0 ? -ny * 16 : 0.0;
    final cr = (paint[j] * light + shine + bounce) * keep + fogR;
    final cg = (paint[j + 1] * light + shine + bounce * .6) * keep + fogG;
    final cb = (paint[j + 2] * light + shine * .92) * keep + fogB;
    colors[i] =
        0xff000000 |
        ((cr > 255 ? 255 : cr.toInt()) << 16) |
        ((cg > 255 ? 255 : cg.toInt()) << 8) |
        (cb > 255 ? 255 : cb.toInt());
  }

  // Keep the triangles that face the camera and bucket them by depth.
  final heads = _heads..fillRange(0, _buckets, -1);
  final next = _next, order = _order;
  final span = farthest - nearest;
  final toBucket = span < 1e-6 ? 0.0 : (_buckets - 1) / span / 3;
  final from = nearest * 3;
  final ids = mesh.indices;
  final overlayStart = mesh.overlayStart;
  bool faces(int i0, int i1, int i2) {
    final ax = points[i0 * 2], ay = points[i0 * 2 + 1];
    // The y axis points down on screen.
    return (points[i1 * 2] - ax) * (points[i2 * 2 + 1] - ay) <
        (points[i1 * 2 + 1] - ay) * (points[i2 * 2] - ax);
  }

  for (var t = 0; t < overlayStart; t++) {
    final i0 = ids[t * 3], i1 = ids[t * 3 + 1], i2 = ids[t * 3 + 2];
    if (!faces(i0, i1, i2)) continue;
    final d = depths[i0] + depths[i1] + depths[i2];
    final bucket = ((d - from) * toBucket).toInt();
    next[t] = heads[bucket];
    heads[bucket] = t;
  }

  var o = 0;
  void emit(int t) {
    order[o++] = ids[t * 3];
    order[o++] = ids[t * 3 + 1];
    order[o++] = ids[t * 3 + 2];
  }

  for (var bucket = _buckets - 1; bucket >= 0; bucket--) {
    for (var t = heads[bucket]; t >= 0; t = next[t]) {
      emit(t);
    }
  }
  for (var t = overlayStart; t < triangles; t++) {
    if (faces(ids[t * 3], ids[t * 3 + 1], ids[t * 3 + 2])) emit(t);
  }
  if (o == 0) return;

  final vertices = ui.Vertices.raw(
    VertexMode.triangles,
    Float32List.sublistView(points, 0, n * 2),
    colors: Int32List.sublistView(colors, 0, n),
    indices: Uint16List.sublistView(order, 0, o),
  );
  canvas.drawVertices(vertices, BlendMode.dst, _meshPaint);
  vertices.dispose();
}

final _decals = <String, TextPainter>{};

/// Draws a grocery, including anything printed on it.
void drawGrocery(
  Canvas canvas,
  Camera camera,
  Matrix4 model,
  Grocery grocery, {
  double fade = 0,
}) {
  drawMesh(canvas, camera, model, grocery.mesh, fade: fade);
  if (fade > .5) return;
  for (final Decal(:text, origin: at, right: r) in grocery.decals) {
    final n = r.cross(const V3(0, 1, 0));
    final origin = transformPoint(model, at);
    if (transformDirection(model, n).dot(camera.eye - origin) <= 0) continue;
    if (camera.depth(origin) < .3) continue;
    final painter = _decals[text] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xff1b4f86),
          fontFamily: 'Roboto',
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final m = camera.matrix.multiplied(model)
      ..multiply(
        Matrix4.fromList([
          r.x,
          r.y,
          r.z,
          0,
          0,
          -1,
          0,
          0,
          n.x,
          n.y,
          n.z,
          0,
          at.x,
          at.y,
          at.z,
          1, //
        ]),
      )
      ..scaleByDouble(.0075, .0075, .0075, 1);
    canvas.save();
    canvas.transform(atCanvasScale(m).storage);
    painter.paint(canvas, -painter.size.center(Offset.zero));
    canvas.restore();
  }
}
