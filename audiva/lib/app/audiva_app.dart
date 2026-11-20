import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:audio_service/audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/audiva_theme.dart';
import '../core/widgets/audiva_icon.dart';
import '../features/discover/presentation/discover_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/library/application/library_controller.dart';
import '../features/library/data/library_database.dart';
import '../features/library/data/local_library_repository.dart';
import '../features/library/domain/local_track.dart';
import '../features/library/presentation/library_screen.dart';
import '../features/more/presentation/more_screen.dart';
import '../features/player/application/local_player.dart';
import '../features/player/application/local_audio_handler.dart';
import '../features/player/data/lyrics_repository.dart';
import '../features/player/presentation/mini_player.dart';
import '../features/search/presentation/search_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/shazam/presentation/shazam_screen.dart';
import '../features/statistics/presentation/statistics_screen.dart';
import '../features/artist/presentation/artist_screen.dart';
import '../features/social/presentation/friends_screen.dart';
import '../features/social/presentation/chats_screen.dart';
import '../features/social/presentation/notifications_screen.dart';

class AudivaMobileApp extends StatefulWidget {
  const AudivaMobileApp({super.key});
  @override
  State<AudivaMobileApp> createState() => _AudivaMobileAppState();
}

class _AudivaMobileAppState extends State<AudivaMobileApp> {
  bool _apple = false;
  bool _ready = false;
  String? _startupError;
  late final LocalLibraryRepository _repository;
  late final LibraryController _library;
  late final LocalPlayer _player;
  LocalAudioHandler? _audioHandler;
  late final LyricsRepository _lyrics;

  @override
  void initState() {
    super.initState();
    _repository = LocalLibraryRepository(LibraryDatabase.instance);
    _library = LibraryController(_repository);
    _player = LocalPlayer(_repository);
    _lyrics = LyricsRepository(LibraryDatabase.instance);
    _restorePrefs();
  }

  Future<void> _restorePrefs() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      try {
        _audioHandler = await AudioService.init(
          builder: () => LocalAudioHandler(_player),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.audiva.mobile.audio',
            androidNotificationChannelName: 'Lecture Audiva',
            androidNotificationOngoing: false,
            androidStopForegroundOnPause: false,
          ),
        );
      } catch (error) {
        _startupError = 'Le service audio système est indisponible : $error';
      }
      try {
        await _player.restoreSettings();
      } catch (error) {
        _startupError = 'La session audio n’a pas pu être restaurée : $error';
      }
      if (prefs.containsKey('audiva_music_folder_token')) {
        unawaited(_library.rescanFolder());
      }
    } catch (error) {
      _startupError = 'Le démarrage a rencontré une erreur : $error';
    } finally {
      if (mounted) {
        setState(() {
          _apple = prefs?.getBool('audiva_apple_theme') ?? false;
          _ready = true;
        });
      }
    }
  }

  Future<void> _toggleTheme() async {
    setState(() => _apple = !_apple);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('audiva_apple_theme', _apple);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AudivaPalette(apple: _apple);
    return MaterialApp(
      title: 'Audiva',
      debugShowCheckedModeBanner: false,
      theme: palette.toTheme(),
      home: _ready
          ? AudivaShell(
              palette: palette,
              apple: _apple,
              onTheme: _toggleTheme,
              library: _library,
              player: _player,
              repository: _repository,
              lyrics: _lyrics,
              startupWarning: _startupError,
            )
          : Scaffold(
              backgroundColor: palette.background,
              body: Center(
                child: Image.asset(
                  'assets/images/logoAudiva3.png',
                  width: 88,
                  height: 88,
                  errorBuilder: (context, error, stack) => AudivaIcon(
                    AudivaGlyph.music,
                    size: 48,
                    color: palette.accent,
                  ),
                ),
              ),
            ),
    );
  }

  @override
  void dispose() {
    _audioHandler?.dispose();
    _player.dispose();
    _library.dispose();
    _lyrics.dispose();
    super.dispose();
  }
}

class AudivaShell extends StatefulWidget {
  const AudivaShell({
    super.key,
    required this.palette,
    required this.apple,
    required this.onTheme,
    required this.library,
    required this.player,
    required this.repository,
    required this.lyrics,
    this.startupWarning,
  });
  final AudivaPalette palette;
  final bool apple;
  final VoidCallback onTheme;
  final LibraryController library;
  final LocalPlayer player;
  final LocalLibraryRepository repository;
  final LyricsRepository lyrics;
  final String? startupWarning;
  @override
  State<AudivaShell> createState() => _AudivaShellState();
}

