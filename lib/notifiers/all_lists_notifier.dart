import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/database.dart';
import '../providers/providers.dart';

class AllListsNotifier extends AsyncNotifier<List<ShoppingList>> {
  @override
  Future<List<ShoppingList>> build() =>
      ref.read(databaseProvider).shoppingDao.getAllLists();

  Future<void> createList(String name) async {
    if ((state.value ?? []).any((list) => list.name == name)) {
      throw Exception('A list with this name already exists.');
    }
    final dao = ref.read(databaseProvider).shoppingDao;
    await dao.createList(name);
    state = AsyncData(await dao.getAllLists());
  }
}
