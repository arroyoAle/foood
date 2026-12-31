import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models/list_item.dart';
import 'funky_scope.dart';
import 'groceries.dart';
import 'scene3d.dart';
import 'timeline.dart';

const creamCard = Color(0xfffff6e6);
const creamText = Color(0xffffe9bf);
const inkText = Color(0xff1f1b13);
const nightFloor = Color(0xff1a110a);

const _brass = [Color(0xffffe3a0), Color(0xffe0a03a), Color(0xff8a5514)];
const _steel = [Color(0xffd8d2c6), Color(0xff9a9184), Color(0xff5c554b)];

/// How the grocery of item [id] sits in its row once it has landed.
Matrix4 restingPose(String id, double clock, double scale) => pose(
  rx: .18,
  ry: -.35 + .5 * math.sin(clock * .8 + (id.hashCode & 0xff) / 40),
  scale: scale,
);

/// The slowly turning 3D model shown in a row in reorder mode.
class GroceryView extends StatefulWidget {
  final String id;
  final String name;

  const GroceryView({super.key, required this.id, required this.name});

  @override
  State<GroceryView> createState() => _GroceryViewState();
}

class _GroceryViewState extends State<GroceryView> {
  final _clock = ValueNotifier(0.0);
  FunkyScope? _scope;
  double _screenHeight = 0;

  /// Starts differently in every row, so that they take turns.
  late int _ticks = widget.id.hashCode & 0xff;
  bool _wasOnScreen = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screenHeight = MediaQuery.sizeOf(context).height;
    _scope?.stage.clock.removeListener(_tick);
    _scope = FunkyScope.maybeOf(context)?..stage.clock.addListener(_tick);
    _clock.value = _scope?.stage.clock.value ?? 0;
  }

  /// Long lists keep every row alive, so only those on screen are drawn, or
  /// close to it, since [_tick] may notice a little late that they moved.
  bool _isOnScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return false;
    final y = box.localToGlobal(Offset.zero).dy;
    return y > -160 && y < _screenHeight + 160;
  }

  void _tick() {
    final scope = _scope!;
    // The 3D scene stands in for the list until just before the end.
    final flying = scope.transitioning;
    if (flying && scope.stage.time.value < listFadeIn - .08) return;
    _ticks++;
    if (_ticks % 8 == 0) _wasOnScreen = _isOnScreen();
    // There is little time to spare while the list and its double both show.
    if (flying && _ticks % 4 != 0) return;
    if (_wasOnScreen) _clock.value = scope.stage.clock.value;
  }

  @override
  void dispose() {
    _scope?.stage.clock.removeListener(_tick);
    _clock.dispose();
    super.dispose();
  }

  void _paint(Canvas canvas, Size size) {
    if (!_isOnScreen()) return;
    final grocery = Grocery.forName(widget.name);
    final center = size.center(Offset.zero);
    paintGroceryShadow(canvas, center, 1);
    // The same lens as the full-screen scene, so the hand-over is seamless.
    const stage = Size(400, 800);
    canvas.translate(center.dx - 200, center.dy - 400);
    drawGrocery(
      canvas,
      Camera.rest(stage),
      restingPose(widget.id, _clock.value, grocery.scale),
      grocery,
    );
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(48),
      painter: PartPainter(_paint, _clock),
    ),
  );
}

void paintGroceryShadow(Canvas canvas, Offset center, double strength) {
  for (final (grow, alpha) in const [(4.0, .05), (0.0, .08), (-4.0, .1)]) {
    canvas.drawOval(
      Rect.fromCenter(
        center: center + const Offset(7, 11),
        width: 40 + grow * 2,
        height: 24 + grow * 2,
      ),
      Paint()..color = Color.fromRGBO(60, 34, 6, alpha * strength),
    );
  }
}

/// Two brass bars that replace the plain drag handle.
class BrassHandle extends StatelessWidget {
  const BrassHandle({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24),
    painter: PartPainter(
      (canvas, size) => paintHandle(canvas, size.center(Offset.zero)),
    ),
  );
}

void _stamp(Canvas canvas, ui.Picture part, Offset center) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.drawPicture(part);
  canvas.restore();
}

