import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'funky_parts.dart';
import 'funky_scope.dart';
import 'scene3d.dart';
import 'groceries.dart';
import 'scene_painter.dart';
import 'snapshot.dart';
import 'timeline.dart';

/// Runs the 3D transition whenever [reorderMode] changes.
///
/// The app bar and toolbar in [child] stay real widgets that move along with
/// the camera. The list is hidden while a 3D copy of it takes its place, and
/// is shown again as soon as the copy has come to rest on top of it.
class FunkyStage extends StatefulWidget {
  final bool reorderMode;
  final Widget child;

  const FunkyStage({super.key, required this.reorderMode, required this.child});

  @override
  State<FunkyStage> createState() => FunkyStageState();
}

class FunkyStageState extends State<FunkyStage> with TickerProviderStateMixin {
  final listKey = GlobalKey();
  final buttonKey = GlobalKey();
  final _stageKey = GlobalKey();
  final _scene = SceneState();
  final clock = ValueNotifier(0.0);
  final _sceneClock = ValueNotifier(0.0);
  final _random = math.Random();

  late final AnimationController time =
      AnimationController(
        vsync: this,
        upperBound: sequenceLength,
        value: _end,
        duration: const Duration(seconds: 1) * sequenceLength,
        reverseDuration: const Duration(seconds: 1) * (sequenceLength / 1.6),
      )..addStatusListener((status) {
        if (!status.isAnimating && _to != null) _finish();
      });
  late final _ticker = createTicker(_onTick);

  Size? _screen;
  Duration? _lastTick;
  bool _turn = false;
  bool _dragging = false;
  final inFlight = ValueNotifier(false);

  /// The list before and after the change that is being animated.
  ListSnapshot? _from;
  ListSnapshot? _to;

  bool get _flying => inFlight.value;
  double get _end => widget.reorderMode ? sequenceLength : 0;