class _AudivaShellState extends State<AudivaShell> {
  int _index = 0;
  bool _warningDismissed = false;
  void _openSearch([String query = '']) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SearchScreen(
        palette: widget.palette,
        library: widget.library,
        player: widget.player,
        initialQuery: query,
      ),
    ),
  );

  void _openFriends() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FriendsScreen(
        palette: widget.palette,
        onOpenChats: _openChats,
        onOpenNotifications: _openNotifications,
      ),
    ),
  );

  void _openChats() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChatsScreen(
        palette: widget.palette,
        onOpenFriends: _openFriends,
        onOpenNotifications: _openNotifications,
        player: widget.player,
        repository: widget.repository,
      ),
    ),
  );

  void _openNotifications() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NotificationsScreen(
        palette: widget.palette,
        onOpenSettings: _openSettings,
        onOpenFriends: _openFriends,
        onOpenChats: _openChats,
      ),
    ),
  );

  void _openSettings() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: widget.palette.background,
        appBar: AppBar(title: const Text('Réglages')),
        body: SettingsScreen(
          palette: widget.palette,
          appleTheme: widget.apple,
          onToggleTheme: widget.onTheme,
          onOpenFriends: _openFriends,
          onOpenChats: _openChats,
          onOpenNotifications: _openNotifications,
        ),
      ),
    ),
  );

  void _openArtist(String name, List<LocalTrack> tracks) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistScreen(
          name: name,
          tracks: tracks,
          palette: widget.palette,
          player: widget.player,
        ),
      ),
    );
  }

  void _openExtra(String id) {
    if (id == 'search') {
      _openSearch();
      return;
    }
    if (id == 'friends') {
      _openFriends();
      return;
    }
    if (id == 'messages') {
      _openChats();
      return;
    }
    if (id == 'notifications') {
      _openNotifications();
      return;
    }
    if (id == 'settings') {
      _openSettings();
      return;
    }
    late final Widget page;
    switch (id) {
      case 'settings':
        page = const SizedBox.shrink();
      case 'favorites':
        page = FavoritesScreen(
          palette: widget.palette,
          player: widget.player,
          repository: widget.repository,
        );
      case 'history':
        page = HistoryScreen(
          palette: widget.palette,
          player: widget.player,
          repository: widget.repository,
        );
      default:
        page = StatisticsScreen(
          palette: widget.palette,
          repository: widget.repository,
          player: widget.player,
        );
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final pages = <Widget>[
      HomeScreen(
        palette: p,
        library: widget.library,
        player: widget.player,
        onArtist: _openArtist,
        onSearch: _openSearch,
        onLibrary: () => setState(() => _index = 3),
        active: _index == 0,
      ),
      DiscoverScreen(
        palette: p,
        library: widget.library,
        player: widget.player,
        onArtist: _openArtist,
        onGenre: _openSearch,
        onLibrary: () => setState(() => _index = 3),
        active: _index == 1,
      ),
      ShazamScreen(palette: p),
      LibraryScreen(palette: p, library: widget.library, player: widget.player),
      MoreScreen(palette: p, onOpen: _openExtra),
    ];
    final nav = <(String, AudivaGlyph)>[
      ('Accueil', AudivaGlyph.home),
      ('Découvrir', AudivaGlyph.discover),
      ('Shazam', AudivaGlyph.music),
      ('Bibliothèque', AudivaGlyph.album),
      ('Plus', AudivaGlyph.add),
    ];
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (widget.startupWarning != null && !_warningDismissed)
              MaterialBanner(
                content: Text(widget.startupWarning!),
                actions: [
                  TextButton(
                    onPressed: () => setState(() => _warningDismissed = true),
                    child: const Text('OK'),
                  ),
                ],
              ),
            SizedBox(
              height: 58,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Row(
                  children: [
                    Image.asset(
                      widget.apple
                          ? 'assets/images/audiva_apple2.png'
                          : 'assets/images/logoAudiva3.png',
                      width: 33,
                      height: 33,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          AudivaIcon(AudivaGlyph.music, color: p.accent),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      'Audiva',
                      style: TextStyle(
                        color: p.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _openSearch,
                      icon: AudivaIcon(AudivaGlyph.search, color: p.text),
                    ),
                    IconButton(
                      tooltip: 'Messages',
                      onPressed: _openChats,
                      icon: Icon(
                        CupertinoIcons.chat_bubble_2,
                        color: p.text,
                        size: 21,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: _openNotifications,
                      icon: Icon(CupertinoIcons.bell, color: p.text, size: 21),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _index = 4),
                      icon: AudivaIcon(AudivaGlyph.profile, color: p.accent),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(index: _index, children: pages),
            ),
            MiniPlayer(
              player: widget.player,
              palette: p,
              lyrics: widget.lyrics,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: p.surface,
        indicatorColor: p.accent.withValues(alpha: .16),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: nav
            .map(
              (n) => NavigationDestination(
                icon: AudivaIcon(n.$2, size: 21, color: p.muted),
                selectedIcon: AudivaIcon(n.$2, size: 22, color: p.accent),
                label: n.$1,
              ),
            )
            .toList(),
      ),
    );
  }
}
