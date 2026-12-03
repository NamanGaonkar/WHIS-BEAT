import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';

class ScrobbleService {
  String listenBrainzToken = '';
  bool enabled = true;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    listenBrainzToken = prefs.getString('whis_lb_token') ?? '';
    enabled = prefs.getBool('whis_scrobble_enabled') ?? true;
  }

  Future<void> save({required String token, required bool isEnabled}) async {
    listenBrainzToken = token.trim();
    enabled = isEnabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('whis_lb_token', listenBrainzToken);
    await prefs.setBool('whis_scrobble_enabled', enabled);
  }

  Future<void> scrobbleNowPlaying(Track track) async {
    if (!enabled || listenBrainzToken.isEmpty) return;
    await _submitListenBrainz(track, listenType: 'playing_now');
  }

  Future<void> scrobbleCompleted(Track track) async {
    if (!enabled || listenBrainzToken.isEmpty) return;
    await _submitListenBrainz(track, listenType: 'single');
  }

  Future<void> _submitListenBrainz(
    Track track, {
    required String listenType,
  }) async {
    final payload = <String, dynamic>{
      'listen_type': listenType,
      'payload': [
        {
          if (listenType == 'single')
            'listened_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          'track_metadata': {
            'artist_name': track.artist,
            'track_name': track.title,
            if (track.album.isNotEmpty) 'release_name': track.album,
            'additional_info': {
              'media_player': 'WHIS BEATS Mobile',
            },
          },
        }
      ],
    };

    try {
      await http
          .post(
            Uri.parse('https://api.listenbrainz.org/1/submit-listens'),
            headers: {
              'Authorization': 'Token $listenBrainzToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }
}
