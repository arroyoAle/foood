import 'dart:math' as math;
import 'dart:ui';

import 'mesh.dart';
import 'scene3d.dart';

/// Length of the full transition, in seconds.
const double sequenceLength = 4.4;

/// When the app bar and toolbar stop following the camera.
const double chromeSettled = 1.15;

/// When the real list starts to replace its 3D double.
const double listFadeIn = sequenceLength - .15;

double lerp(double a, double b, double k) => a + (b - a) * k;

/// How far [t] is between [from] and [to], clamped to 0..1.
double segment(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// Rises from 0 to 1 and falls back between [from] and [to].
double bell(double t, double from, double to) =>
    math.sin(math.pi * segment(t, from, to));

double easeInOut(double x) =>
    x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;

double easeOut(double x) => 1 - math.pow(1 - x, 3).toDouble();

/// Overshoots a little before settling.
double easeOutBack(double x) =>
    1 + 2.4 * math.pow(x - 1, 3) + 1.4 * math.pow(x - 1, 2);

/// Slows down from 1.45 to 2.9 seconds, while the groceries leap out.
double _rampAt(double t) => switch (t) {
  <= .5 => lerp(0, .1, segment(t, 0, .5)),
  <= 1.45 => lerp(.1, 1.12, segment(t, .5, 1.45)),
  <= 2.9 => lerp(1.12, 1.66, segment(t, 1.45, 2.9)),
  _ => lerp(1.66, 2.35, segment(t, 2.9, 3.7)),
};

/// Converts sequence time to action time, which speeds up and slows down.
double actionTime(double t) {
  final window = [.16, t, sequenceLength - t].reduce(math.min);
  var sum = 0.0;
  for (var i = -4; i <= 4; i++) {
    sum += _rampAt(t + window * i / 4);
  }
  return sum / 9;
}

/// The camera move: a crash zoom into the button, a low fly-by, a slow orbit
/// and a glide back to where Flutter's own layout takes over.
class CameraPath {
  final Size size;

  /// The camera at some moments: eye, target, roll and field of view.
  final _shots = <(double time, List<double> values)>[];
  final _tangents = <List<double>>[];

  CameraPath(this.size, V3 button) {
    void shot(double t, V3 eye, V3 target, double roll, double fov) =>
        _shots.add((
          t,
          [eye.x, eye.y, eye.z, target.x, target.y, target.z, roll, fov],
        ));
    final far = V3(0, 0, restDistance(size));
    // The shots were composed for a 380 x 760 screen.
    V3 at(double x, double y, double z) => V3(x, y, z) * (size.height / 760);
    shot(0, far, V3.zero, 0, restFov);
    shot(.46, button + const V3(.13, -.49, 3.3), button, -.3, restFov);
    shot(.56, button + const V3(.13, -.46, 3.5), button, -.24, 31);
    shot(1.3, at(-4.6, -5.6, 8.2), at(0, -.3, .5), .5, 46);
    shot(2.05, at(-2.6, -1.4, 9.8), at(-.25, .1, .7), .16, 41);
    shot(2.85, at(4.4, 1.7, 9.2), at(-.15, .1, .6), -.2, 42);
    shot(3.45, at(1.6, 1.6, 11), at(0, .05, .2), -.06, 36);
    shot(sequenceLength, far, V3.zero, 0, restFov);
    for (var i = 0; i < _shots.length; i++) {
      // The camera halts here, and glides through the other shots.
      final halt = i < 2 || i == _shots.length - 1;
      final (from, before) = _shots[halt ? i : i - 1];
      final (to, after) = _shots[halt ? i : i + 1];
      _tangents.add([
        for (var j = 0; j < 8; j++)
          halt ? 0 : (after[j] - before[j]) / (to - from),
      ]);
    }
  }

  /// The camera at [t]. A [weight] below 1 pulls it towards the resting
  /// camera, and [shake] moves it sideways.
  Camera at(double t, {double weight = 1, Offset shake = Offset.zero}) {
    var i = 0;
    while (i < _shots.length - 2 && t > _shots[i + 1].$1) {
      i++;
    }
    final (from, before) = _shots[i];
    final (to, after) = _shots[i + 1];
    final h = to - from, u = segment(t, from, to);
    final u2 = u * u, u3 = u2 * u;
    double value(int j, [double rest = 0]) => lerp(
      rest,
      (2 * u3 - 3 * u2 + 1) * before[j] +
          (u3 - 2 * u2 + u) * h * _tangents[i][j] +
          (3 * u2 - 2 * u3) * after[j] +
          (u3 - u2) * h * _tangents[i + 1][j],
      weight,
    );
    final sway = V3(shake.dx, shake.dy, 0);
    return Camera(
      size: size,
      eye: V3(value(0), value(1), value(2, restDistance(size))) + sway,
      target: V3(value(3), value(4), value(5)) + sway,
      roll: value(6),
      fov: value(7, restFov),
    );
  }
}
