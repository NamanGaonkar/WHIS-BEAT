import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track.dart';

typedef StreamCandidate = ({
  String url,
  Map<String, String> headers,
  String mimeType,
  int? contentLength,
});

class CachedStream {
  final List<StreamCandidate> candidates;
  final DateTime fetchedAt;

  CachedStream(this.candidates) : fetchedAt = DateTime.now();

  bool get isFresh => DateTime.now().difference(fetchedAt).inMinutes < 45;
}

class HomeShelf {
  final String title;
  final List<Track> tracks;

  const HomeShelf({required this.title, required this.tracks});
}

class SearchCategory {
  final String title;
  final String query;
  final String? browseId;
  final String? params;
  final int colorValue;

  const SearchCategory({
    required this.title,
    required this.query,
    this.browseId,
    this.params,
    required this.colorValue,
  });
}

class YouTubeMusicService {
  final YoutubeExplode _yt = YoutubeExplode();
  final Map<String, CachedStream> _streamCache = {};

  static const _webRemixClient = {
    'clientName': 'WEB_REMIX',
    'clientVersion': '1.20260101.01.00',
    'hl': 'en',
    'gl': 'US',
  };

  static const _androidVrClient = {
    'clientName': 'ANDROID_VR',
    'clientVersion': '1.60.19',
    'androidSdkVersion': 34,
    'hl': 'en',
    'gl': 'US',
  };

  static const _iosClient = {
    'clientName': 'IOS',
    'clientVersion': '19.29.1',
    'deviceMake': 'Apple',
    'deviceModel': 'iPhone16,2',
    'osName': 'iPhone',
    'osVersion': '17.5.1.21F90',
    'hl': 'en',
    'gl': 'US',
  };

  String? _cookie;
  String? get cookie => _cookie;
  String? _lastBrowseError;
  String? get lastBrowseError => _lastBrowseError;

  bool get isSignedIn =>
      _cookie != null &&
      (_cookie!.contains('SAPISID') ||
          _cookie!.contains('__Secure-3PAPISID') ||
          _cookie!.contains('__Secure-1PAPISID'));

  Future<void> loadAuth() async {
    final prefs = await SharedPreferences.getInstance();
    _cookie = prefs.getString('whis_yt_cookie');
  }

  Future<void> saveCookie(String cookie) async {
    _cookie = cookie;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('whis_yt_cookie', cookie);
  }

  Future<void> signOut() async {
    _cookie = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('whis_yt_cookie');
  }

  Map<String, String> _headers({bool android = false}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'User-Agent': android
          ? 'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 14)'
          : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      'Origin': 'https://music.youtube.com',
      'Referer': 'https://music.youtube.com/',
    };

