import '../domain/local_track.dart';

abstract interface class LibraryRepository {
  Future<List<LocalTrack>> tracks({String query = ''});
  Future<List<LocalTrack>> tracksByIds(List<String> ids);
  Future<List<LocalTrack>> importFiles();
  Future<List<LocalTrack>> importFolder();
  Future<void> toggleFavorite(LocalTrack track);
  Future<bool> isFavorite(String id);
  Future<void> createPlaylist(String name, List<LocalTrack> tracks);
  Future<List<String>> playlistNames();
  Future<void> recordPlay(LocalTrack track);
  Future<int> countPlays();
  Future<List<Map<String, Object?>>> listeningEvents({int? since});
  Future<void> updateLatestPlayDuration(String trackId, int seconds);
  Future<List<LocalTrack>> favorites();
  Future<List<LocalTrack>> recentTracks();
  Future<List<LocalTrack>> playlistTracks(String name);
  Future<void> deleteTrack(String id);
  Future<void> clearLibrary();
  Future<void> renamePlaylist(String oldName, String newName);
  Future<void> deletePlaylist(String name);
  Future<void> removeTrackFromPlaylist(String name, String trackId);
  Future<void> addTracksToPlaylist(String name, List<LocalTrack> tracks);
  Future<void> rescanSavedFolder();
}
