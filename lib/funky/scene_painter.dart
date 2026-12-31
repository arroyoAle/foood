import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'funky_parts.dart';
import 'groceries.dart';
import 'mesh.dart';
import 'scene3d.dart';
import 'snapshot.dart';
import 'timeline.dart';

const _tomato = 0xe4572e, _amber = 0xffc107, _leaf = 0x5b8c3a;
const _ember = Color(0xffffb43c);

Color _rgb(int color) => Color(0xff000000 | color);

Paint _fill(Color color) => Paint()..color = color;

/// A glowing spark thrown off a rail while a row is dragged.
class Spark {
  Offset position;
  Offset velocity;
  double life = 1;

  Spark(this.position, this.velocity);
}

/// The giant words behind the flying cards. They are kept as images, because
/// such large letters take too long to draw while the animation is running.
class Lettering {
  static const _sharpness = 2.0;
  static const _colors = [_amber, _tomato, 0x7fb24a];

  final _images = <int, ui.Image>{};

  /// Draws the word in one of three colours, unless that has been done before.
  ui.Image prepare(int color) => _images.putIfAbsent(color, () {
    final word = TextPainter(
      text: TextSpan(
        children: [
          for (final style in PaintingStyle.values)
            TextSpan(
              text: 'REORDER ',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 100,
                fontWeight: FontWeight.w900,
                foreground: _fill(_rgb(_colors[color]))
                  ..style = style
                  ..strokeWidth = 2.4,
              ),
            ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final picture = record((canvas) {
      canvas.scale(_sharpness);
      word.paint(canvas, Offset.zero);
    });
    final size = word.size * _sharpness;
    final image = picture.toImageSync(size.width.ceil(), size.height.ceil());
    picture.dispose();
    word.dispose();
    return image;
  });

  void paint(Canvas canvas, int color, Paint paint) {
    final image = prepare(color);
    final source =
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    final size = source.size / _sharpness;
    for (final x in const [-1.5, -.5, .5]) {
      final place = Offset(x * size.width, -size.height / 2) & size;
      canvas.drawImageRect(image, source, place, paint);
    }
  }

  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
  }
}

/// How long the screen trembles after the list lands, in seconds.
const double landingShake = 1.2;

/// What the scene painters read. The stage updates it before every frame.
class SceneState {
  Size size = Size.zero;

  /// Progress in seconds, from 0 (regular) to [sequenceLength] (reorder).
  double time = 0;
  double clock = 0;

  /// Moment the list last landed back in regular mode.
  double landedAt = -9;
  bool transitioning = false;
  bool animate = true;
  Offset button = Offset.zero;
  Color page = const Color(0xffffffff);
  CameraPath? path;
  List<CardActor> cards = const [];
  List<(TextShot, TextShot)> texts = const [];
  final sparks = <Spark>[];
  final lettering = Lettering();

  /// A wave rolling over the floor after a row is dropped.
  (Offset, double)? ripple;

  Offset get shake {
    if (!animate) return Offset.zero;
    final since = clock - landedAt;
    var strength = since < landingShake ? .09 * math.exp(-6 * since) : 0.0;
    if (transitioning) {
      strength += .05 * bell(time, 3.28, 3.85) + .06 * bell(time, .5, 1);
    }
    return Offset(math.sin(clock * 47), math.cos(clock * 39)) * strength;
  }

  /// How the app bar and toolbar move along with the camera.
  Matrix4? get chromeTransform {
    final weight = transitioning && time > 0
        ? 1 - easeInOut(segment(time, .62, chromeSettled))
        : 0.0;
    final shake = this.shake;
    if (weight <= 0 && shake.distance < .001) return null;
    return path?.at(time, weight: weight, shake: shake).widgetTransform;
  }
}

/// Paints the world behind the app bar and toolbar: the floor, and during the
/// transition the whole list in 3D.
class ScenePainter extends CustomPainter {
  final SceneState state;

  ScenePainter(this.state, Listenable repaint) : super(repaint: repaint);

  @override
  bool shouldRepaint(ScenePainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    if (state.path == null || state.time <= 0 && !state.transitioning) {
      canvas.drawColor(state.page, BlendMode.src);
      return;
    }
    canvas.clipRect(Offset.zero & size);
    _Frame(canvas, state).paint();
  }
}

/// Paints the sparks, which fly above the list.
void paintSparks(Canvas canvas, SceneState state) {
  for (final Spark(:position, :velocity, :life) in state.sparks) {
    _glow(position, position - velocity * .025, 2.4 * life, _ember, life);
  }
  _triangles.draw(canvas, _light);
}

final _triangles = Triangles();
final _light = Paint()..blendMode = BlendMode.plus;

/// Adds a glowing line. It appears once [_triangles] are drawn with [_light].
void _glow(Offset a, Offset b, double width, Color color, double alpha) {
  if (alpha <= .01 || width <= .05) return;
  final d = b - a, length = d.distance;
  final along = length < .001 ? const Offset(.5, 0) : d / length / 2;
  final across = Offset(-along.dy, along.dx);
  for (final (width, color) in [
    (width * 3.2, color.withValues(alpha: alpha * .28)),
    (
      width,
      Color.lerp(color, const Color(0xffffffff), .5)!.withValues(alpha: alpha),
    ),
  ]) {
    final x = along * width, y = across * width;
    _triangles.quad(a - x + y, a - x - y, b + x + y, b + x - y, color);
  }
}

/// The groceries floating behind the list.
const giantNames = [
  'avocado', 'donut', 'watermelon', 'pizza', 'pineapple', 'chilli', 'orange', //
];

/// Random numbers that never change, so every frame agrees on them.
final _dice = () {
  final random = math.Random(7);
  return List.generate(4096, (_) => random.nextDouble());
}();

double _roll(int a, int b) => _dice[(a * 61 + b * 977) % _dice.length];

/// Points on a circle around [center] on the floor.
Iterable<V3> _circle(V3 center, int sides, double Function(double a) radius) =>
    Iterable.generate(sides, (i) {
      final a = i / sides * 2 * math.pi, r = radius(a);
      return center + V3(math.cos(a) * r, math.sin(a) * r, 0);
    });

class _Frame {
  final Canvas canvas;
  final SceneState state;

  _Frame(this.canvas, this.state);

  late final size = state.size, t = state.time, clock = state.clock;

  /// Action time: [t] with the slow motion applied.
  late final a = actionTime(t);
  late final Camera camera = state.path!.at(t, shake: state.shake);
  late final V3 button = _at(state.button);

  /// Tilt of the whole list while the camera moves around it.
  late final double tilt = math.sin(math.pi * easeInOut(segment(a, .22, 1.85)));

  late final Matrix4 world = pose(
    position: V3(0, .1 * tilt, -.3 * tilt),
    rx: -.42 * tilt,
    ry: .16 * tilt,
    rz: .1 * tilt,
  );

  void paint() {
    _floor();
    if (state.transitioning) _lettering();
    _giants();
    // Behind the list, so nothing changes when the real one takes over.
    _vignette(.5 * easeInOut(segment(a, .9, 1.9)));
    if (!state.transitioning) return;
    _rings();
    _rails();
    _texts();
    _cards();
    _bits();
    _dockingSparks();
    _streaks();
    _flare();
    _vignette(.35 * bell(t, .4, 2.4));
  }

  // --- The floor ---

  void _floor() {
    // Three waves of colour, then the night floor, all from the button. Each
    // covers the one before, so start from the last one that fills the view.
    final night = segment(a, .26, 1.25);
    final clip = _wave(night, .2);
    if (night <= 0 || clip != null) {
      canvas.drawColor(state.page, BlendMode.src);
      final waves = [
        (segment(a, .04, .95), _tomato, .25, 0.0),
        (segment(a, .14, 1.08), _amber, -.25, 0.0),
        (night, _leaf, .2, .16),
      ];
      final first = waves.lastIndexWhere((w) => _wave(w.$1, 0, w.$4) == null);
      for (final (x, color, wobble, extra) in waves.skip(math.max(first, 0))) {
        if (x <= 0) continue;
        final path = _wave(x, wobble, extra);
        path == null
            ? canvas.drawColor(_rgb(color), BlendMode.src)
            : canvas.drawPath(path, _fill(_rgb(color)));
      }
    }
    if (night <= 0) return;
    canvas.save();
    if (clip != null) canvas.clipPath(clip);
    canvas.drawColor(nightFloor, BlendMode.src);
    canvas.drawPaint(
      Paint()
        ..shader = ui.Gradient.radial(
          camera.project(V3.zero),
          camera.scaleAt(V3.zero) * 4.6,
          const [Color(0xff4a2e12), Color(0x00201409)],
        ),
    );
    _dots();
    _floorRings();
    canvas.restore();
  }

  /// Outline of a wave [x] of its way over the floor, or null once it fills
  /// the view.
  Path? _wave(double x, double wobble, [double extra = 0]) {
    final scale = size.height / 760;
    final radius = 8.6 * easeInOut(x) * scale + 34 * math.pow(x, 5) + extra;
    if (radius > 16 * scale) return null;
    final points = _circle(button, 120, (angle) {
      final wave =
          .10 * math.sin(angle * 7 + clock * 2) +
          .05 * math.sin(angle * 13 - clock * 3);
      return radius + wave * math.min(radius, 8) * wobble;
    }).toList();
    // Cut off what lies behind the camera.
    const near = .4;
    final result = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final p = points[i], q = points[(i + 1) % points.length];
      final dp = camera.depth(p), dq = camera.depth(q);
      if (dp >= near) result.add(camera.project(p));
      if ((dp >= near) != (dq >= near)) {
        result.add(camera.project(p + (q - p) * ((near - dp) / (dq - dp))));
      }
    }
    return Path()..addPolygon(result, true);
  }

  static const _dotSizes = 5;
  static final _dotBins = List.filled(_dotSizes, Float32List(0));
  static final _dotCounts = Int32List(_dotSizes);

  void _dots() {
    const gap = .22;
    final nx = ((size.width / 2 / unit + 2.6 * tilt) / gap).ceil();
    final ny = ((size.height / 2 / unit + 2.2 * tilt) / gap).ceil();
    final most = (2 * nx + 1) * (2 * ny + 1) * 2;
    if (_dotBins[0].length < most) {
      for (var i = 0; i < _dotSizes; i++) {
        _dotBins[i] = Float32List(most);
      }
    }
    _dotCounts.fillRange(0, _dotSizes, 0);

    final m = camera.matrix.storage;
    final right = size.width + 4, bottom = size.height + 4;
    for (var i = -nx; i <= nx; i++) {
      final x = i * gap, fromX = x - button.x;
      for (var j = -ny; j <= ny; j++) {
        final y = j * gap;
        final depth = m[3] * x + m[7] * y + m[15];
        if (depth < 1) continue;
        final px = (m[0] * x + m[4] * y + m[12]) / depth;
        final py = (m[1] * x + m[5] * y + m[13]) / depth;
        if (px < -4 || py < -4 || px > right || py > bottom) continue;
        final fromY = y - button.y;
        final away = math.sqrt(fromX * fromX + fromY * fromY);
        final s = .5 + .5 * math.sin(away * 3.2 - clock * 2.2);
        final bin = (s * s * s * (_dotSizes - .01)).toInt();
        final at = _dotCounts[bin];
        _dotBins[bin][at] = px;
        _dotBins[bin][at + 1] = py;
        _dotCounts[bin] = at + 2;
      }
    }

    final zoom = camera.scaleAt(V3.zero) / unit;
    for (var i = 0; i < _dotSizes; i++) {
      final k = i / (_dotSizes - 1);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.sublistView(_dotBins[i], 0, _dotCounts[i]),
        Paint()
          // The smallest look the same either way, and squares are quicker.
          ..strokeCap = i == 0 ? StrokeCap.square : StrokeCap.round
          ..strokeWidth = (1.5 + 3.6 * k) * zoom
          ..color = Color.fromRGBO(245, 184, 69, .16 + .36 * k),
      );
    }
  }

