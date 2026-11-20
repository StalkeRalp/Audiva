import 'package:flutter/foundation.dart';
import '../domain/local_track.dart';
import '../domain/library_repository.dart';

class LibraryController extends ChangeNotifier {
  LibraryController(this.repository) {
    refresh();
  }
  final LibraryRepository repository;
  List<LocalTrack> tracks = [];
  List<String> playlists = [];
  int plays = 0;
  bool loading = false;
  String error = '';
  Future<void> refresh({String query = ''}) async {
    loading = true;
    notifyListeners();
    try {
      tracks = await repository.tracks(query: query);
      playlists = await repository.playlistNames();
      plays = await repository.countPlays();
      error = '';
    } catch (e) {
      error = 'La bibliothèque locale n’a pas pu être chargée : $e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> importFiles() async {
    String? failure;
    try {
      await repository.importFiles();
    } catch (e) {
      failure = 'Import impossible : $e';
    }
    await refresh();
    if (failure != null) {
      error = failure;
      notifyListeners();
    }
  }

  Future<void> importFolder() async {
    String? failure;
    try {
      await repository.importFolder();
    } catch (e) {
      failure = 'Accès au dossier impossible : $e';
    }
    await refresh();
    if (failure != null) {
      error = failure;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(LocalTrack track) async {
    await repository.toggleFavorite(track);
    notifyListeners();
  }

  Future<bool> isFavorite(String id) => repository.isFavorite(id);

  Future<void> deleteTrack(String id) async {
    try {
      await repository.deleteTrack(id);
    } catch (e) {
      error = 'Suppression impossible : $e';
    }
    await refresh();
  }

  Future<void> clearLibrary() async {
    try {
      await repository.clearLibrary();
    } catch (e) {
      error = 'Vidage impossible : $e';
    }
    await refresh();
  }

  Future<void> rescanFolder() async {
    String? failure;
    try {
      await repository.rescanSavedFolder();
    } catch (e) {
      failure = 'Réanalyse impossible : $e';
    }
    await refresh();
    if (failure != null) {
      error = failure;
      notifyListeners();
    }
  }
}
