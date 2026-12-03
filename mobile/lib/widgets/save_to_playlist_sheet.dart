import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import 'artwork_image.dart';

/// Opens the "Save to Playlist" popup when tapping `+` or `✓` on a song.
void showSaveToPlaylistSheet(
  BuildContext context, {
  required WhisAppState appState,
  required Track track,
  String? currentPlaylistId,
}) {
  final p = appState.themeController.palette;
  final newPlCtrl = TextEditingController();

  showModalBottomSheet(
    context: context,
    backgroundColor: p.popover,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: appState,
        builder: (_, _) {
          final isLiked = appState.isLiked(track);
          final customPls = appState.customPlaylists;

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ArtworkImage(url: track.artUrl, size: 44, radius: 8, palette: p),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: p.foreground,
                            ),
                          ),
                          Text(
                            'Add or remove from playlists',
                            style: TextStyle(fontSize: 12, color: p.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: newPlCtrl,
                        decoration: InputDecoration(
                          hintText: 'New playlist name...',
                          filled: true,
                          fillColor: p.surface,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: p.border),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      onPressed: () {
                        if (newPlCtrl.text.trim().isNotEmpty) {
                          appState.createPlaylist(newPlCtrl.text, initialTrack: track);
                          newPlCtrl.clear();
                        }
                      },
                      child: const Text('Create', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(color: p.border, height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [p.accent, const Color(0xFF6366F1)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 20),
                  ),
                  title: const Text('Liked Songs',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${appState.likedTracks.length} songs'),
                  trailing: Icon(
                    isLiked ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                    color: isLiked ? p.accent : p.mutedForeground,
                  ),
                  onTap: () {
                    if (isLiked) {
                      _confirmSmartRemove(
                        context,
                        appState: appState,
                        track: track,
                        targetLabel: 'Liked Songs',
                        onRemoveSingle: () => appState.toggleLike(track),
                      );
                    } else {
                      appState.toggleLike(track);
                    }
                  },
                ),
                for (final pl in customPls)
                  Builder(
                    builder: (_) {
                      final inPl = pl.tracks.any((t) => t.id == track.id);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.border),
                          ),
                          child: Icon(Icons.queue_music_rounded, color: p.foreground),
                        ),
                        title: Text(pl.title,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${pl.tracks.length} songs'),
                        trailing: Icon(
                          inPl
                              ? Icons.check_circle_rounded
                              : Icons.add_circle_outline_rounded,
                          color: inPl ? p.accent : p.mutedForeground,
                        ),
                        onTap: () {
                          if (inPl) {
                            _confirmSmartRemove(
                              context,
                              appState: appState,
                              track: track,
                              targetLabel: pl.title,
                              onRemoveSingle: () =>
                                  appState.removeTrackFromPlaylist(pl.id, track),
                            );
                          } else {
                            appState.addTrackToPlaylist(pl.id, track);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Smart removal prompt: if the track is also in other playlists or Liked Songs,
/// offers to remove from just this playlist OR from all playlists & Liked Songs.
Future<void> confirmSmartRemoveFromPlaylist(
  BuildContext context, {
  required WhisAppState appState,
  required Track track,
  required String currentPlaylistId,
  required String currentPlaylistTitle,
}) async {
  await _confirmSmartRemove(
    context,
    appState: appState,
    track: track,
    targetLabel: currentPlaylistTitle,
    onRemoveSingle: () => appState.removeTrackFromPlaylist(currentPlaylistId, track),
  );
}

Future<void> _confirmSmartRemove(
  BuildContext context, {
  required WhisAppState appState,
  required Track track,
  required String targetLabel,
  required Future<void> Function() onRemoveSingle,
}) async {
  final p = appState.themeController.palette;
  final inLiked = appState.isLiked(track);
  final otherPls = appState.customPlaylists
      .where((pl) => pl.tracks.any((t) => t.id == track.id))
      .map((pl) => pl.title)
      .toList();

  final allPlaces = <String>[
    if (inLiked) 'Liked Songs',
    ...otherPls,
  ];
  final others = allPlaces.where((name) => name != targetLabel).toList();

  if (others.isEmpty) {
    await onRemoveSingle();
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.popover,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
      title: const Text('Remove song?', style: TextStyle(fontWeight: FontWeight.w700)),
      content: Text(
        '"${track.title}" is also saved in ${others.join(', ')}.\n\n'
        'Do you want to remove it only from "$targetLabel" or from all playlists?',
        style: TextStyle(color: p.mutedForeground, fontSize: 13.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () async {
            Navigator.pop(ctx);
            await onRemoveSingle();
          },
          child: Text('Only $targetLabel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: p.danger),
          onPressed: () async {
            Navigator.pop(ctx);
            if (appState.isLiked(track)) {
              await appState.toggleLike(track);
            }
            for (final pl in appState.customPlaylists) {
              if (pl.tracks.any((t) => t.id == track.id)) {
                await appState.removeTrackFromPlaylist(pl.id, track);
              }
            }
          },
          child: const Text('Remove from all', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}