  void _floorRings() {
    for (var i = 0; i < 5; i++) {
      final r = ((i + clock * .22) % 5) * 1.8;
      _ring(button, r, 1.1, const Color(0xffc88a2c), .3 * (1 - r / 9));
    }
    if (state.ripple case (final at, final start)) {
      final age = segment(clock - start, 0, .9);
      for (final lag in const [0.0, .25]) {
        final r = easeOut(math.max(0, age - lag)) * 3.4;
        _ring(_at(at), r, 2.4, _ember, .8 * (1 - age));
      }
    }
  }

  void _ring(V3 center, double r, double width, Color color, double alpha) {
    if (alpha <= .01 || r <= .01) return;
    final points = _circle(center, 72, (_) => r).toList();
    if (points.any((p) => camera.depth(p) < .4)) return;
    final path = Path()..addPolygon([...points.map(camera.project)], true);
    for (final (wide, faint) in const [(3, .25), (1, 1)]) {
      canvas.drawPath(
        path,
        _fill(color.withValues(alpha: alpha * faint))
          ..style = PaintingStyle.stroke
          ..blendMode = BlendMode.plus
          ..strokeWidth = width * wide,
      );
    }
  }

  void _rings() {
    for (var i = 0; i < 3; i++) {
      final u = segment(t, .5 + i * .1, 1.35 + i * .14);
      if (u > 0) _ring(button, .2 + 9 * easeOut(u), 3, _ember, (1 - u) * .9);
    }
  }

