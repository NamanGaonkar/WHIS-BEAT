import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import 'artwork_image.dart';
import 'save_to_playlist_sheet.dart';

class TrackTile extends StatelessWidget {
  final Track track;
  final WhisAppState appState;
  final VoidCallback onTap;
  final String? playlistId;
  final String? playlistTitle;

  const TrackTile({
    super.key,
    required this.track,
    required this.appState,
    required this.onTap,
    this.playlistId,
    this.playlistTitle,
  });

  @override
  Widget build(BuildContext context) {
    final p = appState.themeController.palette;
    final isCurrent = appState.currentTrack?.id == track.id;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isCurrent ? p.accent.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isCurrent
              ? Border.all(color: p.accent.withValues(alpha: 0.45), width: 0.8)
              : null,
        ),
        child: Row(
          children: [
            ArtworkImage(url: track.artUrl, size: 48, radius: 8, palette: p),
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
                      fontSize: 14,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent ? p.accent : p.foreground,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      _sourceBadge(p),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          track.album.isNotEmpty
                              ? '${track.artist} • ${track.album}'
                              : track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.mutedForeground),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (track.duration > Duration.zero)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  _fmt(track.duration),
                  style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                ),
              ),
            IconButton(
              icon: Icon(Icons.more_vert, size: 18, color: p.mutedForeground),
              onPressed: () => _showTrackMenu(context, p),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sourceBadge(WhisPalette p) {
    final label = switch (track.source) {
      TrackSource.youtube => 'YT',
      TrackSource.local => 'LOCAL',
      TrackSource.subsonic => 'SUB',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: p.muted,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: p.border, width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: p.mutedForeground,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  void _showTrackMenu(BuildContext context, WhisPalette p) {
    final liked = appState.isLiked(track);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.popover,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: ArtworkImage(url: track.artUrl, size: 42, palette: p),
              title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Divider(color: p.border, height: 1),
            ListTile(
              leading: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                color: liked ? Colors.redAccent : p.foreground,
              ),
              title: Text(liked ? 'Remove from Liked' : 'Add to Liked'),
              onTap: () {
                appState.toggleLike(track);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(Icons.queue_music, color: p.foreground),
              title: const Text('Add to Queue'),
              onTap: () {
                appState.addToQueue(track);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Added "${track.title}" to queue')),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.playlist_add, color: p.foreground),
              title: const Text('Add to Playlist'),
              onTap: () {
                Navigator.pop(ctx);
                showSaveToPlaylistSheet(context, appState: appState, track: track);
              },
            ),
            if (playlistId != null && playlistTitle != null)
              ListTile(
                leading: Icon(Icons.remove_circle_outline, color: p.danger),
                title: Text('Remove from $playlistTitle',
                    style: TextStyle(color: p.danger)),
                onTap: () {
                  Navigator.pop(ctx);
                  confirmSmartRemoveFromPlaylist(
                    context,
                    appState: appState,
                    track: track,
                    currentPlaylistId: playlistId!,
                    currentPlaylistTitle: playlistTitle!,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showPlaylistPicker(BuildContext context, WhisPalette p) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: p.popover,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add to Playlist',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: 'New playlist name...',
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (controller.text.trim().isNotEmpty) {
                        appState.createPlaylist(controller.text, initialTrack: track);
                        Navigator.pop(ctx);
                      }
                    },
                    child: const Text('Create'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final pl in appState.customPlaylists)
                ListTile(
                  leading: const Icon(Icons.music_note),
                  title: Text(pl.title),
                  subtitle: Text('${pl.tracks.length} tracks'),
                  onTap: () {
                    appState.addTrackToPlaylist(pl.id, track);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final mins = d.inMinutes;
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
