import '../data/database.dart' as db;
import '../models/item.dart';

extension ItemRow on db.Item {
  Item toModel() =>
      Item(id: id, name: name, defaultUnits: defaultUnits, category: category);
}
