import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import 'youtube_music_service.dart';

class ImportedPlaylistResult {
  final String title;
  final String? artUrl;
  final List<Track> tracks;
  final String platform;

  const ImportedPlaylistResult({
    required this.title,
    this.artUrl,
    required this.tracks,
    required this.platform,
  });
}

class PlaylistImportService {
  final YouTubeMusicService ytMusic;

  PlaylistImportService(this.ytMusic);

  static const _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  Future<ImportedPlaylistResult> importFromUrl(String rawUrl) async {
    final url = rawUrl.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      throw Exception('Please enter a valid playlist or album link.');
    }

    final host = uri.host.toLowerCase();
    if (host.contains('spotify.com')) {
      return _importSpotify(uri);
    }
    if (host.contains('deezer.com') || host.contains('dzr.page.link')) {
      return _importDeezer(uri);
    }
    if (host.contains('music.apple.com')) {
      return _importAppleMusic(uri);
    }
    if (host.contains('tidal.com')) {
      return _importTidal(uri);
    }
    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return _importYouTube(uri);
    }
    throw Exception('Unsupported link. Use Spotify, Apple Music, Deezer, Tidal, or YouTube.');
  }

  Future<ImportedPlaylistResult> _importYouTube(Uri uri) async {
    final listId = uri.queryParameters['list'];
    if (listId == null || listId.isEmpty) {
      throw Exception('No playlist ID found in YouTube URL.');
    }
    final browseId = listId.startsWith('VL') ? listId : 'VL$listId';
    final tracks = await ytMusic.fetchPlaylistTracks(browseId);
    if (tracks.isEmpty) {
      throw Exception('Could not load tracks from that YouTube playlist.');
    }
    return ImportedPlaylistResult(
      title: 'YouTube Import',
      artUrl: tracks.first.artUrl,
      tracks: tracks,
      platform: 'YouTube Music',
    );
  }

  Future<ImportedPlaylistResult> _importDeezer(Uri uri) async {
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String? kind;
    String? id;
    for (var i = 0; i < segs.length - 1; i++) {
      if (segs[i] == 'playlist' || segs[i] == 'album' || segs[i] == 'track') {
        kind = segs[i];
        id = segs[i + 1];
        break;
      }
    }
    if (kind == null || id == null) {
      throw Exception('Could not find Deezer playlist/album ID in link.');
    }
    final apiRes = await http
        .get(Uri.parse('https://api.deezer.com/$kind/$id'))
        .timeout(const Duration(seconds: 12));
    if (apiRes.statusCode != 200) {
      throw Exception('Deezer returned HTTP ${apiRes.statusCode}.');
    }
    final data = jsonDecode(apiRes.body) as Map<String, dynamic>;
    final title = (data['title'] as String?) ?? 'Deezer Import';
    final artUrl = (data['picture_xl'] ?? data['cover_xl'] ?? data['picture_medium']) as String?;

    final queries = <({String title, String artist, String? art})>[];
    if (kind == 'track') {
      final artist = (data['artist']?['name'] as String?) ?? '';
      queries.add((title: title, artist: artist, art: artUrl));
    } else {
      final rawTracks = (data['tracks']?['data'] as List<dynamic>?) ?? [];
      for (final item in rawTracks.whereType<Map<String, dynamic>>()) {
        final tTitle = item['title'] as String? ?? '';
        final tArtist = item['artist']?['name'] as String? ?? '';
        if (tTitle.isNotEmpty) {
          queries.add((title: tTitle, artist: tArtist, art: artUrl));
        }
      }
    }
    if (queries.isEmpty) {
      throw Exception('No tracks found in this Deezer $kind.');
    }
    final resolved = await _resolveQueriesOnYt(queries);
    return ImportedPlaylistResult(
      title: title,
      artUrl: artUrl ?? resolved.firstOrNull?.artUrl,
      tracks: resolved,
      platform: 'Deezer',
    );
  }

  Future<ImportedPlaylistResult> _importSpotify(Uri uri) async {
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String kind = 'playlist';
    String? id;
    for (var i = 0; i < segs.length - 1; i++) {
      if (segs[i] == 'playlist' || segs[i] == 'album' || segs[i] == 'track') {
        kind = segs[i];
        id = segs[i + 1];
        break;
      }
    }
    if (id == null) {
      throw Exception('Could not find Spotify playlist/album/track ID.');
    }
    final embedUri = Uri.parse('https://open.spotify.com/embed/$kind/$id');
    final res = await http
        .get(embedUri, headers: {'User-Agent': _ua})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('Spotify returned HTTP ${res.statusCode}.');
    }

    final match = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true,
    ).firstMatch(res.body);
    if (match == null) {
      throw Exception('Could not parse Spotify playlist data.');
    }

    final nextData = jsonDecode(match.group(1)!) as Map<String, dynamic>;
    final entity = nextData['props']?['pageProps']?['state']?['data']?['entity']
        as Map<String, dynamic>?;
    if (entity == null) {
      throw Exception('Spotify playlist is private or unavailable.');
    }

    final title = (entity['name'] ?? entity['title'] ?? 'Spotify Import').toString();
    String? artUrl;
    final images = entity['coverArt']?['sources'] as List<dynamic>?;
    if (images != null && images.isNotEmpty) {
      artUrl = (images.first as Map<String, dynamic>)['url'] as String?;
    }

    final queries = <({String title, String artist, String? art})>[];
    final trackList = entity['trackList'] as List<dynamic>?;
    if (trackList != null) {
      for (final item in trackList.whereType<Map<String, dynamic>>()) {
        final tTitle = (item['title'] ?? '').toString();
        final tArtist = (item['subtitle'] ?? '').toString();
        if (tTitle.isNotEmpty) {
          queries.add((title: tTitle, artist: tArtist, art: artUrl));
        }
      }
    } else if (kind == 'track') {
      final artists = (entity['artists'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((a) => a['name']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .join(', ');
      queries.add((title: title, artist: artists, art: artUrl));
    }

    if (queries.isEmpty) {
      throw Exception('No tracks found in this Spotify link.');
    }
    final resolved = await _resolveQueriesOnYt(queries);
    return ImportedPlaylistResult(
      title: title,
      artUrl: artUrl ?? resolved.firstOrNull?.artUrl,
      tracks: resolved,
      platform: 'Spotify',
    );
  }

  Future<ImportedPlaylistResult> _importAppleMusic(Uri uri) async {
    return _importFromWebMetadata(uri, platform: 'Apple Music');
  }

  Future<ImportedPlaylistResult> _importTidal(Uri uri) async {
    return _importFromWebMetadata(uri, platform: 'Tidal');
  }

  Future<ImportedPlaylistResult> _importFromWebMetadata(
    Uri uri, {
    required String platform,
  }) async {
    final res = await http
        .get(uri, headers: {'User-Agent': _ua})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('$platform returned HTTP ${res.statusCode}.');
    }
    final html = res.body;

    String title = '$platform Import';
    final ogTitle = RegExp(
      r'<meta[^>]+property="og:title"[^>]+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (ogTitle != null) {
      title = _unescapeHtml(ogTitle.group(1)!);
    }

    String? artUrl;
    final ogImg = RegExp(
      r'<meta[^>]+property="og:image"[^>]+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (ogImg != null) {
      artUrl = ogImg.group(1);
    }

    final queries = <({String title, String artist, String? art})>[];
    final ldMatches = RegExp(
      r'<script[^>]+type="application/ld\+json"[^>]*>(.*?)</script>',
      dotAll: true,
      caseSensitive: false,
    ).allMatches(html);

    for (final m in ldMatches) {
      try {
        final decoded = jsonDecode(m.group(1)!);
        _extractSchemaTracks(decoded, queries, artUrl);
      } catch (_) {}
    }

    if (queries.isEmpty) {
      final songMatches = RegExp(
        r'<meta[^>]+name="music:song"[^>]+content="([^"]+)"',
        caseSensitive: false,
      ).allMatches(html);
      for (final sm in songMatches) {
        final slug = Uri.tryParse(sm.group(1)!)?.pathSegments.lastOrNull ?? '';
        if (slug.isNotEmpty) {
          queries.add((title: slug.replaceAll('-', ' '), artist: '', art: artUrl));
        }
      }
    }

    if (queries.isEmpty && title.isNotEmpty) {
      queries.add((title: title, artist: '', art: artUrl));
    }

    final resolved = await _resolveQueriesOnYt(queries);
    if (resolved.isEmpty) {
      throw Exception('Could not extract playable tracks from $platform link.');
    }
    return ImportedPlaylistResult(
      title: title,
      artUrl: artUrl ?? resolved.firstOrNull?.artUrl,
      tracks: resolved,
      platform: platform,
    );
  }

  void _extractSchemaTracks(
    dynamic node,
    List<({String title, String artist, String? art})> out,
    String? fallbackArt,
  ) {
    if (node is Map<String, dynamic>) {
      final type = (node['@type'] ?? '').toString();
      if (type == 'MusicRecording' && node['name'] is String) {
        final tTitle = node['name'] as String;
        String artist = '';
        final by = node['byArtist'];
        if (by is Map<String, dynamic>) {
          artist = (by['name'] ?? '').toString();
        } else if (by is List && by.isNotEmpty && by.first is Map<String, dynamic>) {
          artist = ((by.first as Map<String, dynamic>)['name'] ?? '').toString();
        }
        out.add((title: tTitle, artist: artist, art: fallbackArt));
      }
      for (final v in node.values) {
        _extractSchemaTracks(v, out, fallbackArt);
      }
    } else if (node is List) {
      for (final item in node) {
        _extractSchemaTracks(item, out, fallbackArt);
      }
    }
  }

  Future<List<Track>> _resolveQueriesOnYt(
    List<({String title, String artist, String? art})> queries,
  ) async {
    final resolved = <Track>[];
    final limited = queries.take(30).toList();
    const batchSize = 5;
    for (var i = 0; i < limited.length; i += batchSize) {
      final batch = limited.skip(i).take(batchSize).toList();
      final results = await Future.wait(
        batch.map((q) async {
          final queryStr = q.artist.isEmpty ? q.title : '${q.title} ${q.artist}';
          final hits = await ytMusic.searchSongs(queryStr);
          return hits.firstOrNull;
        }),
      );
      for (final hit in results) {
        if (hit != null && !resolved.any((t) => t.id == hit.id)) {
          resolved.add(hit);
        }
      }
    }
    return resolved;
  }

  String _unescapeHtml(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}