  // --- Behind the list ---

  void _lettering() {
    final show = bell(t, .6, 2.5);
    if (show <= .01) return;
    final paint = _fill(Color.fromRGBO(0, 0, 0, .42 * show))
      ..filterQuality = FilterQuality.low;
    for (var i = 0; i < 8; i++) {
      final slide = (i.isOdd ? 1 : -1) * (t - 1.5) * 1.6 + (i % 3 - 1) * 1.3;
      final at = pose(position: V3(slide, 5.6 - i * 1.55, -1.1), rz: .1);
      _onPlane(at, () => state.lettering.paint(canvas, i % 3, paint));
    }
  }

  /// Draws in logical pixels on a plane placed by [model], y pointing down.
  void _onPlane(Matrix4 model, VoidCallback draw, {double z = 0}) {
    final m = camera.matrix.multiplied(model)
      ..translateByDouble(0, 0, z, 1)
      ..scaleByDouble(1 / unit, -1 / unit, 1 / unit, 1);
    canvas.save();
    canvas.transform(atCanvasScale(m).storage);
    draw();
    canvas.restore();
  }

  void _giants() {
    // Dimmed once the list is back, so the text stays easy to read.
    final fade = lerp(.3, .8, segment(t, 2.9, 4.2));
    for (var i = giantNames.length - 1; i >= 0; i--) {
      final u = segment(t, 1.1 + i * .09, 2 + i * .09);
      if (u <= 0) continue;
      final angle = i * 2.4, phase = i * 1.7;
      final bob = V3(
        .12 * math.sin(clock * .4 + phase),
        .18 * math.sin(clock * .5 + phase) - 3 * (1 - easeOut(u)),
        0,
      );
      final place = V3(
        math.cos(angle) * (2.1 + .35 * i),
        math.sin(angle) * (2.6 + .4 * i) * size.height / 760,
        -4.2 - i * .45,
      );
      drawGrocery(
        canvas,
        camera,
        pose(
          position: place + bob,
          rx: .3 * math.sin(phase),
          ry: phase + clock * .25 + 3 * (1 - easeOut(u)),
          rz: .4 * math.cos(phase),
          scale: (1.9 + (i % 3) * .5) * math.max(easeOutBack(u), .001),
        ),
        Grocery.forName(giantNames[i]),
        fade: fade,
      );
    }
  }

