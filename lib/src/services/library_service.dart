import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/library_game.dart';
import 'local_game_launcher.dart';
import 'desktop_store.dart';
import 'mobile_game_launcher.dart';
import 'preferences_store.dart';

class LibraryService extends ChangeNotifier {
  static final instance = LibraryService();
  static const storageKey = 'library.v1';
  SharedPreferencesAsync? _storage;
  List<LibraryGame> _items = const [];
  String? _lastWritten;
  Future<void> _queue = Future.value();
  List<LibraryGame> get items => _items;

  Future<void> load({SharedPreferencesAsync? storage}) async {
    await _queue;
    _storage = storage ?? await PreferencesStore.open();
    final loaded = <LibraryGame>[];
    final raw = await _storage!.getString(storageKey);
    if (raw != null) {
      final List entries;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! List) return;
        entries = decoded;
      } on FormatException {
        // A damaged snapshot must not prevent the app from starting.
        return;
      }
      for (final entry in entries) {
        try {
          loaded.add(
            LibraryGame.fromJson(Map<String, dynamic>.from(entry as Map)),
          );
        } on Object {
          /* Preserve other valid entries. */
        }
      }
    }
    _items = List.unmodifiable(loaded..sort(_compare));
    _lastWritten = raw;
    notifyListeners();
  }

  Future<void> _mutate(List<LibraryGame> Function() update) {
    final operation = _queue.then((_) async {
      final next = update()..sort(_compare);
      final encoded = jsonEncode(next.map((g) => g.toJson()).toList());
      if (encoded == _lastWritten) return;
      final storage = _storage ??= await PreferencesStore.open();
      await PreferencesStore.write(
        () => storage.setString(storageKey, encoded),
      );
      _lastWritten = encoded;
      _items = List.unmodifiable(next);
      notifyListeners();
    });
    _queue = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return _queue.then((_) => operation);
  }

  static int _compare(LibraryGame a, LibraryGame b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());

  Future<void> save(LibraryGame game, {bool preserveActivity = false}) =>
      _mutate(() {
        var updated = game;
        if (preserveActivity) {
          final existing = _items.where((item) => item.id == game.id).firstOrNull;
          if (existing != null) {
            updated = game.withLauncherActivity(
              favorite: existing.favorite,
              lastLaunchedAt: existing.lastLaunchedAt,
              playtimeMinutes: existing.playtimeMinutes,
              backlogStatus: existing.backlogStatus,
              launchArguments: existing.launchArguments,
            );
          }
        }
        return [..._items.where((g) => g.id != game.id), updated];
      });

  Future<void> remove(String id) =>
      _mutate(() => _items.where((g) => g.id != id).toList());

  Future<void> setFavorite(String id, bool favorite) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id)
          game.withLauncherActivity(favorite: favorite)
        else
          game,
    ],
  );

  Future<void> setPlaytime(String id, int minutes) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id)
          game.copyWith(playtimeMinutes: minutes.clamp(0, 999999))
        else
          game,
    ],
  );

  Future<void> addPlaytime(String id, int minutes) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id)
          game.copyWith(
            playtimeMinutes: (game.playtimeMinutes + minutes).clamp(0, 999999),
          )
        else
          game,
    ],
  );

  Future<void> setBacklogStatus(String id, String? status) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id)
          game.copyWith(
            backlogStatus: status,
            clearBacklogStatus: status == null || status.isEmpty,
          )
        else
          game,
    ],
  );

  Future<void> setLaunchArguments(String id, String? arguments) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id)
          game.copyWith(
            launchArguments: arguments,
            clearLaunchArguments: arguments == null || arguments.isEmpty,
          )
        else
          game,
    ],
  );

  String? _activeSessionGameId;
  DateTime? _activeSessionStart;
  String? get activeSessionGameId => _activeSessionGameId;
  DateTime? get activeSessionStart => _activeSessionStart;

  int get activeSessionMinutes {
    if (_activeSessionStart == null) return 0;
    return DateTime.now().difference(_activeSessionStart!).inMinutes;
  }

  Future<void> endActiveSession() async {
    final gameId = _activeSessionGameId;
    final start = _activeSessionStart;
    if (gameId != null && start != null) {
      final elapsed = DateTime.now().difference(start);
      // Give credit for at least 1 minute if played for 30+ seconds
      final mins = elapsed.inMinutes > 0
          ? elapsed.inMinutes
          : (elapsed.inSeconds >= 30 ? 1 : 0);
      _activeSessionGameId = null;
      _activeSessionStart = null;
      if (mins > 0) {
        await addPlaytime(gameId, mins);
      } else {
        notifyListeners();
      }
    } else {
      _activeSessionGameId = null;
      _activeSessionStart = null;
      notifyListeners();
    }
  }

  Future<void> setCover(String id, String? coverUrl) => _mutate(
    () => [
      for (final game in _items)
        if (game.id == id) game.withCover(coverUrl) else game,
    ],
  );

  Future<void> importGames(Iterable<LibraryGame> games) {
    final incoming = games.toList();
    return _mutate(() {
      final next = [..._items];
      final ids = {for (final g in next) g.id};
      final targets = {for (final g in next) g.target};
      for (final game in incoming) {
        if (!ids.contains(game.id) && !targets.contains(game.target)) {
          next.add(game);
          ids.add(game.id);
          targets.add(game.target);
        }
      }
      return next;
    });
  }

  Future<bool> launch(LibraryGame game) async {
    if (LibraryGame.validateTarget(game.target, local: game.local) != null) {
      throw const FormatException('Destino inválido.');
    }
    final storeTarget = LibraryGame.storeTarget(game.target);
    if (storeTarget != null) {
      final store = StoreProvider.values.firstWhere(
        (provider) => provider.key == storeTarget.store,
      );
      await store.open(await LauncherSettings.load()).launch(storeTarget.id);
    } else if (LibraryGame.androidPackage(game.target) != null) {
      await MobileGameLauncher.launch(game.target);
    } else if (game.local) {
      final handled =
          supportsCompatibility &&
          game.target.toLowerCase().endsWith('.exe') &&
          await (await LauncherSettings.load()).launchWindowsExecutable(
            game.target,
          );
      if (!handled) {
        await launchLocalGame(game.target, arguments: game.launchArguments);
      }
    } else if (LibraryGame.isWindowsAppTarget(game.target)) {
      await launchWindowsApp(game.target);
    } else if (!await launchUrl(
      Uri.parse(game.target),
      mode: LaunchMode.externalApplication,
    )) {
      throw StateError('Launcher indisponível.');
    }
    await endActiveSession();
    _activeSessionGameId = game.id;
    _activeSessionStart = DateTime.now();
    final launchedAt = DateTime.now();
    try {
      await _mutate(
        () => [
          for (final item in _items)
            if (item.id == game.id)
              item.withLauncherActivity(lastLaunchedAt: launchedAt)
            else
              item,
        ],
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
