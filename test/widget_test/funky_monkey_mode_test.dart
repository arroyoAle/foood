import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foood/data/database.dart' as db;
import 'package:foood/funky/funky_parts.dart';
import 'package:foood/funky/funky_scope.dart';
import 'package:foood/funky/funky_stage.dart';
import 'package:foood/funky/scene_painter.dart';
import 'package:foood/notifiers/settings_notifier.dart';
import 'package:foood/pages/shopping_lists/shopping_list_screen.dart';
import 'package:foood/pages/shopping_lists/shopping_list_tile.dart';
import 'package:foood/providers/providers.dart';
import 'package:foood/repositories/shopping_list_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late db.AppDatabase database;
  late ShoppingRepository repository;
  late String listId;

  setUp(() async {
    database = db.AppDatabase(NativeDatabase.memory());
    repository = ShoppingRepository(database);
    listId = (await database.shoppingDao.createList('Test List')).id;
  });

  tearDown(() => database.close());

  Future<void> addItems(Map<String, List<String>> itemsByCategory) async {
    for (final MapEntry(key: category, value: names)
        in itemsByCategory.entries) {
      for (final name in names) {
        await repository.addManualItem(
          shoppingListId: listId,
          name: name,
          quantity: 1,
          units: 'kg',
          category: category,
        );
      }
    }
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    bool funky = true,
    bool disableAnimations = false,
    Brightness brightness = Brightness.light,
    Size size = const Size(390, 844),
  }) async {
    SharedPreferences.setMockInitialValues({
      FunkyMonkeyModeNotifier.storageKey: funky,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          activeShoppingListIdProvider.overrideWith((ref) => listId),
        ],
        child: MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: disableAnimations
              ? Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(disableAnimations: true),
                    child: const ShoppingListScreen(),
                  ),
                )
              : const ShoppingListScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FunkyScope scope(WidgetTester tester) =>
      tester.widget(find.byType(FunkyScope));

  Future<void> pressModeButton(WidgetTester tester) async {
    await tester.tap(find.byType(FunkyModeButton));
    await tester.pump();
    await tester.pump();
  }

  /// Reorder mode never stops moving, so pumpAndSettle cannot be used in it.
  Future<void> play(WidgetTester tester, Duration duration) async {
    const frame = Duration(milliseconds: 40);
    for (var t = Duration.zero; t < duration; t += frame) {
      await tester.pump(frame);
    }
  }

  const wholeSequence = Duration(milliseconds: 4700);

  testWidgets('nothing changes while the setting is off', (tester) async {
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester, funky: false);
    expect(find.byType(FunkyStage), findsNothing);

    await tester.tap(find.byIcon(Icons.swap_vert));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsOneWidget);
    expect(find.byType(GroceryView), findsNothing);
  });

  testWidgets('plays to the end and all the way back', (tester) async {
    await addItems({
      'Produce': ['Apples', 'Bananas'],
      'Household': ['Batteries'],
    });
    await pumpScreen(tester);
    final before = tester.getRect(find.text('Batteries'));

    await pressModeButton(tester);
    expect(scope(tester).transitioning, isTrue);
    await play(tester, wholeSequence);
    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(GroceryView), findsNWidgets(3));
    expect(find.byType(Checkbox), findsNothing);

    await pressModeButton(tester);
    await play(tester, wholeSequence);
    await tester.pumpAndSettle();
    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(Checkbox), findsNWidgets(3));
    expect(tester.getRect(find.text('Batteries')), before);
  });

  testWidgets('rows keep their height, so the list does not jump', (
    tester,
  ) async {
    await addItems({
      'Produce': ['Apples', 'Bananas'],
    });
    await pumpScreen(tester);
    List<Rect> rows() => [
      for (final e in find.byType(ShoppingListTile).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ];
    final before = rows();
    await pressModeButton(tester);
    await play(tester, wholeSequence);
    expect(rows(), before);
  });

  testWidgets('can turn around halfway', (tester) async {
    await addItems({
      'Produce': ['Apples', 'Milk'],
    });
    await pumpScreen(tester);
    await pressModeButton(tester);
    await play(tester, const Duration(milliseconds: 1500));
    await pressModeButton(tester);
    await play(tester, const Duration(milliseconds: 200));
    expect(scope(tester).transitioning, isTrue);
    await play(tester, wholeSequence);
    await tester.pumpAndSettle();

    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(Checkbox), findsNWidgets(2));
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect((await repository.getList(listId)).any((i) => i.selected), isTrue);
  });

  testWidgets('survives impatient tapping', (tester) async {
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester);
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.byType(FunkyModeButton));
      if (i.isEven) await tester.pump(Duration(milliseconds: 5 * i));
    }
    await play(tester, wholeSequence);
    expect(scope(tester).transitioning, isFalse);
    final reorder = scope(tester).reorderMode;
    expect(find.byType(GroceryView), findsNWidgets(reorder ? 1 : 0));
    expect(find.byType(Checkbox), findsNWidgets(reorder ? 0 : 1));
  });

  testWidgets('tapping the list skips the animation', (tester) async {
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester);
    await pressModeButton(tester);
    await play(tester, const Duration(milliseconds: 600));
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(GroceryView), findsOneWidget);
  });

  testWidgets('switches at once when animations are disabled', (tester) async {
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester, disableAnimations: true);
    await tester.tap(find.byType(FunkyModeButton));
    // Would time out if anything were still moving.
    await tester.pumpAndSettle();
    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(GroceryView), findsOneWidget);
  });

  testWidgets('plays when another app is reading the screen', (tester) async {
    // Android reports this for any accessibility service that looks at the
    // screen, such as an app blocker, and not only for screen readers.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await addItems({
      'Dairy': ['Milk', 'Eggs'],
    });
    await pumpScreen(tester);

    await pressModeButton(tester);
    await play(tester, const Duration(seconds: 2));
    expect(scope(tester).transitioning, isTrue);

    await play(tester, const Duration(seconds: 3));
    expect(scope(tester).transitioning, isFalse);
    expect(find.byType(FunkyReorderRow), findsNWidgets(2));
  });

  testWidgets('asks for letters in a few fitting sizes', (tester) async {
    await addItems({
      'Dairy': ['Milk', 'Eggs', 'Cheese'],
      'Bakery': ['Bread'],
    });
    await pumpScreen(tester);
    await pressModeButton(tester);

    var texts = 0;
    final sizes = <int>{};
    for (var frame = 0; frame < 110; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
      final canvas = _TextScaleCanvas();
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      )) {
        if (paint.painter case final ScenePainter scene) {
          scene.paint(canvas, const Size(390, 844));
        }
      }
      for (final (asked, shown) in canvas.scales) {
        texts++;
        // Impeller tells sizes apart in steps of a few thousandths.
        sizes.add((asked * 400).round());
        expect(asked, lessThan(2 * shown + .5), reason: 'frame $frame');
      }
    }
    expect(texts, greaterThan(500));
    // Every new size means drawing all letters again.
    expect(sizes.length, lessThan(6));
  });

  testWidgets('rows can still be reordered', (tester) async {
    await addItems({
      'Produce': ['Apples', 'Bananas', 'Carrots'],
    });
    await pumpScreen(tester);
    await pressModeButton(tester);
    await play(tester, wholeSequence);

    await tester.timedDrag(
      find.byType(BrassHandle).first,
      const Offset(0, 80),
      const Duration(milliseconds: 500),
    );
    await play(tester, const Duration(seconds: 1));
    expect((await repository.getList(listId)).map((i) => i.item.name), [
      'Bananas',
      'Apples',
      'Carrots',
    ]);
    expect(find.byType(GroceryView), findsNWidgets(3));
  });

  testWidgets('keeps the scroll position and collapsed categories', (
    tester,
  ) async {
    await addItems({
      'A': ['Milk'],
      'B': [for (var i = 0; i < 80; i++) 'Thing $i'],
    });
    await pumpScreen(tester);
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('B'), const Offset(0, -700));
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    final offset = scroll.pixels;
    expect(offset, greaterThan(300));

    await pressModeButton(tester);
    await play(tester, wholeSequence);
    expect(scroll.pixels, offset);
    expect(find.text('A (1)', skipOffstage: false), findsOneWidget);
  });

  testWidgets('works on any screen, in the dark, and while rotating', (
    tester,
  ) async {
    await addItems({
      'Produce': ['Apples', 'An item with a name so long that it has to wrap'],
      'Dairy': ['Cheese', 'Eggs'],
    });
    await pumpScreen(
      tester,
      brightness: Brightness.dark,
      size: const Size(320, 480),
    );
    await pressModeButton(tester);
    await play(tester, wholeSequence);
    await pressModeButton(tester);
    await play(tester, const Duration(milliseconds: 900));
    tester.view.physicalSize = const Size(1200, 800);
    await play(tester, const Duration(milliseconds: 400));
    expect(scope(tester).transitioning, isFalse);
    await pressModeButton(tester);
    await play(tester, wholeSequence);
    expect(find.byType(GroceryView), findsNWidgets(4));
  });

  testWidgets('large text fits on a small screen', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester, size: const Size(320, 640));
    await pressModeButton(tester);
    await play(tester, wholeSequence);
    expect(find.byType(GroceryView), findsOneWidget);
  });

  testWidgets('an empty list can switch modes too', (tester) async {
    await pumpScreen(tester);
    await pressModeButton(tester);
    await play(tester, wholeSequence);
    expect(scope(tester).transitioning, isFalse);
    expect(find.text('No items yet'), findsOneWidget);
  });

  testWidgets('leaving the page mid-flight is safe', (tester) async {
    await addItems({
      'Produce': ['Apples'],
    });
    await pumpScreen(tester);
    await pressModeButton(tester);
    await play(tester, const Duration(milliseconds: 800));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Notes how large text is according to the matrix alone, which is what the
/// renderer goes by, and how large it ends up on the canvas.
class _TextScaleCanvas extends TestRecordingCanvas {
  final scales = <(double, double)>[];
  final _stack = <Matrix4>[];
  Matrix4 _matrix = Matrix4.identity();

  @override
  void save() => _stack.add(_matrix.clone());

  @override
  void saveLayer(Rect? bounds, Paint paint) => save();

  @override
  void restore() => _matrix = _stack.removeLast();

  @override
  void translate(double dx, double dy) =>
      _matrix.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) =>
      _matrix.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void rotate(double radians) => _matrix.rotateZ(radians);

  @override
  void transform(Float64List matrix4) =>
      _matrix.multiply(Matrix4.fromFloat64List(matrix4));

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    final m = _matrix.storage;
    final center =
        offset + Offset(paragraph.longestLine / 2, paragraph.height / 2);
    final w = m[3] * center.dx + m[7] * center.dy + m[15];
    // Nothing is shown this close to the camera, or behind it.
    if (w <= .1) return;
    final asked = math.max(
      Offset(m[0], m[1]).distance,
      Offset(m[4], m[5]).distance,
    );
    scales.add((asked, asked / w));
  }
}