  // --- The list ---

  V3 _at(Offset p, [double z = 0]) => Camera.rest(size).toWorld(p, z);

  double _delay(int row) {
    final n = state.cards.length;
    return n < 2 ? 0 : (n - 1 - row) * math.min(.07, .35 / (n - 1));
  }

  void _rails() {
    final groups = <(bool, String), Rect>{};
    for (final CardActor(reorder: tile) in state.cards) {
      groups[tile.group] =
          groups[tile.group]?.expandToInclude(tile.card) ?? tile.card;
    }
    final grown = easeOut(segment(t, 2.55, 3.2));
    _onScreenPlane(() {
      for (final card in groups.values) {
        final rect = tileCardInsets.inflateRect(card);
        for (final x in [rect.left + railInset, rect.right - railInset]) {
          paintRail(canvas, x, card.top - 2, card.bottom + 2, grown: grown);
        }
      }
    });
  }

  /// Draws in screen coordinates on the plane of the tilted list.
  void _onScreenPlane(VoidCallback draw) => _onPlane(world, () {
    canvas.translate(-size.width / 2, -size.height / 2);
    draw();
  });

  void _texts() {
    for (final (i, (before, after)) in state.texts.indexed) {
      final lag = .05 * (state.texts.length - 1 - i).clamp(0, 6);
      final k = segment(a, .45 + lag, 1.05 + lag);
      final spin = easeInOut(k);
      final shot = spin < .25 ? before : after;
      final center = _at(
        Offset.lerp(before.rect.center, after.rect.center, spin)!,
        .5 * math.sin(math.pi * k),
      );
      _onPlane(
        world.multiplied(pose(position: center, rx: 2 * math.pi * spin)),
        () {
          canvas.rotate(shot.angle);
          shot.painter.paint(canvas, -shot.rect.size.center(Offset.zero));
        },
      );
    }
  }

  void _cards() {
    final cards = [for (var i = 0; i < state.cards.length; i++) _Card(this, i)]
      ..sort((a, b) => b.depth.compareTo(a.depth));
    for (final card in cards) {
      card.paintSlab();
    }
    for (final card in cards) {
      card.paintGrocery();
    }
  }

  // --- Effects ---