void paintHandle(Canvas canvas, Offset center) =>
    _stamp(canvas, _handle, center);

final _handle = record((canvas) {
  for (final y in const [-5.0, 5.0]) {
    _bar(canvas, Rect.fromLTRB(-12, y - 2.2, 12, y + 2.2), Axis.horizontal);
  }
});

void _bar(Canvas canvas, Rect rect, Axis axis) {
  final shape = RRect.fromRectAndRadius(
    rect,
    Radius.circular(rect.shortestSide / 2),
  );
  final upright = axis == Axis.vertical;
  canvas.drawRRect(
    shape.shift(const Offset(1, 1.6)),
    Paint()..color = const Color(0x40301800),
  );
  canvas.drawRRect(
    shape,
    shaded(
      LinearGradient(
        begin: upright ? Alignment.centerLeft : Alignment.topCenter,
        end: upright ? Alignment.centerRight : Alignment.bottomCenter,
        colors: _brass,
      ),
      rect,
    ),
  );
}

void _knob(Canvas canvas, Offset center, double radius) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  canvas.drawOval(
    rect,
    shaded(
      const RadialGradient(center: Alignment(-.4, -.5), colors: _brass),
      rect,
    ),
  );
}

/// Horizontal position of the rails, measured from the edge of a category.
const double railInset = 5;

/// A brass rail from [top] to [bottom], [grown] by a fraction of its length.
void paintRail(
  Canvas canvas,
  double x,
  double top,
  double bottom, {
  double grown = 1,
}) {
  if (grown <= 0) return;
  final start = lerp(bottom, top, grown);
  _bar(canvas, Rect.fromLTRB(x - 2.4, start, x + 2.4, bottom), Axis.vertical);
  _knob(canvas, Offset(x, start), 4.6);
  _knob(canvas, Offset(x, bottom), 4.6);
}

Paint shaded(Gradient gradient, Rect rect) =>
    Paint()..shader = gradient.createShader(rect);

/// The steel clamp that holds a card on its rail.
void paintClamp(Canvas canvas, Offset center) => _stamp(canvas, _clamp, center);

final _clamp = record((canvas) {
  const rect = Rect.fromLTRB(-6.5, -15, 6.5, 15);
  final shape = RRect.fromRectAndRadius(rect, const Radius.circular(3));
  canvas.drawRRect(
    shape.shift(const Offset(1.2, 2)),
    Paint()..color = const Color(0x55150a00),
  );
  canvas.drawRRect(
    shape,
    shaded(
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _steel,
      ),
      rect,
    ),
  );
  _knob(canvas, const Offset(0, -9), 2.3);
  _knob(canvas, const Offset(0, 9), 2.3);
});

/// Draws the rails behind the rows of one category.
class FunkyRails extends StatelessWidget {
  final bool visible;
  final Widget child;

  const FunkyRails({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: !visible
        ? null
        : PartPainter((canvas, size) {
            for (final x in [railInset, size.width - railInset]) {
              paintRail(canvas, x, 2, size.height - 10);
            }
          }),
    child: child,
  );
}

/// The reorder-mode version of a row. It takes up the same space as the
/// regular one, so the list does not jump when the mode changes.
class FunkyReorderRow extends StatelessWidget {
  final ListItem listItem;
  final int index;

  const FunkyReorderRow({
    super.key,
    required this.listItem,
    required this.index,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: PartPainter((canvas, size) {
      final y = (size.height - 8) / 2;
      paintClamp(canvas, Offset(railInset + 1, y));
      paintClamp(canvas, Offset(size.width - railInset - 1, y));
    }),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Card(
        color: creamCard,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              const SizedBox(width: 6),
              GroceryView(id: listItem.id, name: listItem.item.name),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  listItem.item.name,
                  style: TextStyle(
                    fontSize: 16,
                    color: listItem.selected
                        ? const Color(0xff8f8778)
                        : inkText,
                    decoration: listItem.selected
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: const Color(0xff8f8778),
                  ),
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: BrassHandle(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Paints whatever [draw] draws, and again whenever [repaint] says so.
class PartPainter extends CustomPainter {
  final void Function(Canvas canvas, Size size) draw;

  PartPainter(this.draw, [Listenable? repaint]) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(PartPainter old) => true;
}
