import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import '../theme/whis_theme.dart';
import 'local_music_service.dart';
import 'local_stream_proxy.dart';
import 'lyrics_service.dart';
import 'playlist_import_service.dart';
import 'scrobble_service.dart';
import 'subsonic_service.dart';
import 'youtube_music_service.dart';

class WhisAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player;
  VoidCallback? onSkipNext;
  VoidCallback? onSkipPrevious;

  WhisAudioHandler(this.player) {
    player.playbackEventStream.listen(_broadcastState);
  }

  void updateNowPlayingMedia(Track track, Duration? knownDuration) {
    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album.isEmpty ? 'WHIS BEATS' : track.album,
        duration: knownDuration ?? (track.duration > Duration.zero ? track.duration : null),
        artUri: track.artUrl != null ? Uri.tryParse(track.artUrl!) : null,
      ),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async => onSkipNext?.call();

  @override
  Future<void> skipToPrevious() async => onSkipPrevious?.call();

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }
}

class WhisAppState extends ChangeNotifier {
  final WhisThemeController themeController;
  final YouTubeMusicService ytMusic = YouTubeMusicService();
  late final PlaylistImportService playlistImporter = PlaylistImportService(ytMusic);
  final LyricsService lyricsService = LyricsService();
  final LocalMusicService localMusic = LocalMusicService();
  final SubsonicService subsonic = SubsonicService();
  final ScrobbleService scrobbler = ScrobbleService();
  final LocalStreamProxy _proxy = LocalStreamProxy();