  /// Bits of colour flying out of every crate.
  void _bits() {
    for (final (row, card) in state.cards.indexed) {
      final u = segment(a, 1.05 + _delay(row), 2 + _delay(row));
      if (u <= 0 || u >= 1) continue;
      final crate = card.regular.checkbox?.center ?? card.regular.card.center;
      final origin = _at(crate, .3);
      final out = easeOut(u), grow = math.sin(math.pi * math.pow(u, .6));
      for (var i = 0; i < 40; i++) {
        double roll(int b) => _roll(row * 40 + i, b);
        final flight = V3(
          (roll(1) - .35) * 3.2 * out,
          (roll(2) - .15) * 2.1 * out - 1.5 * u * u,
          (roll(3) * 3.4 + .4) * out,
        );
        final p = transformPoint(world, origin + flight);
        if (camera.depth(p) < 1) continue;
        final r = (.03 + .04 * roll(4)) * grow;
        final spin = roll(5) * 9 + u * 9, flip = roll(6) * 9 + u * 7;
        final sides = i.isOdd ? 4 : 3;
        Offset corner(int c) {
          final angle = c / sides * 2 * math.pi;
          final arm = V3(math.cos(angle), math.sin(angle), 0);
          return camera.project(p + arm.rotateX(flip).rotateZ(spin) * r);
        }

        final color = _rgb(
          mixRgb(
            0x201000,
            card.grocery.burst[i % card.grocery.burst.length],
            .65 + .35 * math.cos(flip).abs(),
          ),
        );
        for (var c = 2; c < sides; c++) {
          _triangles.triangle(corner(0), corner(c - 1), corner(c), color);
        }
      }
    }
    _triangles.draw(canvas);
  }

  void _dockingSparks() {
    for (final (row, card) in state.cards.indexed) {
      final rect = card.reorder.card.inflate(6);
      final start = 3.3 + _dockDelay(row);
      for (var i = 0; i < 20; i++) {
        double roll(int b) => _roll(row * 20 + i, b);
        final u = segment(t, start, start + .3 + .4 * roll(11));
        if (u <= 0 || u >= 1) continue;
        final origin = _at(i.isEven ? rect.centerLeft : rect.centerRight, .2);
        final v = V3(
          (roll(12) - .5) * 1.4,
          roll(13) * 1.9 - .5,
          roll(14) * 1.6,
        );
        Offset at(double u) =>
            camera.project(origin + v * u + V3(0, -1.5 * u * u, 0));
        _glow(at(u), at(math.max(0, u - .08)), 1.7 * (1 - u), _ember, 1 - u);
      }
    }
    _triangles.draw(canvas, _light);
  }

  double _dockDelay(int row) => row * math.min(.07, .42 / state.cards.length);

  void _streaks() {
    // Speed lines rushing past during the crash zoom...
    final rush = bell(t, .08, .6);
    final center = camera.project(button);
    for (var i = 0; i < 36 && rush > .02; i++) {
      final d = Offset.fromDirection(_roll(i, 21) * 2 * math.pi);
      final u = (_roll(i, 22) + t * 2.6) % 1;
      final from = center + d * size.height * (.22 + .6 * u);
      final to = from + d * 60 * rush * (1 + u);
      _glow(from, to, 1.2, const Color(0xffe0a040), rush * .7);
    }
    // ...and embers shooting up from the blast.
    for (var i = 0; i < 46; i++) {
      final lag = _roll(i, 31);
      final u = segment(a, .12 + lag * .6, .7 + lag * .7);
      if (u <= 0 || u >= 1) continue;
      final p = V3(
        (_roll(i, 33) - .5) * 8,
        lerp(-9, 9, u),
        (_roll(i, 34) - .72) * 6,
      );
      final half = V3(
        0,
        (.7 + 1.8 * _roll(i, 32)) * math.sin(math.pi * u) / 2,
        0,
      );
      final nearest = math.min(camera.depth(p + half), camera.depth(p - half));
      if (nearest < 1) continue;
      _glow(
        camera.project(p + half),
        camera.project(p - half),
        .014 * camera.scaleAt(p),
        const Color(0xffffc860),
        .85,
      );
    }
    _triangles.draw(canvas, _light);
  }

