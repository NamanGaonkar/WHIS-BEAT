import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';

class SubsonicService {
  String serverUrl = '';
  String username = '';
  String password = '';

  bool get isConfigured =>
      serverUrl.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      password.isNotEmpty;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    serverUrl = prefs.getString('whis_subsonic_url') ?? '';
    username = prefs.getString('whis_subsonic_user') ?? '';
    password = prefs.getString('whis_subsonic_pass') ?? '';
  }

  Future<void> save(String url, String user, String pass) async {
    serverUrl = url.trim().replaceAll(RegExp(r'/$'), '');
    username = user.trim();
    password = pass;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('whis_subsonic_url', serverUrl);
    await prefs.setString('whis_subsonic_user', username);
    await prefs.setString('whis_subsonic_pass', password);
  }

  Map<String, String> _authParams() {
    final salt = List.generate(8, (_) => Random().nextInt(36).toRadixString(36)).join();
    final token = md5.convert(utf8.encode('$password$salt')).toString();
    return {
      'u': username,
      't': token,
      's': salt,
      'v': '1.16.1',
      'c': 'whis-beats-mobile',
      'f': 'json',
    };
  }

  Uri _buildUri(String endpoint, [Map<String, String>? extra]) {
    final base = Uri.parse('$serverUrl/rest/$endpoint');
    final params = <String, String>{..._authParams(), ...?extra};
    return base.replace(queryParameters: params);
  }

  Future<bool> ping() async {
    if (!isConfigured) return false;
    try {
      final res = await http.get(_buildUri('ping')).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return data['subsonic-response']?['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<List<Track>> searchSongs(String query) async {
    if (!isConfigured || query.trim().isEmpty) return [];
    try {
      final res = await http
          .get(_buildUri('search3', {'query': query, 'songCount': '30'}))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final songs = data['subsonic-response']?['searchResult3']?['song']
              as List<dynamic>? ??
          [];
      return songs
          .whereType<Map<String, dynamic>>()
          .map(_mapSong)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Track>> getRandomSongs({int size = 25}) async {
    if (!isConfigured) return [];
    try {
      final res = await http
          .get(_buildUri('getRandomSongs', {'size': '$size'}))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final songs =
          data['subsonic-response']?['randomSongs']?['song'] as List<dynamic>? ??
              [];
      return songs
          .whereType<Map<String, dynamic>>()
          .map(_mapSong)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Track _mapSong(Map<String, dynamic> song) {
    final id = song['id'].toString();
    final coverId = song['coverArt']?.toString();
    final durSec = (song['duration'] as num? ?? 0).toInt();

    return Track(
      id: 'sub:$id',
      title: song['title'] as String? ?? 'Unknown',
      artist: song['artist'] as String? ?? 'Unknown Artist',
      album: song['album'] as String? ?? '',
      duration: Duration(seconds: durSec),
      artUrl: coverId != null
          ? _buildUri('getCoverArt', {'id': coverId, 'size': '512'}).toString()
          : null,
      audioUrl: _buildUri('stream', {'id': id}).toString(),
      source: TrackSource.subsonic,
    );
  }
}
