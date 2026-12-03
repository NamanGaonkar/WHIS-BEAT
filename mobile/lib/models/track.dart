import 'package:flutter/foundation.dart';

enum TrackSource { local, youtube, subsonic }

enum PlaybackRepeatMode { off, all, one }

/// Matches desktop `crates/music/src/lib.rs` Quality enum
enum StreamQuality {
  hiRes,
  lossless,
  high,
  normal,
  low;

  String get label => switch (this) {
        StreamQuality.hiRes => 'Hi-Res',
        StreamQuality.lossless => 'Lossless',
        StreamQuality.high => 'High (320k / Best)',
        StreamQuality.normal => 'Normal (128k)',
        StreamQuality.low => 'Low (Data Saver)',
      };
}

@immutable
class Track {
  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final String? artUrl;
  final String? audioUrl;
  final String? localPath;
  final String? videoId;
  final TrackSource source;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.duration = Duration.zero,
    this.artUrl,
    this.audioUrl,
    this.localPath,
    this.videoId,
    required this.source,
  });

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    Duration? duration,
    String? artUrl,
    String? audioUrl,
    String? localPath,
    String? videoId,
    TrackSource? source,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      artUrl: artUrl ?? this.artUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      localPath: localPath ?? this.localPath,
      videoId: videoId ?? this.videoId,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'durationMs': duration.inMilliseconds,
        'artUrl': artUrl,
        'audioUrl': audioUrl,
        'localPath': localPath,
        'videoId': videoId,
        'source': source.name,
      };

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Unknown Title',
      artist: json['artist'] as String? ?? 'Unknown Artist',
      album: json['album'] as String? ?? '',
      duration: Duration(milliseconds: json['durationMs'] as int? ?? 0),
      artUrl: json['artUrl'] as String?,
      audioUrl: json['audioUrl'] as String?,
      localPath: json['localPath'] as String?,
      videoId: json['videoId'] as String?,
      source: TrackSource.values.firstWhere(
        (e) => e.name == json['source'],
        orElse: () => TrackSource.local,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Track && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

@immutable
class PlaylistModel {
  final String id;
  final String title;
  final String subtitle;
  final String? artUrl;
  final List<Track> tracks;
  final TrackSource source;

  const PlaylistModel({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.artUrl,
    this.tracks = const [],
    this.source = TrackSource.youtube,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'artUrl': artUrl,
        'tracks': tracks.map((t) => t.toJson()).toList(),
        'source': source.name,
      };

  factory PlaylistModel.fromJson(Map<String, dynamic> json) {
    return PlaylistModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Playlist',
      subtitle: json['subtitle'] as String? ?? '',
      artUrl: json['artUrl'] as String?,
      tracks: (json['tracks'] as List<dynamic>? ?? [])
          .map((e) => Track.fromJson(e as Map<String, dynamic>))
          .toList(),
      source: TrackSource.values.firstWhere(
        (e) => e.name == json['source'],
        orElse: () => TrackSource.local,
      ),
    );
  }
}

@immutable
class LyricLine {
  final Duration time;
  final String text;
  final String? romanized;

  const LyricLine({
    required this.time,
    required this.text,
    this.romanized,
  });
}