  void _flare() {
    final k = bell(t, .38, 1.25);
    if (k <= .01) return;
    final center = camera.project(button), r = 190 * k;
    canvas.drawCircle(
      center,
      r,
      shaded(
        RadialGradient(
          colors: [
            Color.fromRGBO(255, 255, 255, .95 * k),
            Color.fromRGBO(255, 214, 120, .5 * k),
            const Color(0x00ffa028),
          ],
          stops: const [0, .22, 1],
        ),
        Rect.fromCircle(center: center, radius: r),
      )..blendMode = BlendMode.plus,
    );
    const edge = Color(0x00ffbe50);
    final beam = Rect.fromCenter(
      center: center,
      width: size.width * 2.4,
      height: 5 * k,
    );
    final light = [edge, Color.fromRGBO(255, 240, 200, k), edge];
    canvas.drawRect(
      beam,
      shaded(LinearGradient(colors: light), beam)..blendMode = BlendMode.plus,
    );
    final flash = math.pow(bell(t, .48, .86), 2) * .34;
    canvas.drawPaint(_fill(Color.fromRGBO(255, 226, 160, flash)));
  }

  void _vignette(double strength) {
    if (strength <= .01) return;
    canvas.drawPaint(
      shaded(
        RadialGradient(
          radius: 1.15,
          colors: [const Color(0x00000000), Color.fromRGBO(8, 4, 0, strength)],
          stops: const [.55, 1],
        ),
        Offset.zero & size,
      ),
    );
  }
}

/// A point on a card, in 3D space relative to its centre.
V3 _lift(Offset p, double z) => V3(p.dx / unit, -p.dy / unit, z);

/// One row flying through the scene.
class _Card {
  final _Frame frame;
  final int row;

  _Card(this.frame, this.row);

  late final canvas = frame.canvas;
  late final camera = frame.camera;
  late final actor = frame.state.cards[row];
  late final regular = actor.regular, reorder = actor.reorder;

  late final delay = frame._delay(row);
  late final flight = segment(frame.a, .3 + delay, 1.5 + delay);
  late final turn = easeInOut(flight);
  late final arc = math.sin(math.pi * turn);
  late final side = row.isEven ? -1 : 1;

  /// How far the layers of the card have come apart.
  late final apart = bell(frame.a, .45 + delay, 1.4 + delay);

  /// The leap of the grocery out of its crate.
  late final leap = segment(frame.a, 1.08 + delay, 1.78 + delay);

  late final rect = Rect.lerp(regular.card, reorder.card, turn)!;
  late final box = Rect.fromCenter(
    center: Offset.zero,
    width: rect.width,
    height: rect.height,
  );
  late final shape = RRect.fromRectAndRadius(box, const Radius.circular(12));

  late final center =
      frame._at(rect.center, 1.5 * arc) + V3(side * .55 * arc, 0, 0);
  late final position = transformPoint(frame.world, center);
  late final depth = camera.depth(position);
  late final Matrix4 model = frame.world.multiplied(
    pose(
      position: center,
      rx: -2 * math.pi * turn,
      ry: side * .45 * arc,
      rz: side * .22 * math.sin(2 * math.pi * turn),
    ),
  );
  late final facing =
      transformDirection(model, const V3(0, 0, 1)).dot(camera.eye - position) >
      0;

  late final thickness =
      .09 *
      easeInOut(segment(flight, 0, .25)) *
      (1 - easeInOut(segment(frame.t, 3.6, 4.3)));

  /// The card changes colour while its back is turned to the camera.
  late final repainted = turn >= .5;
  late final paper = repainted ? creamCard : regular.cardColor;

  // The checkbox turns into a crate, with its tick as the lid.
  late final Offset? crate = regular.checkbox
      ?.shift(-regular.card.center)
      .center;
  late final lid = segment(frame.a, 1 + delay, 1.4 + delay);
  late final crateScale =
      (1 + .5 * math.sin(math.pi * lid)) *
      (1 - easeInOut(segment(frame.a, 1.5 + delay, 1.8 + delay)));
  late final ink = !repainted
      ? regular.boxColor
      : regular.item.selected
      ? const Color(0xff7a5900)
      : const Color(0xff4f4539);

  /// Where the grocery ends up.
  late final Offset landing =
      (reorder.grocery ?? reorder.card.centerLeft + const Offset(34, 0)) -
      reorder.card.center;

  void paintSlab() {
    // Skip what cannot be on screen, however it is turned.
    final reach = rect.longestSide / 2 / unit + 1;
    if (depth < 1.2 || !camera.sees(position, reach)) return;
    _paintShadow();
    final layers = [_paintBack, if (apart > .01) _paintPlate, _paintFront];
    for (final layer in facing ? layers : layers.reversed) {
      layer();
    }
  }