  @override
  void initState() {
    super.initState();
    _scene.time = time.value;
    // These take a moment, so they should not wait for the animation.
    for (final prepare in [
      for (final name in giantNames) () => Grocery.forName(name),
      for (var i = 0; i < 3; i++) () => _scene.lettering.prepare(i),
    ]) {
      SchedulerBinding.instance.scheduleTask(() {
        if (mounted) prepare();
      }, Priority.idle);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery.accessibleNavigation is no reason to hold back: Android also
    // reports it for app blockers and anything else that reads the screen.
    _scene.animate = !MediaQuery.disableAnimationsOf(context);
    _scene.page = Theme.of(context).scaffoldBackgroundColor;
    final screen = MediaQuery.sizeOf(context);
    if (_screen != null && _screen != screen) {
      // The screen was rotated or resized: measure everything afresh.
      if (_flying) {
        WidgetsBinding.instance.addPostFrameCallback((_) => skip());
      }
      _scene.path = null;
    }
    _screen = screen;
    _updateTicker();
  }

  @override
  void didUpdateWidget(FunkyStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reorderMode == widget.reorderMode) return;
    if (_flying) {
      // Turned around halfway. If the list has not been measured yet, the
      // callback below picks the right direction by itself.
      if (_to != null) _run();
      return;
    }

    final from = _from;
    if (from == null) {
      _scene.time = time.value = _end;
      _updateTicker();
      return;
    }
    inFlight.value = _scene.transitioning = true;
    _updateTicker();

    final towardsReorder = widget.reorderMode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_flying) return;
      final to = _to = _capture();
      if (to == null) return skip();
      towardsReorder ? _pair(from, to) : _pair(to, from);
      _run();
    });
  }

  void prepare() {
    if (_flying || !_scene.animate) return;
    _from?.dispose();
    final from = _from = _capture();
    if (from == null) return;
    _pair(from, from);
    _measureButton();
  }

  RenderBox? get _stage =>
      _stageKey.currentContext?.findRenderObject() as RenderBox?;

  ListSnapshot? _capture() {
    final list = listKey.currentContext, stage = _stage;
    return list == null || stage == null ? null : ListSnapshot(list, stage);
  }

  void _measureButton() {
    final stage = _stage!;
    final size = stage.size;
    final box = buttonKey.currentContext?.findRenderObject() as RenderBox?;
    _scene.size = size;
    _scene.button = box == null
        ? size.bottomCenter(const Offset(0, -52))
        : box.localToGlobal(box.size.center(Offset.zero), ancestor: stage);
    _scene.path = CameraPath(size, Camera.rest(size).toWorld(_scene.button));
  }

  void _pair(ListSnapshot regular, ListSnapshot reorder) {
    final size = _stage!.size;
    final after = {for (final tile in reorder.tiles) tile.item.id: tile};
    final visible = {
      for (final list in [regular, reorder])
        for (final tile in list.visibleIn(size)) tile.item.id,
    };
    _scene.cards = [
      for (final tile in regular.tiles)
        if (visible.contains(tile.item.id))
          if (after[tile.item.id] case final after?) CardActor(tile, after),
    ];
    final paired = regular.texts.length == reorder.texts.length;
    _scene.texts = [
      for (final (i, text) in regular.texts.indexed)
        if (text.rect.overlaps(Offset.zero & size))
          (text, paired ? reorder.texts[i] : text),
    ];
  }

  void _run() => widget.reorderMode ? time.forward() : time.reverse();

  void skip() {
    if (!_flying) return;
    time.value = _end;
    _finish();
  }

  void _finish() {
    if (!mounted || !_flying) return;
    _scene
      ..time = time.value
      ..cards = const []
      ..texts = const [];
    if (!widget.reorderMode) {
      _scene.landedAt = _scene.clock;
      HapticFeedback.mediumImpact();
    }
    _from?.dispose();
    _to?.dispose();
    _from = _to = null;
    inFlight.value = _scene.transitioning = false;
    _updateTicker();
  }

  bool get _needsTicker =>
      _flying ||
      _scene.animate &&
          (widget.reorderMode || _scene.clock - _scene.landedAt < landingShake);

  void _updateTicker() {
    // The scene needs its measurements even without a transition, for example
    // when the page opens in reorder mode.
    if (_scene.path == null && widget.reorderMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _measureButton();
        _sceneClock.value += .001;
      });
    }
    if (_needsTicker && !_ticker.isActive) {
      _ticker.start();
    } else if (!_needsTicker && _ticker.isActive) {
      _ticker.stop();
    }
  }

  /// Whether nothing but the slow drift of reorder mode is moving.
  bool get _isIdle {
    final ripple = _scene.ripple;
    return !_flying &&
        !_dragging &&
        _scene.sparks.isEmpty &&
        (ripple == null || _scene.clock - ripple.$2 > 1) &&
        _scene.clock - _scene.landedAt > landingShake;
  }

  void _onTick(Duration elapsed) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final since = now - (_lastTick ?? now);
    final dt = math.min(since.inMicroseconds / 1e6, .05);
    _lastTick = now;

    final before = _scene.time;
    _scene
      ..time = time.value
      ..clock = _scene.clock + dt;
    for (final beat in const [.5, 3.35]) {
      if (before < beat && _scene.time >= beat) HapticFeedback.heavyImpact();
    }

    for (final spark in _scene.sparks) {
      spark
        ..life -= dt * 2.4
        ..velocity += Offset(0, 900 * dt)
        ..position += spark.velocity * dt;
    }
    _scene.sparks.removeWhere((spark) => spark.life <= 0);

    // While only drifting, the scene and the groceries in the list take turns,
    // which halves the work of every frame.
    _turn = !_turn;
    if (_turn || !_isIdle) _sceneClock.value = _scene.clock;
    if (!_turn || !_isIdle) clock.value = _scene.clock;
    if (!_needsTicker) _ticker.stop();
  }

  void onDragging(bool dragging) {
    _dragging = dragging;
    HapticFeedback.selectionClick();
  }

  void _onPointerMove(PointerMoveEvent event) {
    final dy = event.delta.dy, sparks = _scene.sparks;
    if (!_dragging || !_scene.animate || dy.abs() < 1) return;
    // The rails run along both edges of the category cards.
    final right = _scene.size.width - 16 - railInset;
    for (var i = 0; i < 6 && sparks.length < 90; i++) {
      final speed = 40 + _random.nextDouble() * 260;
      sparks.add(
        Spark(
          Offset(i.isEven ? 16 + railInset : right, event.localPosition.dy),
          Offset((_random.nextDouble() - .5) * 320, -dy.sign * speed),
        ),
      );
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (!_dragging) return;
    _scene.ripple = (event.localPosition, _scene.clock);
  }

  @override
  void dispose() {
    _ticker.dispose();
    time.dispose();
    clock.dispose();
    _sceneClock.dispose();
    inFlight.dispose();
    _scene.lettering.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FunkyScope(
      stage: this,
      reorderMode: widget.reorderMode,
      child: Listener(
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        child: ClipRect(
          child: CustomPaint(
            key: _stageKey,
            painter: ScenePainter(_scene, _sceneClock),
            foregroundPainter: PartPainter(
              (canvas, _) => paintSparks(canvas, _scene),
              _sceneClock,
            ),
            child: _CameraView(
              _scene,
              _sceneClock,
              child: RepaintBoundary(
                child: Theme(
                  data: theme.copyWith(
                    scaffoldBackgroundColor: Colors.transparent,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the app bar and toolbar as seen by the camera. Only the picture
/// moves, so the mode button can be pressed again at any time.
class _CameraView extends SingleChildRenderObjectWidget {
  final SceneState scene;
  final Listenable repaint;

  const _CameraView(this.scene, this.repaint, {required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCameraView(scene, repaint);
}

class _RenderCameraView extends RenderProxyBox {
  final SceneState scene;
  final Listenable repaint;
  final _tilted = LayerHandle<TransformLayer>();
  Matrix4? _painted;

  _RenderCameraView(this.scene, this.repaint);

  /// The scene behind this changes in every frame, but this seldom does.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    repaint.addListener(_update);
  }

  @override
  void detach() {
    repaint.removeListener(_update);
    super.detach();
  }

  void _update() {
    if (_painted != null || scene.chromeTransform != null) markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = _painted = scene.chromeTransform;
    if (transform == null) {
      _tilted.layer = null;
      super.paint(context, offset);
    } else {
      _tilted.layer = context.pushTransform(
        needsCompositing,
        offset,
        transform,
        super.paint,
        oldLayer: _tilted.layer,
      );
    }
  }

  @override
  void dispose() {
    _tilted.layer = null;
    super.dispose();
  }
}

/// Wraps the shopping list so that the stage can measure, hide and restyle it.
/// Without a stage around it, it does nothing.
class FunkyList extends StatelessWidget {
  final Widget child;

  const FunkyList({super.key, required this.child});

  static ThemeData _night(ThemeData base) => base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      surface: Colors.transparent,
      primary: const Color(0xffffc107),
      onSurface: creamText,
      onSurfaceVariant: creamText,
      outlineVariant: const Color(0x44ffe9bf),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: creamText,
      displayColor: creamText,
    ),
  );

  static double _opacity(FunkyScope scope) {
    if (!scope.transitioning) return 1;
    final time = scope.stage.time.value;
    final begun = scope.reorderMode ? time : sequenceLength - time;
    // Too faint to see, but it makes Flutter paint all rows now, while there
    // is time, and keep them for later.
    if (begun > 0 && begun < .05) return .004;
    return scope.reorderMode
        ? segment(time, listFadeIn, sequenceLength)
        : 1 - segment(time, 0, .12);
  }

  @override
  Widget build(BuildContext context) {
    final scope = FunkyScope.maybeOf(context);
    if (scope == null) return child;

    // The widgets here stay the same in both modes, because changing them
    // would lose the scroll position and the collapsed categories.
    final theme = Theme.of(context), stage = scope.stage;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: stage.skip,
      child: _TapShield(
        stage.inFlight,
        child: AnimatedBuilder(
          animation: Listenable.merge([stage.time, stage.inFlight]),
          builder: (context, child) => Opacity(
            opacity: _opacity(scope),
            // Leaving them out and putting them back takes several frames.
            alwaysIncludeSemantics: true,
            child: child,
          ),
          child: RepaintBoundary(
            key: stage.listKey,
            child: Theme(
              data: scope.reorderMode ? _night(theme) : theme,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: scope.reorderMode ? creamText : null),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps touches away from its child while [active]. [IgnorePointer] would also
/// update the semantics of the whole list, which takes longer than a frame.
class _TapShield extends SingleChildRenderObjectWidget {
  final ValueNotifier<bool> active;

  const _TapShield(this.active, {required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTapShield(active);
}

class _RenderTapShield extends RenderProxyBox {
  final ValueNotifier<bool> active;

  _RenderTapShield(this.active);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !active.value && super.hitTestChildren(result, position: position);
}

/// Lifts and tilts a row while it is being dragged.
Widget funkyDragDecorator(Widget child, int index, Animation<double> lift) =>
    AnimatedBuilder(
      animation: lift,
      builder: (context, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .0012)
          ..rotateX(.16 * lift.value)
          ..scaleByDouble(1 + .05 * lift.value, 1 + .05 * lift.value, 1, 1),
        child: child,
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );

/// The mode button, whose arrows twist into a tick.
class FunkyModeButton extends StatelessWidget {
  final bool reorderMode;
  final VoidCallback onPressed;

  const FunkyModeButton({
    super.key,
    required this.reorderMode,
    required this.onPressed,
  });

  static const _upArrow = [8.0, 14.0, 8.0, 4.0, 4.6, 7.4, 11.4, 7.4];
  static const _downArrow = [16.0, 10.0, 16.0, 20.0, 12.6, 16.6, 19.4, 16.6];
  static const _longStroke = [9.5, 17.0, 19.5, 7.0, 19.5, 7.0, 19.5, 7.0];
  static const _shortStroke = [9.5, 17.0, 4.5, 12.0, 4.5, 12.0, 4.5, 12.0];

  static void _paintIcon(Canvas canvas, Size size, double t, Color color) {
    final k = easeInOut(segment(t, .12, .72));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(color, const Color(0xff251a00), k)!;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(
      Offset.zero,
      20,
      Paint()..color = const Color(0xffffc107).withValues(alpha: k),
    );
    canvas.rotate(k * 2 * math.pi);
    canvas.scale(1 + .35 * math.sin(math.pi * k));
    canvas.translate(-12, -12);
    for (final (from, to) in const [
      (_upArrow, _longStroke),
      (_downArrow, _shortStroke),
    ]) {
      final p = [for (var i = 0; i < 8; i++) lerp(from[i], to[i], k)];
      canvas.drawPath(
        Path()
          ..moveTo(p[0], p[1])
          ..lineTo(p[2], p[3])
          ..moveTo(p[4], p[5])
          ..lineTo(p[2], p[3])
          ..lineTo(p[6], p[7]),
        paint,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = FunkyScope.maybeOf(context)!.stage, time = stage.time;
    final color = IconTheme.of(context).color ?? const Color(0xff251a00);
    return IconButton(
      key: stage.buttonKey,
      onPressed: () {
        stage.prepare();
        onPressed();
      },
      tooltip: reorderMode ? 'Done Reordering' : 'Reorder Items',
      icon: RepaintBoundary(
        child: CustomPaint(
          size: const Size.square(24),
          painter: PartPainter(
            (canvas, size) => _paintIcon(canvas, size, time.value, color),
            time,
          ),
        ),
      ),
    );
  }
}

/// The page title, which flips over letter by letter.
class FunkyTitle extends StatelessWidget {
  final String regular;
  final String reorder;

  const FunkyTitle({super.key, required this.regular, required this.reorder});

  @override
  Widget build(BuildContext context) {
    final scope = FunkyScope.maybeOf(context)!;
    return Semantics(
      label: scope.reorderMode ? reorder : regular,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: scope.stage.time,
        builder: (context, _) {
          // Not before the app bar is back in place: tilting letters that also
          // move with the camera would be drawn anew in every frame.
          final t = scope.stage.time.value - chromeSettled;
          double leaving(int i) => segment(t, i * .025, .2 + i * .025);
          double coming(int i) => segment(t, .15 + i * .025, .45 + i * .025);
          // Shrinks instead of overflowing with large fonts on small screens.
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Stack(
              children: [
                _letters(regular, (i) => -easeInOut(leaving(i))),
                _letters(reorder, (i) => 1 - easeOutBack(coming(i))),
              ],
            ),
          );
        },
      ),
    );
  }

  /// [turn] is 0 for a letter that faces the reader, and 1 or -1 for one that
  /// is tipped over and out of sight.
  Widget _letters(String text, double Function(int i) turn) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < text.length; i++)
        Opacity(
          opacity: turn(i).abs() == 1 ? 0 : 1,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .003)
              ..rotateX(math.pi / 2 * turn(i))
              ..translateByDouble(0, 14 * turn(i), 0, 1),
            child: Text(text[i]),
          ),
        ),
    ],
  );
}
