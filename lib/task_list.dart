import 'package:flutter/foundation.dart';

import 'data/due.dart';
import 'data/models.dart';
import 'data/todo_repository.dart';

/// The to-dos, shared by the screens. Every change is saved and read back.
class TaskList extends ChangeNotifier {
  TaskList(this._repo);

  final TodoRepository _repo;
  List<Todo>? _todos;

  /// Open tasks first. Null until loaded.
  List<Todo>? get todos => _todos;

  Future<void> load() async {
    _todos = await _repo.all();
    notifyListeners();
  }

  Future<void> add(String title, {Due? due, String? note}) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repo.add(trimmed, due: due, note: _clean(note));
    await load();
  }

  Future<void> setNote(int id, String? note) async {
    await _repo.setNote(id, _clean(note));
    await load();
  }

  /// A blank description is no description.
  String? _clean(String? note) {
    final trimmed = note?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> rename(int id, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    await _repo.rename(id, trimmed);
    await load();
  }

  /// Plans the task again, or removes its date.
  Future<void> setDue(int id, Due? due) async {
    await _repo.setDue(id, due);
    await load();
  }

  Future<void> setCompleted(int id, bool completed) async {
    await _repo.setCompleted(id, completed);
    await load();
  }

  Future<void> delete(int id) async {
    await _repo.delete(id);
    await load();
  }
}