    if (_cookie != null && _cookie!.isNotEmpty) {
      headers['Cookie'] = _cookie!;
      headers['X-Goog-AuthUser'] = '0';
      headers['X-Youtube-Client-Name'] = '67';
      headers['X-Youtube-Client-Version'] = '1.20260101.01.00';
      final ts = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
      final authParts = <String>[];
      final sapisid = _extractCookie(_cookie!, 'SAPISID');
      final sapisid3p = _extractCookie(_cookie!, '__Secure-3PAPISID');
      final sapisid1p = _extractCookie(_cookie!, '__Secure-1PAPISID');
      if (sapisid != null) {
        final d = sha1.convert(utf8.encode('$ts $sapisid https://music.youtube.com')).toString();
        authParts.add('SAPISIDHASH ${ts}_$d');
      }
      if (sapisid1p != null) {
        final d = sha1.convert(utf8.encode('$ts $sapisid1p https://music.youtube.com')).toString();
        authParts.add('SAPISID1PHASH ${ts}_$d');
      }
      if (sapisid3p != null) {
        final d = sha1.convert(utf8.encode('$ts $sapisid3p https://music.youtube.com')).toString();
        authParts.add('SAPISID3PHASH ${ts}_$d');
      }
      if (authParts.isNotEmpty) {
        headers['Authorization'] = authParts.join(' ');
        headers['X-Origin'] = 'https://music.youtube.com';
      }
    }
    return headers;
  }

  String? _extractCookie(String raw, String name) {
    for (final part in raw.split(';')) {
      final trimmed = part.trim();
      if (trimmed.startsWith('$name=')) {
        return trimmed.substring(name.length + 1);
      }
    }
    return null;
  }

  Future<List<Track>> searchSongs(String query) async {
    if (query.trim().isEmpty) return [];
    final uri =
        Uri.parse('https://music.youtube.com/youtubei/v1/search?prettyPrint=false');
    final body = jsonEncode({
      'context': {'client': _webRemixClient},
      'query': query,
      'params': 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV',
    });

    try {
      final res = await http
          .post(uri, headers: _headers(), body: body)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final tracks = _parseBrowseTracks(jsonDecode(res.body) as Map<String, dynamic>);
        if (tracks.isNotEmpty) return tracks;
      }

      final res2 = await http
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'context': {'client': _webRemixClient},
              'query': query,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res2.statusCode == 200) {
        return _parseBrowseTracks(jsonDecode(res2.body) as Map<String, dynamic>);
      }
    } catch (_) {}
    return [];
  }

  Future<List<HomeShelf>> fetchHomeShelves() async {
    final data = await _browse('FEmusic_home');
    if (data == null) return const [];

    final shelves = <HomeShelf>[];
    _walkJson(data, (node) {
      if (node.containsKey('musicCarouselShelfRenderer')) {
        final shelf = node['musicCarouselShelfRenderer'] as Map<String, dynamic>;
        final title = _runsText(
          shelf['header']?['musicCarouselShelfBasicHeaderRenderer']?['title'],
        );
        final tracks = _parseBrowseTracks(shelf);
        if (title.isNotEmpty && tracks.isNotEmpty) {
          shelves.add(HomeShelf(title: title, tracks: tracks));
        }
      } else if (node.containsKey('musicShelfRenderer')) {
        final shelf = node['musicShelfRenderer'] as Map<String, dynamic>;
        final title = _runsText(shelf['title']);
        final tracks = _parseBrowseTracks(shelf);
        if (title.isNotEmpty && tracks.isNotEmpty) {
          shelves.add(HomeShelf(title: title, tracks: tracks));
        }
      }
    });
    return shelves;
  }

  Future<List<Track>> getQuickPicks() async {
    final data = await _browse('FEmusic_home');
    if (data != null) {
      final tracks = _parseBrowseTracks(data);
      if (tracks.isNotEmpty) return tracks;
    }
    return searchSongs('Top Hits 2026');
  }

  /// Syncs the user's YouTube Music Liked Songs when signed in.
  Future<List<Track>> fetchLikedSongs() async {
    if (!isSignedIn) return [];
    for (final browseId in ['FEmusic_liked_videos', 'VLLM']) {
      final data = await _browse(browseId);
      if (data == null) continue;
      final tracks = _parseBrowseTracks(data);
      if (tracks.isNotEmpty) return tracks;
    }
    return [];
  }

  String? _extractPlaylistBrowseId(Map<String, dynamic> item) {
    final direct =
        item['navigationEndpoint']?['browseEndpoint']?['browseId'] as String?;
    if (direct != null && direct.isNotEmpty) return direct;
    String? found;
    _walkJson(item, (n) {
      if (found == null && n['browseId'] is String) {
        final b = n['browseId'] as String;
        if (b.startsWith('VL') ||
            b.startsWith('PL') ||
            b == 'LM' ||
            b == 'SE' ||
            b.startsWith('RDCLAK')) {
          found = b;
        }
      }
    });
    return found;
  }

  /// Syncs the user's YouTube Music Playlists when signed in.
  Future<List<PlaylistModel>> fetchUserPlaylists() async {
    if (!isSignedIn) return [];
    final playlists = <PlaylistModel>[];
    final seen = <String>{};

    for (final endpoint in ['FEmusic_liked_playlists', 'FEmusic_library_landing']) {
      final data = await _browse(endpoint);
      if (data == null) continue;

      _walkJson(data, (node) {
        if (node.containsKey('musicTwoRowItemRenderer')) {
          final item = node['musicTwoRowItemRenderer'] as Map<String, dynamic>;
          final browseId = _extractPlaylistBrowseId(item);
          if (browseId != null &&
              (browseId.startsWith('VL') ||
                  browseId.startsWith('PL') ||
                  browseId == 'LM' ||
                  browseId.startsWith('RDCLAK')) &&
              seen.add(browseId)) {
            final title = _runsText(item['title']);
            final subtitle = _runsText(item['subtitle']);
            final artUrl = _extractBestThumbnail(item['thumbnailRenderer']);
            if (title.isNotEmpty) {
              playlists.add(PlaylistModel(
                id: browseId,
                title: title,
                subtitle: subtitle.isEmpty ? 'YouTube Music' : subtitle,
                artUrl: artUrl,
                source: TrackSource.youtube,
              ));
            }
          }
        } else if (node.containsKey('musicResponsiveListItemRenderer')) {
          final item = node['musicResponsiveListItemRenderer'] as Map<String, dynamic>;
          final browseId = _extractPlaylistBrowseId(item);
          if (browseId != null &&
              (browseId.startsWith('VL') ||
                  browseId.startsWith('PL') ||
                  browseId == 'LM') &&
              seen.add(browseId)) {
            final flexCols = item['flexColumns'] as List<dynamic>? ?? [];
            final title = flexCols.isNotEmpty
                ? _runsText(flexCols[0]?['musicResponsiveListItemFlexColumnRenderer']?['text'])
                : '';
            final subtitle = flexCols.length > 1
                ? _runsText(flexCols[1]?['musicResponsiveListItemFlexColumnRenderer']?['text'])
                : 'YouTube Music';
            final artUrl = _extractBestThumbnail(item['thumbnail']);
            if (title.isNotEmpty) {
              playlists.add(PlaylistModel(
                id: browseId,
                title: title,
                subtitle: subtitle.isEmpty ? 'YouTube Music' : subtitle,
                artUrl: artUrl,
                source: TrackSource.youtube,
              ));
            }
          }
        }
      });
    }
    return playlists;
  }

  Future<List<Track>> fetchPlaylistTracks(String browseId) async {
    final data = await _browse(browseId);
    if (data == null) return [];
    return _parseBrowseTracks(data);
  }

  Future<Map<String, dynamic>?> _browse(String browseId) async {
    final uri =
        Uri.parse('https://music.youtube.com/youtubei/v1/browse?prettyPrint=false');
    final body = jsonEncode({
      'context': {'client': _webRemixClient},
      'browseId': browseId,
    });
    try {
      final res = await http
          .post(uri, headers: _headers(), body: body)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        _lastBrowseError = null;
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      _lastBrowseError = 'HTTP ${res.statusCode}';
    } catch (e) {
      _lastBrowseError = e.toString();
    }
    return null;
  }

  /// Word-by-word autocomplete suggestions from YouTube Music Innertube.
  Future<List<String>> getSearchSuggestions(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final uri = Uri.parse(
      'https://music.youtube.com/youtubei/v1/music/get_search_suggestions?prettyPrint=false',
    );
    try {
      final res = await http
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'context': {'client': _webRemixClient},
              'input': q,
            }),
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final suggestions = <String>[];
      _walkJson(data, (node) {
        if (node.containsKey('searchSuggestionRenderer')) {
          final text = _runsText(node['searchSuggestionRenderer']?['suggestion']);
          if (text.isNotEmpty && !suggestions.contains(text)) {
            suggestions.add(text);
          }
        }
      });
      return suggestions.take(8).toList();
    } catch (_) {
      return [];
    }
  }

  /// Dynamic search categories: time-of-day + current year/month/event + live YT Music moods & genres.
  Future<List<SearchCategory>> fetchDynamicCategories() async {
    final now = DateTime.now();
    final year = now.year;
    final hour = now.hour;
    final isWeekend = now.weekday == DateTime.friday ||
        now.weekday == DateTime.saturday ||
        now.weekday == DateTime.sunday;

    final timeCategory = hour < 11
        ? SearchCategory(
            title: 'Morning Energy',
            query: 'Morning Boost Hits $year',
            colorValue: 0xFFEA580C,
          )
        : hour < 17
            ? SearchCategory(
                title: 'Afternoon Focus',
                query: 'Focus Chill Beats $year',
                colorValue: 0xFF0284C7,
              )
            : hour < 22
                ? SearchCategory(
                    title: 'Evening Unwind',
                    query: 'Evening Chill Pop $year',
                    colorValue: 0xFF7C3AED,
                  )
                : SearchCategory(
                    title: 'Late Night',
                    query: 'Late Night Lo-Fi R&B $year',
                    colorValue: 0xFF312E81,
                  );

    final eventCategory = now.month == 12
        ? SearchCategory(
            title: 'Winter & Holiday $year',
            query: 'Top Winter Holiday Hits $year',
            colorValue: 0xFFBE123C,
          )
        : isWeekend
            ? SearchCategory(
                title: 'Weekend Party',
                query: 'Weekend Party Dance Hits $year',
                colorValue: 0xFFDB2777,
              )
            : SearchCategory(
                title: 'Top Hits $year',
                query: 'Top Hits $year',
                colorValue: 0xFF1D4ED8,
              );

    final dynamicList = <SearchCategory>[
      timeCategory,
      eventCategory,
      SearchCategory(
        title: 'Trending $year',
        query: 'Trending Music $year',
        colorValue: 0xFFE11D48,
      ),
      SearchCategory(
        title: 'New Releases',
        query: 'New Music $year',
        colorValue: 0xFF059669,
      ),
    ];

    // Fetch live Moods & Genres from YouTube Music
    final data = await _browse('FEmusic_moods_and_genres');
    if (data != null) {
      const paletteColors = [
        0xFF9333EA,
        0xFF2563EB,
        0xFFD97706,
        0xFFDC2626,
        0xFF0D9488,
        0xFF4F46E5,
        0xFFBE185D,
        0xFF65A30D,
      ];
      var colorIdx = 0;
      final seenTitles = dynamicList.map((c) => c.title.toLowerCase()).toSet();

      _walkJson(data, (node) {
        if (node.containsKey('musicNavigationButtonRenderer')) {
          final btn = node['musicNavigationButtonRenderer'] as Map<String, dynamic>;
          final title = _runsText(btn['buttonText']);
          final browseId = btn['clickCommand']?['browseEndpoint']?['browseId'] as String?;
          final params = btn['clickCommand']?['browseEndpoint']?['params'] as String?;
          if (title.isNotEmpty && seenTitles.add(title.toLowerCase())) {
            dynamicList.add(SearchCategory(
              title: title,
              query: '$title Hits $year',
              browseId: browseId,
              params: params,
              colorValue: paletteColors[colorIdx++ % paletteColors.length],
            ));
          }
        }
      });
    }

    return dynamicList.take(12).toList();
  }

  /// Fast-path Innertube ANDROID_VR (~400ms) + cache + YoutubeExplode fallback.
  Future<List<StreamCandidate>> resolveStreamCandidates(
    String videoId, {
    StreamQuality quality = StreamQuality.high,
  }) async {
    final cached = _streamCache[videoId];
    if (cached != null && cached.isFresh && cached.candidates.isNotEmpty) {
      return cached.candidates;
    }

    final candidates = <StreamCandidate>[];
    final seenUrls = <String>{};

    void addCandidate(
      String? url,
      Map<String, String> headers, {
      String mimeType = 'audio/mp4',
      int? contentLength,
    }) {
      if (url != null && url.isNotEmpty && seenUrls.add(url)) {
        candidates.add((
          url: url,
          headers: headers,
          mimeType: mimeType,
          contentLength: contentLength,
        ));
      }
    }

    const androidHeaders = {
      'User-Agent': 'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 14)',
      'Referer': 'https://www.youtube.com/',
    };
    const iosHeaders = {
      'User-Agent': 'com.google.ios.youtube/19.29.1 (iPhone16,2; U; CPU iOS 17_5_1 like Mac OS X)',
      'Referer': 'https://www.youtube.com/',
    };

    // 1. Fast-path: race ANDROID_VR and IOS Innertube player endpoints
    final fastResults = await Future.wait([
      _tryPlayerClientList(videoId, _androidVrClient, quality: quality),
      _tryPlayerClientList(videoId, _iosClient, quality: quality),
    ]);
    for (final item in fastResults[0]) {
      addCandidate(item.url, androidHeaders,
          mimeType: item.mimeType, contentLength: item.contentLength);
    }
    for (final item in fastResults[1]) {
      addCandidate(item.url, iosHeaders,
          mimeType: item.mimeType, contentLength: item.contentLength);
    }

    if (candidates.isNotEmpty) {
      _streamCache[videoId] = CachedStream(candidates);
      return candidates;
    }

    // 2. Fallback: YoutubeExplode default clients (handles bot-check & ciphered tracks)
    try {
      final manifest = await _yt.videos.streamsClient
          .getManifest(videoId)
          .timeout(const Duration(seconds: 12));

      final audio = manifest.audioOnly.toList();
      audio.sort((a, b) {
        final aMp4 = a.container.name.toLowerCase() == 'mp4' ? 1 : 0;
        final bMp4 = b.container.name.toLowerCase() == 'mp4' ? 1 : 0;
        if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
        if (quality == StreamQuality.low) {
          return a.bitrate.compareTo(b.bitrate);
        }
        return b.bitrate.compareTo(a.bitrate);
      });

      if (quality == StreamQuality.normal && audio.length > 1) {
        final mid = audio[audio.length ~/ 2];
        addCandidate(
          mid.url.toString(),
          const {},
          mimeType: mid.container.name == 'mp4' ? 'audio/mp4' : 'audio/webm',
          contentLength: mid.size.totalBytes,
        );
      }
      for (final s in audio) {
        addCandidate(
          s.url.toString(),
          const {},
          mimeType: s.container.name == 'mp4' ? 'audio/mp4' : 'audio/webm',
          contentLength: s.size.totalBytes,
        );
      }
      for (final m in manifest.muxed) {
        addCandidate(
          m.url.toString(),
          const {},
          mimeType: 'video/mp4',
          contentLength: m.size.totalBytes,
        );
      }
    } catch (_) {}

    if (candidates.isNotEmpty) {
      _streamCache[videoId] = CachedStream(candidates);
    }
    return candidates;
  }

  void prefetchStream(String videoId, {StreamQuality quality = StreamQuality.high}) {
    if (_streamCache[videoId]?.isFresh == true) return;
    resolveStreamCandidates(videoId, quality: quality);
  }

  Future<String?> resolveStreamUrl(String videoId) async {
    final list = await resolveStreamCandidates(videoId);
    return list.isNotEmpty ? list.first.url : null;
  }

  Future<List<({String url, String mimeType, int? contentLength})>> _tryPlayerClientList(
    String videoId,
    Map<String, dynamic> client, {
    StreamQuality quality = StreamQuality.high,
  }) async {
    final uri = Uri.parse(
      'https://music.youtube.com/youtubei/v1/player?prettyPrint=false',
    );
    final body = jsonEncode({
      'context': {'client': client},
      'videoId': videoId,
      'contentCheckOk': true,
      'racyCheckOk': true,
    });

    try {
      final res = await http
          .post(uri, headers: _headers(android: true), body: body)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final streamingData = data['streamingData'] as Map<String, dynamic>?;
      if (streamingData == null) return const [];

      final urls = <({String url, String mimeType, int? contentLength})>[];
      final adaptive = (streamingData['adaptiveFormats'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((f) {
            final mime = (f['mimeType'] as String? ?? '').toLowerCase();
            return mime.startsWith('audio/') && f['url'] != null;
          })
          .toList();

      adaptive.sort((a, b) {
        final aMp4 = (a['mimeType'] as String? ?? '').contains('mp4') ? 1 : 0;
        final bMp4 = (b['mimeType'] as String? ?? '').contains('mp4') ? 1 : 0;
        if (aMp4 != bMp4) return bMp4.compareTo(aMp4);
        final ba = (a['bitrate'] as num? ?? 0).toInt();
        final bb = (b['bitrate'] as num? ?? 0).toInt();
        return quality == StreamQuality.low ? ba.compareTo(bb) : bb.compareTo(ba);
      });

      for (final f in adaptive) {
        final u = f['url'] as String?;
        final rawMime = (f['mimeType'] as String? ?? 'audio/mp4').split(';').first.trim();
        final len = int.tryParse(f['contentLength']?.toString() ?? '');
        if (u != null) urls.add((url: u, mimeType: rawMime, contentLength: len));
      }
      final formats = (streamingData['formats'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((f) => f['url'] != null)
          .toList();
      for (final f in formats) {
        final u = f['url'] as String?;
        final rawMime = (f['mimeType'] as String? ?? 'video/mp4').split(';').first.trim();
        final len = int.tryParse(f['contentLength']?.toString() ?? '');
        if (u != null) urls.add((url: u, mimeType: rawMime, contentLength: len));
      }
      return urls;
    } catch (_) {
      return const [];
    }
  }

  List<Track> _parseBrowseTracks(Map<String, dynamic> root) {
    final results = <Track>[];
    _walkJson(root, (node) {
      if (node.containsKey('musicResponsiveListItemRenderer')) {
        final track = _extractResponsiveItem(
          node['musicResponsiveListItemRenderer'] as Map<String, dynamic>,
        );
        if (track != null) results.add(track);
      } else if (node.containsKey('musicTwoRowItemRenderer')) {
        final track = _extractTwoRowItem(
          node['musicTwoRowItemRenderer'] as Map<String, dynamic>,
        );
        if (track != null) results.add(track);
      }
    });
    return _dedupe(results);
  }

  Track? _extractResponsiveItem(Map<String, dynamic> item) {
    final videoId = _findFirstVideoId(item);
    if (videoId == null || videoId.isEmpty) return null;

    final flexCols = item['flexColumns'] as List<dynamic>? ?? [];
    String title = '';
    String artist = 'YouTube Music';
    String album = '';
    Duration duration = Duration.zero;

    if (flexCols.isNotEmpty) {
      title = _runsText(
        flexCols[0]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
      );
    }
    if (flexCols.length > 1) {
      final metaRuns = _runsList(
        flexCols[1]?['musicResponsiveListItemFlexColumnRenderer']?['text'],
      );
      final parts = metaRuns
          .where((s) => s.trim().isNotEmpty && s.trim() != '•')
          .toList();
      if (parts.isNotEmpty) {
        final cleaned = parts
            .where((p) => p != 'Song' && p != 'Video' && p != 'Single')
            .toList();
        if (cleaned.isNotEmpty) {
          artist = cleaned.first;
        }
        for (final p in cleaned.skip(1)) {
          final parsedDur = _tryParseDuration(p);
          if (parsedDur != null) {
            duration = parsedDur;
          } else if (album.isEmpty && !p.contains('plays') && !p.contains('views')) {
            album = p;
          }
        }
      }
    }

    if (title.isEmpty) return null;
    final artUrl = _extractBestThumbnail(item['thumbnail']);

    return Track(
      id: 'yt:$videoId',
      videoId: videoId,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artUrl: artUrl,
      source: TrackSource.youtube,
    );
  }

  Track? _extractTwoRowItem(Map<String, dynamic> item) {
    final videoId =
        item['navigationEndpoint']?['watchEndpoint']?['videoId'] as String?;
    if (videoId == null || videoId.isEmpty) return null;

    final title = _runsText(item['title']);
    if (title.isEmpty) return null;
    final subtitle = _runsText(item['subtitle']);
    final artist = subtitle.split('•').first.trim();
    final artUrl = _extractBestThumbnail(item['thumbnailRenderer']);

    return Track(
      id: 'yt:$videoId',
      videoId: videoId,
      title: title,
      artist: artist.isEmpty ? 'YouTube Music' : artist,
      artUrl: artUrl,
      source: TrackSource.youtube,
    );
  }

  String? _findFirstVideoId(Map<String, dynamic> item) {
    final overlayId = item['overlay']?['musicItemThumbnailOverlayRenderer']
            ?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint']
        ?['watchEndpoint']?['videoId'] as String?;
    if (overlayId != null && overlayId.isNotEmpty) return overlayId;

    final watchId =
        item['navigationEndpoint']?['watchEndpoint']?['videoId'] as String?;
    if (watchId != null && watchId.isNotEmpty) return watchId;

    String? found;
    _walkJson(item, (node) {
      if (found == null && node['videoId'] is String) {
        found = node['videoId'] as String;
      }
    });
    return found;
  }

  String? _extractBestThumbnail(dynamic thumbNode) {
    if (thumbNode == null) return null;
    List<dynamic>? thumbs;
    if (thumbNode is Map<String, dynamic>) {
      thumbs = thumbNode['musicThumbnailRenderer']?['thumbnail']?['thumbnails']
          as List<dynamic>?;
      thumbs ??= thumbNode['thumbnail']?['thumbnails'] as List<dynamic>?;
    }
    if (thumbs == null || thumbs.isEmpty) return null;
    final last = thumbs.last as Map<String, dynamic>;
    var url = last['url'] as String?;
    if (url != null && url.contains('=w')) {
      url = url.replaceAll(RegExp(r'=w\d+-h\d+.*'), '=w544-h544-l90-rj');
    }
    return url;
  }

  String _runsText(dynamic node) => _runsList(node).join();

  List<String> _runsList(dynamic node) {
    if (node is! Map<String, dynamic>) return const [];
    final runs = node['runs'] as List<dynamic>? ?? [];
    return runs
        .whereType<Map<String, dynamic>>()
        .map((r) => r['text'] as String? ?? '')
        .toList();
  }

  Duration? _tryParseDuration(String text) {
    final match = RegExp(r'^(\d+):(\d{2})(?::(\d{2}))?$').firstMatch(text.trim());
    if (match == null) return null;
    if (match.group(3) != null) {
      return Duration(
        hours: int.parse(match.group(1)!),
        minutes: int.parse(match.group(2)!),
        seconds: int.parse(match.group(3)!),
      );
    }
    return Duration(
      minutes: int.parse(match.group(1)!),
      seconds: int.parse(match.group(2)!),
    );
  }

  void _walkJson(dynamic node, void Function(Map<String, dynamic>) visitor) {
    if (node is Map<String, dynamic>) {
      visitor(node);
      for (final value in node.values) {
        _walkJson(value, visitor);
      }
    } else if (node is List<dynamic>) {
      for (final item in node) {
        _walkJson(item, visitor);
      }
    }
  }

  List<Track> _dedupe(List<Track> tracks) {
    final seen = <String>{};
    return tracks.where((t) => seen.add(t.id)).toList();
  }

  void dispose() {
    _yt.close();
  }
}
