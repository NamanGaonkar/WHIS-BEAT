import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/track.dart';

class LocalMusicService {
  static const _extensions = {
    '.mp3',
    '.flac',
    '.m4a',
    '.aac',
    '.wav',
    '.ogg',
    '.opus',
  };

  Future<bool> ensurePermission() async {
    if (await Permission.audio.isGranted) return true;
    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted) return true;

    if (await Permission.storage.isGranted) return true;
    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted;
  }

  Future<List<Track>> scanDeviceAudio({List<String> extraFolders = const []}) async {
    final granted = await ensurePermission();
    if (!granted) return [];

    final roots = [
      Directory('/storage/emulated/0/Music'),
      Directory('/storage/emulated/0/Download'),
      Directory('/storage/emulated/0/Audio'),
      Directory('/storage/emulated/0/Podcasts'),
      for (final f in extraFolders) Directory(f),
    ];

    final found = <Track>[];
    final seenPaths = <String>{};

    for (final dir in roots) {
      if (!await dir.exists()) continue;
      try {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final path = entity.path;
          if (!seenPaths.add(path)) continue;
          final dot = path.lastIndexOf('.');
          if (dot == -1) continue;
          final ext = path.substring(dot).toLowerCase();
          if (!_extensions.contains(ext)) continue;
          found.add(_trackFromFile(entity));
        }
      } catch (_) {}
    }

    found.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return found;
  }

  Future<String?> pickFolder() async {
    return FilePicker.platform.getDirectoryPath();
  }

  Future<List<Track>> pickAudioFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
    );
    if (result == null) return [];
    return result.files
        .where((f) => f.path != null)
        .map((f) => _trackFromFile(File(f.path!)))
        .toList();
  }

  Track _trackFromFile(File file) {
    final filename = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : file.path;
    final dot = filename.lastIndexOf('.');
    final base = dot != -1 ? filename.substring(0, dot) : filename;

    var artist = 'Local Audio';
    var title = base;
    if (base.contains(' - ')) {
      final parts = base.split(' - ');
      artist = parts.first.trim();
      title = parts.sublist(1).join(' - ').trim();
    }

    final parent = file.parent.uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final album = parent.isNotEmpty ? parent.last : 'Device Storage';

    return Track(
      id: 'local:${file.path}',
      title: title.isEmpty ? base : title,
      artist: artist.isEmpty ? 'Local Audio' : artist,
      album: album,
      localPath: file.path,
      source: TrackSource.local,
    );
  }
}