  void _paintShadow() => frame._onScreenPlane(() {
    for (final (grow, alpha) in const [(0.0, .1), (3.0, .05)]) {
      final spread = grow + 10 * arc;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.shift(Offset(14 * arc, 1.5 + 26 * arc)).inflate(spread),
          Radius.circular(12 + spread),
        ),
        _fill(Color.fromRGBO(30, 14, 0, alpha * (1 - .4 * arc))),
      );
    }
  });

  /// Draws a solid sheet: its rim, and then the side that faces the camera.
  void _slab(double z, double thickness, Color edge, Paint face) {
    if (thickness > .001) {
      Offset at(Offset p, double z) => camera.project(
        transformPoint(model, V3(p.dx / unit, p.dy / unit, z)),
      );
      const steps = 6;
      final inner = box.deflate(12);
      final corners = [
        inner.bottomRight,
        inner.bottomLeft,
        inner.topLeft,
        inner.topRight,
      ];
      final outline = [
        for (final (i, corner) in corners.indexed)
          for (var j = 0; j <= steps; j++)
            corner + Offset.fromDirection((i + j / steps) * math.pi / 2, 12),
      ];
      var last = outline.last;
      for (final p in outline) {
        _triangles.quad(
          at(last, z),
          at(last, z - thickness),
          at(p, z),
          at(p, z - thickness),
          edge,
        );
        last = p;
      }
      _triangles.draw(canvas);
    }
    frame._onPlane(
      model,
      z: facing ? z : z - thickness,
      () => canvas.drawRRect(shape, face),
    );
  }

  void _paintBack() {
    if (thickness <= .001) return;
    const amber = Color(0xffe89a10);
    final shine = Color.lerp(amber, const Color(0xffffe9a8), arc * .6)!;
    _slab(
      -thickness - .75 * apart,
      .03,
      const Color(0xffb87a10),
      shaded(
        LinearGradient(colors: [const Color(0xffffc53a), shine, amber]),
        box,
      ),
    );
  }

  /// A steel plate with a row of holes, between the front and the back.
  void _paintPlate() {
    final plate = Rect.fromCenter(
      center: Offset.zero,
      width: box.width - 10,
      height: box.height - 6,
    );
    final holes = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(RRect.fromRectAndRadius(plate, const Radius.circular(9)));
    final count = plate.width ~/ 36;
    for (var i = 0; i < count; i++) {
      final x = (i - (count - 1) / 2) * plate.width / count;
      holes.addOval(Rect.fromCircle(center: Offset(x, 0), radius: 12));
    }
    final z = -thickness - .33 * apart;
    void sheet(double z, Paint paint) =>
        frame._onPlane(model, z: z, () => canvas.drawPath(holes, paint));
    sheet(z + (facing ? -.03 : .03), _fill(const Color(0xff4a443c)));
    const steel = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xffd0c9bc), Color(0xff7d7568), Color(0xffb8b0a2)],
    );
    sheet(z, shaded(steel, plate));
  }

  void _paintFront() {
    final edge = Color.lerp(paper, const Color(0xff8a6a3c), .35)!;
    _slab(0, math.max(thickness - .02, 0), edge, _fill(paper));
    if (!facing) return;
    frame._onPlane(model, _paintFace);
    if (crate case final crate? when crateScale > .01) _paintLid(crate);
    _paintFlipper();
    _paintClamps();
  }

  void _paintFace() {
    // Light sweeping over the finished list.
    final sweep = segment(frame.t, 3.45, 4.35);
    if (sweep > 0 && sweep < 1) {
      final x = lerp(-1.6, 1.6, sweep) - row * .06;
      const edge = Color(0x00ffd070);
      canvas.drawRRect(
        shape,
        shaded(
          LinearGradient(
            begin: Alignment(x - .35, -1),
            end: Alignment(x + .35, 1),
            colors: const [edge, Color(0xccfffbe8), edge],
          ),
          box,
        ),
      );
    }

    if ((regular.name, reorder.name) case (final before?, final after?)) {
      final name = repainted ? after : before;
      final at = Offset.lerp(
        before.rect.centerLeft - regular.card.center,
        after.rect.centerLeft - reorder.card.center,
        easeInOut(leap),
      )!;
      name.painter.paint(canvas, at - Offset(0, name.rect.height / 2));
    }

    if (crate case final crate? when crateScale > .01) {
      canvas.save();
      canvas.translate(crate.dx, crate.dy);
      canvas.scale(crateScale);
      const box = Rect.fromLTWH(-9, -9, 18, 18);
      final shape = RRect.fromRectAndRadius(box, const Radius.circular(2));
      if (lid > 0) {
        canvas.drawRRect(
          shape,
          shaded(
            const RadialGradient(
              colors: [Color(0xff6a420e), Color(0xff221202)],
            ),
            box,
          ),
        );
      }
      canvas.drawRRect(
        shape.deflate(1),
        _fill(ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.restore();
    }
    if (leap > .5) paintGroceryShadow(canvas, landing, segment(leap, .5, 1));
  }

  /// The lid of the crate is hinged on its left edge.
  void _paintLid(Offset crate) {
    if (lid <= 0 && !regular.item.selected) return;
    final hinge = pose(
      position: _lift(crate - Offset(9 * crateScale, 0), .01),
      ry: lid > 0 ? -2.3 * easeOutBack(lid) : 0,
      scale: crateScale,
    );
    frame._onPlane(model.multiplied(hinge), () {
      canvas.drawRRect(
        RRect.fromLTRBR(0, -9, 18, 9, const Radius.circular(2)),
        _fill(
          regular.item.selected
              ? ink
              : Color.lerp(paper, const Color(0xffd8c4a0), lid)!,
        ),
      );
      if (!regular.item.selected) return;
      canvas.drawPath(
        Path()
          ..moveTo(4.5, 0)
          ..lineTo(7.8, 3.4)
          ..lineTo(13.5, -3.6),
        _fill(repainted ? const Color(0xffffffff) : regular.tickColor)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    });
  }

  /// The quantity turns over and becomes the drag handle.
  void _paintFlipper() {
    final quantity = regular.quantity;
    final k = segment(frame.a, 1.25 + delay, 1.75 + delay);
    final angle = k > 0 ? math.pi * easeOutBack(k) : 0.0;
    final handle =
        (reorder.handle ?? reorder.card.centerRight) - reorder.card.center;
    final from = quantity == null
        ? handle
        : quantity.rect.center - regular.card.center;
    final at = Offset.lerp(from, handle, easeInOut(k))!;
    final flipper = pose(
      position: _lift(at, .01 + .3 * math.sin(math.pi * k)),
      rx: angle,
    );
    frame._onPlane(model.multiplied(flipper), () {
      if (math.cos(angle) <= 0) {
        canvas.scale(1, -1);
        paintHandle(canvas, Offset.zero);
      } else if (quantity != null) {
        (repainted ? quantity.inInk : quantity.painter).paint(
          canvas,
          -quantity.rect.size.center(Offset.zero),
        );
      }
    });
  }

  void _paintClamps() {
    final start = 3.05 + frame._dockDelay(row);
    final k = easeOut(segment(frame.t, start, start + .3));
    if (k <= 0) return;
    final x = box.right + tileCardInsets.left - railInset - 1 + 130 * (1 - k);
    frame._onPlane(model, z: .04 * (1 - k), () {
      paintClamp(canvas, Offset(-x, 0));
      paintClamp(canvas, Offset(x, 0));
    });
  }

  /// Where the grocery is on its way from the crate to the card.
  V3 _flightPath(double u) {
    final hop = math.sin(math.pi * u);
    return transformPoint(
      model,
      _lift(Offset.lerp(crate ?? landing, landing, u)!, 0) +
          V3(.25, .62, 1.6) * hop,
    );
  }

  void paintGrocery() {
    if (leap <= 0) return;
    if (leap < 1) _paintTrail();
    final position = _flightPath(leap);
    if (camera.depth(position) < 1.5) return;
    final hop = math.sin(math.pi * leap);
    drawGrocery(
      canvas,
      camera,
      pose(position: position)
        ..multiply(frame.world.clone()..setTranslationRaw(0, 0, 0))
        ..multiply(pose(ry: 4 * math.pi * (1 - easeOut(leap)), rz: .5 * hop))
        ..multiply(
          restingPose(
            regular.item.id,
            frame.clock,
            actor.grocery.scale *
                math.max(easeOutBack(leap), .001) *
                (1 + .85 * hop),
          ),
        ),
      actor.grocery,
    );
  }

  void _paintTrail() {
    const steps = 18;
    final color = _rgb(actor.grocery.trail);
    final fade = .8 * (1 - segment(leap, .7, 1));
    var last = _flightPath(math.max(0, leap - .5));
    for (var i = 1; i <= steps; i++) {
      final k = i / steps;
      final p = _flightPath(lerp(math.max(0, leap - .5), leap, k));
      if (camera.depth(p) >= 1 && camera.depth(last) >= 1) {
        _glow(
          camera.project(last),
          camera.project(p),
          6 * k * camera.scaleAt(p) / unit,
          color,
          k * k * fade,
        );
      }
      last = p;
    }
    _triangles.draw(canvas, _light);
  }
}