  late final AndroidEqualizer _equalizer = AndroidEqualizer();
  late final AudioPlayer _player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
  );
  WhisAudioHandler? _handler;

  List<Track> _queue = [];
  List<Track> _originalQueue = [];
  int _currentIndex = -1;
  bool _isShuffle = false;
  PlaybackRepeatMode _repeatMode = PlaybackRepeatMode.off;
  bool _isLoadingTrack = false;
  String? _playbackError;
  int _loadGeneration = 0;

  // Library / collections
  List<Track> _quickPicks = [];
  List<HomeShelf> _homeShelves = [];
  List<Track> _localTracks = [];
  List<Track> _likedTracks = [];
  final Set<String> _removedLikedIds = {};
  List<Track> _historyTracks = [];
  List<Track> _recentSearches = [];
  List<PlaylistModel> _playlists = [];
  List<PlaylistModel> _ytPlaylists = [];
  bool _syncingYt = false;
  String? _ytSyncStatus;

  // Listening Stats
  int _totalListenSeconds = 0;
  final Map<String, int> _trackCounts = {};
  final Map<String, int> _artistCounts = {};
  final Map<String, int> _albumCounts = {};
  final Map<String, String> _trackArtUrls = {};
  final Map<String, String> _artistArtUrls = {};
  final Map<String, String> _albumArtUrls = {};
  Timer? _listenTimer;

  // Streaming services & playback settings
  bool _guestMode = false;
  String _activeService = 'youtube';
  bool _gaplessEnabled = true;
  bool _normalizationEnabled = true;
  StreamQuality _streamQuality = StreamQuality.high;
  final Map<String, String> _providerCookies = {};
  List<String> _musicFolders = [];

  // Lyrics for current track
  LyricsResult _currentLyrics = const LyricsResult();
  bool _loadingLyrics = false;

  // Sleep timer
  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  bool _sleepAfterTrack = false;

  // Equalizer state
  bool _eqEnabled = false;
  List<double> _eqGains = [0, 0, 0, 0, 0];
  String _eqPreset = 'Flat';
  double _playbackSpeed = 1.0;

  WhisAppState({required this.themeController});

  AudioPlayer get player => _player;
  List<Track> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  Track? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;

  bool get isPlaying => _player.playing;
  bool get isLoadingTrack => _isLoadingTrack;
  bool get isShuffle => _isShuffle;
  PlaybackRepeatMode get repeatMode => _repeatMode;
  String? get playbackError => _playbackError;

  List<Track> get quickPicks => _quickPicks;
  List<HomeShelf> get homeShelves => _homeShelves;
  List<Track> get localTracks => _localTracks;
  List<Track> get likedTracks => _likedTracks;
  List<Track> get historyTracks => _historyTracks;
  List<Track> get recentSearches => List.unmodifiable(_recentSearches);
  List<PlaylistModel> get playlists => [..._playlists, ..._ytPlaylists];
  List<PlaylistModel> get customPlaylists => List.unmodifiable(_playlists);
  List<PlaylistModel> get ytPlaylists => _ytPlaylists;
  bool get syncingYt => _syncingYt;
  String? get ytSyncStatus => _ytSyncStatus;

  int get totalListenSeconds => _totalListenSeconds;
  int get totalListenMinutes => (_totalListenSeconds / 60).floor();
  int get totalPlaysCount => _trackCounts.values.fold(0, (sum, c) => sum + c);
  String get topSongName => _topKey(_trackCounts) ?? 'None yet';
  String get topArtistName => _topKey(_artistCounts) ?? 'None yet';
  String get topAlbumName => _topKey(_albumCounts) ?? 'None yet';
  int get topSongPlayCount => _trackCounts[topSongName] ?? 0;
  int get topArtistPlayCount => _artistCounts[topArtistName] ?? 0;
  int get topAlbumPlayCount => _albumCounts[topAlbumName] ?? 0;
  String? get topSongArtUrl => _trackArtUrls[topSongName] ?? _findArtForTitle(topSongName);
  String? get topArtistArtUrl => _artistArtUrls[topArtistName];
  String? get topAlbumArtUrl => _albumArtUrls[topAlbumName] ?? _findArtForAlbum(topAlbumName);

  String? _findArtForTitle(String title) {
    for (final list in [_historyTracks, _likedTracks, _localTracks, _quickPicks]) {
      for (final t in list) {
        if (t.title == title && (t.artUrl?.isNotEmpty ?? false)) return t.artUrl;
      }
    }
    return null;
  }

  String? _findArtForAlbum(String album) {
    for (final list in [_historyTracks, _likedTracks, _localTracks, _quickPicks]) {
      for (final t in list) {
        if (t.album == album && (t.artUrl?.isNotEmpty ?? false)) return t.artUrl;
      }
    }
    return null;
  }

  String? _topKey(Map<String, int> map) {
    if (map.isEmpty) return null;
    return map.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  bool get guestMode => _guestMode;
  String get activeService => _activeService;
  bool get gaplessEnabled => _gaplessEnabled;
  bool get normalizationEnabled => _normalizationEnabled;
  StreamQuality get streamQuality => _streamQuality;
  List<String> get musicFolders => List.unmodifiable(_musicFolders);
  bool isProviderConnected(String id) {
    if (id == 'youtube') return ytMusic.isSignedIn;
    if (id == 'subsonic') return subsonic.isConfigured;
    return (_providerCookies[id]?.isNotEmpty ?? false);
  }

  LyricsResult get currentLyrics => _currentLyrics;
  bool get loadingLyrics => _loadingLyrics;

  Duration? get sleepRemaining => _sleepRemaining;
  bool get sleepAfterTrack => _sleepAfterTrack;

  bool get eqEnabled => _eqEnabled;
  List<double> get eqGains => List.unmodifiable(_eqGains);
  String get eqPreset => _eqPreset;
  double get playbackSpeed => _playbackSpeed;

  Future<void> init() async {
    await _proxy.start();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    try {
      _handler = await AudioService.init(
        builder: () => WhisAudioHandler(_player),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'io.github.namangaonkar.whis_beats.audio',
          androidNotificationChannelName: 'WHIS BEATS Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
      _handler?.onSkipNext = () => next();
      _handler?.onSkipPrevious = () => previous();
    } catch (_) {
      // Fallback if background service registration fails on unusual ROMs
    }

    _player.playerStateStream.listen((state) {
      if (state.playing || state.processingState == ProcessingState.ready) {
        if (_isLoadingTrack) _isLoadingTrack = false;
      }
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
      notifyListeners();
    });

    _player.durationStream.listen((dur) {
      final track = currentTrack;
      if (track != null && dur != null) {
        _handler?.updateNowPlayingMedia(track, dur);
      }
    });

    _listenTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_player.playing) {
        _totalListenSeconds++;
        if (_totalListenSeconds % 15 == 0) {
          _saveStats();
          notifyListeners();
        }
      }
    });

    await Future.wait([
      themeController.load(),
      ytMusic.loadAuth(),
      subsonic.load(),
      scrobbler.load(),
      _loadPersistedData(),
    ]);

    refreshHomeFeed();
    if (ytMusic.isSignedIn) {
      syncYouTubeLibrary();
    }
  }

  Future<void> _loadPersistedData() async {
    final prefs = await SharedPreferences.getInstance();
    _guestMode = prefs.getBool('whis_guest_mode') ?? false;
    _activeService = prefs.getString('whis_active_service') ?? 'youtube';
    _gaplessEnabled = prefs.getBool('whis_gapless') ?? true;
    _normalizationEnabled = prefs.getBool('whis_normalization') ?? true;
    final qIdx = prefs.getInt('whis_stream_quality') ?? StreamQuality.high.index;
    _streamQuality = StreamQuality.values[qIdx.clamp(0, StreamQuality.values.length - 1)];
    _musicFolders = prefs.getStringList('whis_music_folders') ?? [];
    for (final id in ['spotify', 'apple', 'deezer', 'tidal']) {
      final c = prefs.getString('whis_cookie_$id');
      if (c != null && c.isNotEmpty) _providerCookies[id] = c;
    }
    final likedJson = prefs.getString('whis_liked');
    if (likedJson != null) {
      _likedTracks = (jsonDecode(likedJson) as List<dynamic>)
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final removedLiked = prefs.getStringList('whis_unliked_ids') ?? [];
    _removedLikedIds
      ..clear()
      ..addAll(removedLiked);
    final recentJson = prefs.getString('whis_recent_searches');
    if (recentJson != null) {
      _recentSearches = (jsonDecode(recentJson) as List<dynamic>)
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final historyJson = prefs.getString('whis_history');
    if (historyJson != null) {
      _historyTracks = (jsonDecode(historyJson) as List<dynamic>)
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final playlistsJson = prefs.getString('whis_playlists');
    if (playlistsJson != null) {
      _playlists = (jsonDecode(playlistsJson) as List<dynamic>)
          .map((e) => PlaylistModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final localJson = prefs.getString('whis_local_tracks');
    if (localJson != null) {
      _localTracks = (jsonDecode(localJson) as List<dynamic>)
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    _totalListenSeconds = prefs.getInt('whis_listen_secs') ?? 0;
    _decodeCounts(prefs.getString('whis_stat_tracks'), _trackCounts);
    _decodeCounts(prefs.getString('whis_stat_artists'), _artistCounts);
    _decodeCounts(prefs.getString('whis_stat_albums'), _albumCounts);
    _decodeStringMap(prefs.getString('whis_stat_track_arts'), _trackArtUrls);
    _decodeStringMap(prefs.getString('whis_stat_artist_arts'), _artistArtUrls);
    _decodeStringMap(prefs.getString('whis_stat_album_arts'), _albumArtUrls);
    notifyListeners();
  }

  void _decodeStringMap(String? raw, Map<String, String> target) {
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      decoded.forEach((k, v) {
        if (v is String && v.isNotEmpty) target[k] = v;
      });
    } catch (_) {}
  }

  void _decodeCounts(String? raw, Map<String, int> target) {
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      decoded.forEach((k, v) {
        if (v is num) target[k] = v.toInt();
      });
    } catch (_) {}
  }

  Future<void> _saveStats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('whis_listen_secs', _totalListenSeconds);
    await prefs.setString('whis_stat_tracks', jsonEncode(_trackCounts));
    await prefs.setString('whis_stat_artists', jsonEncode(_artistCounts));
    await prefs.setString('whis_stat_albums', jsonEncode(_albumCounts));
    await prefs.setString('whis_stat_track_arts', jsonEncode(_trackArtUrls));
    await prefs.setString('whis_stat_artist_arts', jsonEncode(_artistArtUrls));
    await prefs.setString('whis_stat_album_arts', jsonEncode(_albumArtUrls));
  }

  Future<void> _saveLiked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_liked',
      jsonEncode(_likedTracks.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_history',
      jsonEncode(_historyTracks.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> _savePlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_playlists',
      jsonEncode(_playlists.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> _saveLocalTracks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_local_tracks',
      jsonEncode(_localTracks.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> refreshHomeFeed() async {
    final results = await Future.wait([
      ytMusic.fetchHomeShelves(),
      ytMusic.getQuickPicks(),
    ]);
    final shelves = results[0] as List<HomeShelf>;
    final picks = results[1] as List<Track>;
    if (shelves.isNotEmpty) {
      _homeShelves = shelves;
    }
    if (picks.isNotEmpty) {
      _quickPicks = picks;
      for (final t in picks.take(3)) {
        if (t.videoId != null) {
          ytMusic.prefetchStream(t.videoId!, quality: _streamQuality);
        }
      }
    }
    notifyListeners();
  }

  Future<void> syncYouTubeLibrary() async {
    if (!ytMusic.isSignedIn) {
      _ytSyncStatus = 'Not signed in to YouTube Music';
      notifyListeners();
      return;
    }
    _syncingYt = true;
    _ytSyncStatus = 'Syncing YouTube Music...';
    notifyListeners();
    try {
      final results = await Future.wait([
        ytMusic.fetchUserPlaylists(),
        ytMusic.fetchLikedSongs(),
      ]);
      final pls = results[0] as List<PlaylistModel>;
      final liked = results[1] as List<Track>;
      if (pls.isNotEmpty) {
        _ytPlaylists = pls;
      }
      if (liked.isNotEmpty) {
        final localLiked = _likedTracks
            .where((t) => t.source != TrackSource.youtube && !_removedLikedIds.contains(t.id));
        final ytLiked = liked.where((t) => !_removedLikedIds.contains(t.id));
        final merged = <String, Track>{
          for (final t in localLiked) t.id: t,
          for (final t in ytLiked) t.id: t,
        };
        _likedTracks = merged.values.toList();
        await _saveLiked();
      }
      if (pls.isEmpty && liked.isEmpty) {
        _ytSyncStatus = ytMusic.lastBrowseError != null
            ? 'YT Sync error: ${ytMusic.lastBrowseError} — try signing in again'
            : 'No playlists returned — try re-signing in to YouTube Music';
      } else {
        _ytSyncStatus = 'Synced ${pls.length} playlists, ${liked.length} liked songs';
      }
    } finally {
      _syncingYt = false;
      notifyListeners();
    }
  }

  Future<PlaylistModel> loadPlaylistTracks(PlaylistModel pl) async {
    if (pl.tracks.isNotEmpty || pl.source != TrackSource.youtube) {
      return pl;
    }
    final tracks = await ytMusic.fetchPlaylistTracks(pl.id);
    if (tracks.isEmpty) return pl;
    final updated = PlaylistModel(
      id: pl.id,
      title: pl.title,
      subtitle: pl.subtitle,
      artUrl: pl.artUrl,
      tracks: tracks,
      source: pl.source,
    );
    final idx = _ytPlaylists.indexWhere((p) => p.id == pl.id);
    if (idx != -1) {
      _ytPlaylists[idx] = updated;
      notifyListeners();
    }
    return updated;
  }

  Future<void> setStreamQuality(StreamQuality quality) async {
    _streamQuality = quality;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('whis_stream_quality', quality.index);
  }

  Future<void> playRemotePlaylist(PlaylistModel pl) async {
    if (pl.tracks.isNotEmpty) {
      await playTrack(pl.tracks.first, queueContext: pl.tracks);
      return;
    }
    if (pl.source == TrackSource.youtube) {
      final tracks = await ytMusic.fetchPlaylistTracks(pl.id);
      if (tracks.isNotEmpty) {
        final idx = _ytPlaylists.indexWhere((p) => p.id == pl.id);
        if (idx != -1) {
          _ytPlaylists[idx] = PlaylistModel(
            id: pl.id,
            title: pl.title,
            subtitle: pl.subtitle,
            artUrl: pl.artUrl,
            tracks: tracks,
            source: pl.source,
          );
          notifyListeners();
        }
        await playTrack(tracks.first, queueContext: tracks);
      }
    }
  }

  Future<void> setProviderCookie(String id, String cookie) async {
    if (id == 'youtube') {
      await ytMusic.saveCookie(cookie);
      _activeService = 'youtube';
      _guestMode = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('whis_active_service', 'youtube');
      await prefs.setBool('whis_guest_mode', false);
      notifyListeners();
      await Future.wait([refreshHomeFeed(), syncYouTubeLibrary()]);
      return;
    }
    _providerCookies[id] = cookie;
    _activeService = id;
    _guestMode = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('whis_cookie_$id', cookie);
    await prefs.setString('whis_active_service', id);
    await prefs.setBool('whis_guest_mode', false);
    notifyListeners();
  }

  Future<void> signOutProvider(String id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == 'youtube') {
      await ytMusic.signOut();
      _ytPlaylists = [];
    } else {
      _providerCookies.remove(id);
      await prefs.remove('whis_cookie_$id');
    }
    notifyListeners();
  }

  Future<void> setGuestMode(bool value) async {
    _guestMode = value;
    if (value) _activeService = 'guest';
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whis_guest_mode', value);
    await prefs.setString('whis_active_service', _activeService);
  }

  Future<void> setGaplessEnabled(bool value) async {
    _gaplessEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whis_gapless', value);
  }

  Future<void> setNormalizationEnabled(bool value) async {
    _normalizationEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whis_normalization', value);
  }

  Future<bool> addMusicFolder() async {
    final dir = await localMusic.pickFolder();
    if (dir == null || dir.isEmpty) return false;
    if (!_musicFolders.contains(dir)) {
      _musicFolders.add(dir);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('whis_music_folders', _musicFolders);
    }
    await scanLocalLibrary();
    return true;
  }

  Future<void> scanLocalLibrary() async {
    final scanned = await localMusic.scanDeviceAudio(extraFolders: _musicFolders);
    final merged = <String, Track>{
      for (final t in _localTracks) t.id: t,
      for (final t in scanned) t.id: t,
    };
    _localTracks = merged.values.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    await _saveLocalTracks();
    notifyListeners();
  }

  Future<int> pickLocalFiles() async {
    final picked = await localMusic.pickAudioFiles();
    if (picked.isEmpty) return 0;
    final merged = <String, Track>{
      for (final t in _localTracks) t.id: t,
      for (final t in picked) t.id: t,
    };
    _localTracks = merged.values.toList();
    await _saveLocalTracks();
    notifyListeners();
    playTrack(picked.first, queueContext: picked);
    return picked.length;
  }

  Future<void> playTrack(Track track, {List<Track>? queueContext}) async {
    if (queueContext != null && queueContext.isNotEmpty) {
      _originalQueue = List<Track>.from(queueContext);
      if (_isShuffle && _originalQueue.length > 1) {
        final rest = _originalQueue.where((t) => t.id != track.id).toList()
          ..shuffle(Random());
        _queue = [track, ...rest];
        _currentIndex = 0;
      } else {
        _queue = List<Track>.from(_originalQueue);
        _currentIndex = _queue.indexWhere((t) => t.id == track.id);
        if (_currentIndex == -1) {
          _queue.insert(0, track);
          _originalQueue.insert(0, track);
          _currentIndex = 0;
        }
      }
    } else {
      final existing = _queue.indexWhere((t) => t.id == track.id);
      if (existing != -1) {
        _currentIndex = existing;
      } else {
        _queue = [track];
        _originalQueue = [track];
        _currentIndex = 0;
      }
    }
    await _startCurrentTrack();
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    await _startCurrentTrack();
  }

  void clearUpcomingQueue() {
    if (_queue.isEmpty || _currentIndex < 0 || _currentIndex >= _queue.length) {
      _queue = [];
      _originalQueue = [];
      _currentIndex = -1;
    } else {
      final current = _queue[_currentIndex];
      _queue = [current];
      _originalQueue = [current];
      _currentIndex = 0;
    }
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= _queue.length) return;
    final currentId = currentTrack?.id;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (currentId != null) {
      _currentIndex = _queue.indexWhere((t) => t.id == currentId);
    }
    notifyListeners();
  }

  void addToQueue(Track track) {
    if (_queue.isEmpty) {
      playTrack(track);
      return;
    }
    _queue.add(track);
    _originalQueue.add(track);
    notifyListeners();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    final removed = _queue.removeAt(index);
    _originalQueue.removeWhere((t) => t.id == removed.id);
    if (index < _currentIndex) {
      _currentIndex--;
    } else if (index == _currentIndex) {
      if (_queue.isEmpty) {
        _currentIndex = -1;
        _player.stop();
      } else {
        _currentIndex = _currentIndex.clamp(0, _queue.length - 1);
        _startCurrentTrack();
      }
    }
    notifyListeners();
  }

  Future<void> _startCurrentTrack() async {
    final track = currentTrack;
    if (track == null) return;

    final gen = ++_loadGeneration;
    _isLoadingTrack = true;
    _playbackError = null;
    notifyListeners();

    // Stop previous track immediately so old audio never bleeds while next loads
    try {
      await _player.stop();
    } catch (_) {}
    if (gen != _loadGeneration) return;

    themeController.updateFromArtUrl(track.artUrl);
    _handler?.updateNowPlayingMedia(track, null);
    _loadLyricsForTrack(track);
    _recordHistory(track);
    scrobbler.scrobbleNowPlaying(track);

    try {
      if (track.source == TrackSource.local && track.localPath != null) {
        await _player.setFilePath(track.localPath!);
      } else if (track.source == TrackSource.youtube && track.videoId != null) {
        if (!_proxy.isRunning) {
          await _proxy.start();
        }
        final candidates = await ytMusic.resolveStreamCandidates(
          track.videoId!,
          quality: _streamQuality,
        );
        if (gen != _loadGeneration) return;
        if (candidates.isEmpty) {
          throw Exception('Could not resolve playable stream for "${track.title}".');
        }
        _proxy.register(track.videoId!, candidates);
        await _player.setUrl(_proxy.streamUrlFor(track.videoId!));
      } else {
        final uriStr = track.audioUrl;
        if (uriStr == null || uriStr.isEmpty) {
          throw Exception('Could not resolve playable stream for "${track.title}".');
        }
        await _player.setAudioSource(AudioSource.uri(Uri.parse(uriStr)));
      }
      if (gen != _loadGeneration) return;
      if (_playbackSpeed != 1.0) {
        await _player.setSpeed(_playbackSpeed);
      }
      _isLoadingTrack = false;
      notifyListeners();
      unawaited(_player.play());
      _prefetchNextTrack();
    } catch (e) {
      if (gen != _loadGeneration) return;
      _playbackError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (gen == _loadGeneration) {
        _isLoadingTrack = false;
        notifyListeners();
      }
    }
  }

  void _prefetchNextTrack() {
    if (_currentIndex + 1 < _queue.length) {
      final nextTrack = _queue[_currentIndex + 1];
      if (nextTrack.source == TrackSource.youtube && nextTrack.videoId != null) {
        ytMusic.prefetchStream(nextTrack.videoId!, quality: _streamQuality);
      }
    }
  }

  Future<void> _loadLyricsForTrack(Track track) async {
    _loadingLyrics = true;
    _currentLyrics = const LyricsResult();
    notifyListeners();
    _currentLyrics = await lyricsService.fetchLyrics(track);
    _loadingLyrics = false;
    notifyListeners();
  }

  void _recordHistory(Track track) {
    _historyTracks.removeWhere((t) => t.id == track.id);
    _historyTracks.insert(0, track);
    if (_historyTracks.length > 60) {
      _historyTracks = _historyTracks.sublist(0, 60);
    }
    _trackCounts[track.title] = (_trackCounts[track.title] ?? 0) + 1;
    final hasArt = track.artUrl != null && track.artUrl!.isNotEmpty;
    if (hasArt) {
      _trackArtUrls[track.title] = track.artUrl!;
      if (track.artist.isNotEmpty && track.artist != 'YouTube Music') {
        _artistArtUrls[track.artist] = track.artUrl!;
      }
    }
    if (track.artist.isNotEmpty && track.artist != 'YouTube Music') {
      _artistCounts[track.artist] = (_artistCounts[track.artist] ?? 0) + 1;
    }
    final cleanAlbum = track.album.trim();
    if (cleanAlbum.isNotEmpty &&
        cleanAlbum != 'YouTube Music' &&
        cleanAlbum != 'WHIS BEATS') {
      _albumCounts[cleanAlbum] = (_albumCounts[cleanAlbum] ?? 0) + 1;
      if (hasArt) {
        _albumArtUrls[cleanAlbum] = track.artUrl!;
      }
    }
    _saveHistory();
    _saveStats();
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;
    if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
    } else if (_repeatMode == PlaybackRepeatMode.all) {
      _currentIndex = 0;
    } else {
      await _player.stop();
      notifyListeners();
      return;
    }
    await _startCurrentTrack();
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      _currentIndex--;
    } else if (_repeatMode == PlaybackRepeatMode.all) {
      _currentIndex = _queue.length - 1;
    } else {
      await _player.seek(Duration.zero);
      return;
    }
    await _startCurrentTrack();
  }

  void _handleTrackCompleted() {
    final track = currentTrack;
    if (track != null) {
      scrobbler.scrobbleCompleted(track);
    }
    if (_sleepAfterTrack) {
      _sleepAfterTrack = false;
      _player.pause();
      notifyListeners();
      return;
    }
    if (_repeatMode == PlaybackRepeatMode.one) {
      _player.seek(Duration.zero);
      _player.play();
      return;
    }
    next();
  }

  void toggleShuffle() {
    _isShuffle = !_isShuffle;
    if (_queue.length > 1) {
      final current = currentTrack;
      if (_isShuffle) {
        _originalQueue = List<Track>.from(_queue);
        if (current != null) {
          final rest = _queue.where((t) => t.id != current.id).toList()
            ..shuffle(Random());
          _queue = [current, ...rest];
          _currentIndex = 0;
        } else {
          _queue.shuffle(Random());
        }
      } else if (_originalQueue.isNotEmpty) {
        _queue = List<Track>.from(_originalQueue);
        if (current != null) {
          final idx = _queue.indexWhere((t) => t.id == current.id);
          _currentIndex = idx != -1 ? idx : 0;
        }
      }
    }
    notifyListeners();
  }

  void cycleRepeatMode() {
    _repeatMode = switch (_repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
    };
    notifyListeners();
  }

  bool isLiked(Track track) => _likedTracks.any((t) => t.id == track.id);

  Future<void> toggleLike(Track track) async {
    if (isLiked(track)) {
      _likedTracks.removeWhere((t) => t.id == track.id);
      _removedLikedIds.add(track.id);
    } else {
      _removedLikedIds.remove(track.id);
      _likedTracks.insert(0, track);
    }
    notifyListeners();
    await _saveLiked();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('whis_unliked_ids', _removedLikedIds.toList());
  }

  Future<void> addRecentSearch(Track track) async {
    _recentSearches.removeWhere((t) => t.id == track.id);
    _recentSearches.insert(0, track);
    if (_recentSearches.length > 25) {
      _recentSearches = _recentSearches.sublist(0, 25);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_recent_searches',
      jsonEncode(_recentSearches.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> removeRecentSearch(String trackId) async {
    _recentSearches.removeWhere((t) => t.id == trackId);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'whis_recent_searches',
      jsonEncode(_recentSearches.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> clearRecentSearches() async {
    _recentSearches.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('whis_recent_searches');
  }

  Future<void> removeLocalTrack(Track track) async {
    _localTracks.removeWhere((t) => t.id == track.id);
    notifyListeners();
    await _saveLocalTracks();
  }

  Future<void> removeMusicFolder(String folder) async {
    _musicFolders.remove(folder);
    _localTracks.removeWhere(
      (t) => t.localPath != null && t.localPath!.startsWith(folder),
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('whis_music_folders', _musicFolders);
    await _saveLocalTracks();
  }

  Future<void> clearLocalTracks() async {
    _localTracks.clear();
    _musicFolders.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('whis_music_folders');
    await _saveLocalTracks();
  }

  Future<void> createPlaylist(String title, {Track? initialTrack}) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final pl = PlaylistModel(
      id: 'pl:${DateTime.now().millisecondsSinceEpoch}',
      title: clean,
      tracks: initialTrack != null ? [initialTrack] : [],
    );
    _playlists.insert(0, pl);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> addTrackToPlaylist(String playlistId, Track track) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final pl = _playlists[idx];
    if (pl.tracks.any((t) => t.id == track.id)) return;
    _playlists[idx] = PlaylistModel(
      id: pl.id,
      title: pl.title,
      subtitle: pl.subtitle,
      artUrl: pl.artUrl ?? track.artUrl,
      tracks: [...pl.tracks, track],
      source: pl.source,
    );
    notifyListeners();
    await _savePlaylists();
  }

  // Sleep Timer
  void setSleepTimer(Duration duration) {
    cancelSleepTimer();
    _sleepRemaining = duration;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepRemaining == null) {
        timer.cancel();
        return;
      }
      final next = _sleepRemaining! - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        cancelSleepTimer();
        _player.pause();
      } else {
        _sleepRemaining = next;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void setSleepAfterTrack(bool value) {
    cancelSleepTimer();
    _sleepAfterTrack = value;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
    _sleepAfterTrack = false;
    notifyListeners();
  }

  // Equalizer & Speed
  Future<void> setEqEnabled(bool enabled) async {
    _eqEnabled = enabled;
    try {
      await _equalizer.setEnabled(enabled);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEqBand(int index, double gainDb) async {
    if (index < 0 || index >= _eqGains.length) return;
    _eqGains[index] = gainDb.clamp(-10.0, 10.0);
    _eqPreset = 'Custom';
    await _applyEqBands();
    notifyListeners();
  }

  Future<void> applyEqPreset(String name, List<double> gains) async {
    _eqPreset = name;
    _eqGains = List<double>.from(gains);
    _eqEnabled = true;
    try {
      await _equalizer.setEnabled(true);
    } catch (_) {}
    await _applyEqBands();
    notifyListeners();
  }

  Future<void> _applyEqBands() async {
    try {
      final params = await _equalizer.parameters;
      for (var i = 0; i < params.bands.length && i < _eqGains.length; i++) {
        await params.bands[i].setGain(_eqGains[i]);
      }
    } catch (_) {}
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed.clamp(0.5, 2.0);
    await _player.setSpeed(_playbackSpeed);
    notifyListeners();
  }

  Future<PlaylistModel> importPlaylistFromUrl(String url) async {
    final res = await playlistImporter.importFromUrl(url);
    final pl = PlaylistModel(
      id: 'imp:${DateTime.now().millisecondsSinceEpoch}',
      title: res.title,
      subtitle: 'Imported from ${res.platform} • ${res.tracks.length} songs',
      artUrl: res.artUrl,
      tracks: res.tracks,
    );
    _playlists.insert(0, pl);
    notifyListeners();
    await _savePlaylists();
    return pl;
  }

  Future<void> removeTrackFromPlaylist(String playlistId, Track track) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final pl = _playlists[idx];
    _playlists[idx] = PlaylistModel(
      id: pl.id,
      title: pl.title,
      subtitle: pl.subtitle,
      artUrl: pl.artUrl,
      tracks: pl.tracks.where((t) => t.id != track.id).toList(),
      source: pl.source,
    );
    notifyListeners();
    await _savePlaylists();
  }

  @override
  void dispose() {
    _listenTimer?.cancel();
    _sleepTimer?.cancel();
    _proxy.stop();
    _player.dispose();
    super.dispose();
  }
}
