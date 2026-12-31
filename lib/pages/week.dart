import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_plan.dart';
import '../partials/common.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';
import '../providers/providers.dart';
import 'dialogs/recipe_picker_dialog.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _formatDate(DateTime date) =>
    '${_days[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

class WeekPage extends ConsumerWidget {
  const WeekPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(selectedWeekProvider);

    Widget changeWeek(IconData icon, int days) => IconButton(
      icon: Icon(icon),
      onPressed: () => ref.read(selectedWeekProvider.notifier).state = week.add(
        Duration(days: days),
      ),
    );

    return Scaffold(
      appBar: TopBarPartial(
        title: 'Week of ${_formatDate(week)}',
        actions: [
          changeWeek(Icons.chevron_left, -7),
          changeWeek(Icons.chevron_right, 7),
        ],
      ),
      drawer: const DrawerPartial(currentPage: 'meal_plan_page'),
      body: ref
          .watch(mealPlanProvider)
          .view(
            (entries) => ListView.builder(
              itemCount: 7,
              itemBuilder: (context, index) =>
                  _DayCard(week.add(Duration(days: index)), entries),
            ),
          ),
    );
  }
}

class _DayCard extends StatelessWidget {
  final DateTime date;
  final List<MealPlanEntryModel> entries;

  const _DayCard(this.date, this.entries);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final isToday = DateUtils.isSameDay(date, DateTime.now());

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: isToday ? colors.primaryContainer : null,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: isToday,
        title: Text(
          _formatDate(date),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: isToday ? FontWeight.bold : null,
            color: isToday ? colors.onPrimaryContainer : null,
          ),
        ),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        children: [
          for (final type in const ['Breakfast', 'Lunch', 'Dinner', 'Snack'])
            _Meal(date, type, isToday, [
              for (final entry in entries)
                if (DateUtils.isSameDay(entry.date, date) &&
                    entry.mealType == type)
                  ...entry.recipes,
            ]),
        ],
      ),
    );
  }
}

class _Meal extends ConsumerWidget {
  final DateTime date;
  final String type;
  final bool isToday;
  final List<MealPlanEntryRecipeModel> mains;

  const _Meal(this.date, this.type, this.isToday, this.mains);

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final picked = await showDialog<RecipePickerResult>(
      context: context,
      builder: (context) => const RecipePickerDialog(),
    );
    if (picked == null) return;
    await ref
        .read(mealPlanProvider.notifier)
        .addMealWithSides(
          date: date,
          mealType: type,
          mainRecipeId: picked.main.id,
          mainServings: 1,
          sides: [
            for (final side in picked.sides) (recipeId: side.id, servings: 1),
          ],
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final texts = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4.0),
      elevation: 0,
      color: isToday
          ? colors.surfaceContainerHighest.withAlpha(100)
          : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant.withAlpha(50)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  type.toUpperCase(),
                  style: texts.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  onPressed: () => _add(context, ref),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Add Meal',
                  color: colors.primary,
                ),
              ],
            ),
            if (mains.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  'No meals planned',
                  style: texts.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            else
              const Divider(height: 24),
            for (final main in mains) ...[
              _Dish(main, isMain: true),
              if (main.sides.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 0, 8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.subdirectory_arrow_right,
                            size: 12,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'SIDES',
                            style: texts.labelSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      for (final side in main.sides) _Dish(side),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dish extends ConsumerWidget {
  final MealPlanEntryRecipeModel dish;
  final bool isMain;

  const _Dish(this.dish, {this.isMain = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servings = dish.servings;
    final notifier = ref.read(mealPlanProvider.notifier);

    Widget button(IconData icon, VoidCallback onPressed, [Color? color]) =>
        IconButton(
          icon: Icon(icon, size: 18, color: color),
          onPressed: onPressed,
        );

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: !isMain,
      title: Text(
        dish.recipe.name,
        style: TextStyle(
          fontWeight: isMain ? FontWeight.w500 : FontWeight.normal,
        ),
      ),
      subtitle: Text('$servings serving${servings == 1 ? '' : 's'}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.remove_circle_outline, () {
            if (servings > 1) notifier.updateServings(dish.id, servings - 1);
          }),
          button(
            Icons.add_circle_outline,
            () => notifier.updateServings(dish.id, servings + 1),
          ),
          button(
            Icons.delete_outline,
            () => notifier.removeRecipeFromMeal(dish.id),
            Colors.red,
          ),
        ],
      ),
    );
  }
}
