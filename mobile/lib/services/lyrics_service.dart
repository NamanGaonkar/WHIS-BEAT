import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';

class LyricsResult {
  final List<LyricLine> synced;
  final String? plain;

  const LyricsResult({this.synced = const [], this.plain});

  bool get isEmpty => synced.isEmpty && (plain == null || plain!.isEmpty);
}

class LyricsService {
  final Map<String, LyricsResult> _cache = {};

  Future<LyricsResult> fetchLyrics(Track track) async {
    if (_cache.containsKey(track.id)) {
      return _cache[track.id]!;
    }

    try {
      final queryParams = <String, String>{
        'track_name': _cleanTitle(track.title),
        'artist_name': track.artist,
      };
      if (track.album.isNotEmpty) {
        queryParams['album_name'] = track.album;
      }
      if (track.duration.inSeconds > 0) {
        queryParams['duration'] = track.duration.inSeconds.toString();
      }

      final uri = Uri.https('lrclib.net', '/api/get', queryParams);
      final res = await http.get(uri, headers: {
        'User-Agent': 'WHIS BEATS Mobile/1.0 (https://github.com/NamanGaonkar/WHIS-BEAT)',
      }).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final result = _parsePayload(data);
        if (!result.isEmpty) {
          _cache[track.id] = result;
          return result;
        }
      }

      // Fallback search endpoint
      final searchUri = Uri.https('lrclib.net', '/api/search', {
        'q': '${_cleanTitle(track.title)} ${track.artist}',
      });
      final searchRes = await http.get(searchUri, headers: {
        'User-Agent': 'WHIS BEATS Mobile/1.0',
      }).timeout(const Duration(seconds: 10));
      if (searchRes.statusCode == 200) {
        final list = jsonDecode(searchRes.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final result = _parsePayload(list.first as Map<String, dynamic>);
          _cache[track.id] = result;
          return result;
        }
      }
    } catch (_) {}

    return const LyricsResult();
  }

  LyricsResult _parsePayload(Map<String, dynamic> data) {
    final syncedRaw = data['syncedLyrics'] as String?;
    final plain = data['plainLyrics'] as String?;
    final synced = syncedRaw != null && syncedRaw.trim().isNotEmpty
        ? _parseLrc(syncedRaw)
        : <LyricLine>[];
    return LyricsResult(synced: synced, plain: plain);
  }

  List<LyricLine> _parseLrc(String raw) {
    final lines = <LyricLine>[];
    final tagRegex = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]');

    for (final line in raw.split('\n')) {
      final matches = tagRegex.allMatches(line).toList();
      if (matches.isEmpty) continue;
      final text = line.replaceAll(tagRegex, '').trim();
      for (final m in matches) {
        final mins = int.parse(m.group(1)!);
        final secs = int.parse(m.group(2)!);
        final fracStr = (m.group(3) ?? '0').padRight(3, '0');
        final millis = int.parse(fracStr.substring(0, 3));
        lines.add(
          LyricLine(
            time: Duration(minutes: mins, seconds: secs, milliseconds: millis),
            text: text.isEmpty ? '♪' : text,
          ),
        );
      }
    }

    lines.sort((a, b) => a.time.compareTo(b.time));
    return lines;
  }

  String _cleanTitle(String title) {
    return title
        .replaceAll(RegExp(r'\s*\((?:Official|Lyric|Audio|Video).*?\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\[(?:Official|Lyric|Audio|Video).*?\]', caseSensitive: false), '')
        .trim();
  }
}
