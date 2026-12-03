import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/track_tile.dart';
import 'playlist_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  final WhisAppState appState;

  const LibraryScreen({super.key, required this.appState});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _selected = 0; // 0: Playlists, 1: Liked, 2: Local, 3: History
  bool _scanning = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;
    final chips = [
      'Playlists (${widget.appState.playlists.length})',
      'Liked (${widget.appState.likedTracks.length})',
      'Local (${widget.appState.localTracks.length})',
      'History (${widget.appState.historyTracks.length})',
    ];

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/images/logo.png', width: 28, height: 28),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your Library',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: p.foreground,
                    ),
                  ),
                ),
                if (widget.appState.ytMusic.isSignedIn)
                  IconButton(
                    tooltip: 'Sync YouTube Music Library',
                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                    padding: const EdgeInsets.all(6),
                    icon: widget.appState.syncingYt
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: p.accent),
                          )
                        : Icon(Icons.sync_rounded, size: 20, color: p.accent),
                    onPressed: () async {
                      await widget.appState.syncYouTubeLibrary();
                      if (context.mounted && widget.appState.ytSyncStatus != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(widget.appState.ytSyncStatus!)),
                        );
                      }
                    },
                  ),
                IconButton(
                  tooltip: 'Import Playlist (Spotify / Apple / Deezer / Tidal / YT)',
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: const EdgeInsets.all(6),
                  icon: Icon(Icons.download_rounded, size: 20, color: p.foreground),
                  onPressed: () => _showImportPlaylistDialog(p),
                ),
                IconButton(
                  tooltip: 'New Playlist',
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: const EdgeInsets.all(6),
                  icon: Icon(Icons.add_rounded, size: 24, color: p.foreground),
                  onPressed: () => _showCreatePlaylistDialog(p),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Local Music',
                  icon: _scanning
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                        )
                      : Icon(Icons.folder_open_rounded, size: 20, color: p.foreground),
                  color: p.popover,
                  onSelected: (val) async {
                    if (val == 'pick') {
                      final count = await widget.appState.pickLocalFiles();
                      if (count > 0 && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Added $count audio file(s)')),
                        );
                      }
                    } else if (val == 'scan') {
                      setState(() => _scanning = true);
                      await widget.appState.scanLocalLibrary();
                      if (mounted) setState(() => _scanning = false);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'pick', child: Text('Pick audio files')),
                    PopupMenuItem(value: 'scan', child: Text('Scan device music')),
                  ],
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: List.generate(chips.length, (idx) {
                final active = _selected == idx;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: active ? p.accent : p.elevatedSurface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        chips[idx],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: active ? p.onAccent : p.foreground,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          // Listening Stats Cards
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                _totalListenCard(p),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _mediaStatCard(
                      label: 'Top Song',
                      value: widget.appState.topSongName,
                      count: widget.appState.topSongPlayCount,
                      artUrl: widget.appState.topSongArtUrl,
                      fallbackIcon: Icons.music_note_rounded,
                      p: p,
                    ),
                    const SizedBox(width: 8),
                    _mediaStatCard(
                      label: 'Top Album',
                      value: widget.appState.topAlbumName,
                      count: widget.appState.topAlbumPlayCount,
                      artUrl: widget.appState.topAlbumArtUrl,
                      fallbackIcon: Icons.album_rounded,
                      p: p,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _mediaStatCard(
                      label: 'Top Artist',
                      value: widget.appState.topArtistName,
                      count: widget.appState.topArtistPlayCount,
                      artUrl: widget.appState.topArtistArtUrl,
                      fallbackIcon: Icons.person_rounded,
                      p: p,
                    ),
                    const SizedBox(width: 8),
                    _statBox(
                      Icons.play_circle_fill_rounded,
                      'Times Played',
                      '${widget.appState.totalPlaysCount} plays',
                      p,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_selected) {
              0 => _playlistsTab(p),
              1 => _trackList(widget.appState.likedTracks,
                  emptyText: 'Songs you like will appear here', p: p),
              2 => _trackList(widget.appState.localTracks,
                  emptyText: 'Tap folder icon to load local audio',
                  p: p,
                  isLocal: true),
              _ => _trackList(widget.appState.historyTracks,
                  emptyText: 'Your recently played tracks appear here', p: p),
            },
          ),
        ],
      ),
    );
  }

  String _formatListenDuration(int secs) {
    final hrs = secs ~/ 3600;
    final mins = (secs % 3600) ~/ 60;
    if (hrs > 0) return '${hrs}h ${mins}m';
    if (mins > 0) return '$mins min';
    return '${secs}s';
  }

  String _formatDays(int secs) {
    final days = secs / 86400.0;
    if (days >= 10) return '${days.toStringAsFixed(1)} days';
    return '${days.toStringAsFixed(2)} days';
  }

  Widget _totalListenCard(WhisPalette p) {
    final secs = widget.appState.totalListenSeconds;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            p.accent.withValues(alpha: 0.22),
            p.surface.withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.schedule_rounded, size: 24, color: p.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Music Listened',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: p.mutedForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatListenDuration(secs),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: p.foreground,
                  ),
                ),
                Text(
                  '${widget.appState.likedTracks.length} liked • ${widget.appState.playlists.length} playlists',
                  style: TextStyle(fontSize: 11, color: p.mutedForeground),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.accent.withValues(alpha: 0.38), width: 0.8),
            ),
            child: Text(
              _formatDays(secs),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: p.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mediaStatCard({
    required String label,
    required String value,
    required int count,
    required String? artUrl,
    required IconData fallbackIcon,
    required WhisPalette p,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border, width: 0.8),
        ),
        child: Row(
          children: [
            artUrl != null && artUrl.isNotEmpty
                ? ArtworkImage(url: artUrl, size: 48, radius: 10, palette: p)
                : Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: p.elevatedSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(fallbackIcon, size: 22, color: p.accent),
                  ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: p.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.foreground,
                    ),
                  ),
                  if (count > 0)
                    Text(
                      '$count ${count == 1 ? 'play' : 'plays'}',
                      style: TextStyle(fontSize: 10, color: p.accent, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(IconData icon, String label, String value, WhisPalette p) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border, width: 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: p.accent),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: p.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trackList(
    List<Track> tracks, {
    required String emptyText,
    required WhisPalette p,
    bool isLocal = false,
  }) {
    if (tracks.isEmpty) {
      return Center(
        child: Text(emptyText, style: TextStyle(color: p.mutedForeground)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 140),
      itemCount: tracks.length,
      itemBuilder: (context, idx) {
        final track = tracks[idx];
        if (!isLocal) {
          return TrackTile(
            track: track,
            appState: widget.appState,
            onTap: () => widget.appState.playTrack(track, queueContext: tracks),
          );
        }
        return Row(
          children: [
            Expanded(
              child: TrackTile(
                track: track,
                appState: widget.appState,
                onTap: () => widget.appState.playTrack(track, queueContext: tracks),
              ),
            ),
            IconButton(
              tooltip: 'Remove local track',
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.mutedForeground),
              onPressed: () => widget.appState.removeLocalTrack(track),
            ),
          ],
        );
      },
    );
  }

  Widget _playlistsTab(WhisPalette p) {
    final playlists = widget.appState.playlists;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [p.accent, const Color(0xFF6366F1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.favorite_rounded, color: Colors.white),
          ),
          title: const Text('Liked Songs', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${widget.appState.likedTracks.length} songs'),
          trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PlaylistDetailScreen(
                  appState: widget.appState,
                  isLikedSongs: true,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        if (playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text('Tap + to create a playlist or sign in to YouTube Music',
                  style: TextStyle(color: p.mutedForeground)),
            ),
          )
        else
          for (final pl in playlists)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ArtworkImage(
                url: pl.artUrl,
                size: 56,
                radius: 8,
                palette: p,
              ),
              title: Text(pl.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                pl.tracks.isNotEmpty
                    ? '${pl.tracks.length} songs'
                    : (pl.subtitle.isNotEmpty ? pl.subtitle : 'YouTube Music Playlist'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaylistDetailScreen(
                      appState: widget.appState,
                      playlist: pl,
                    ),
                  ),
                );
              },
            ),
      ],
    );
  }

  void _showImportPlaylistDialog(WhisPalette p) {
    final ctrl = TextEditingController();
    var loading = false;
    String? errText;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: p.popover,
          title: const Text('Import Playlist'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Paste a link from Spotify, Apple Music, Deezer, Tidal, or YouTube Music:',
                style: TextStyle(fontSize: 12.5, color: p.mutedForeground),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'https://open.spotify.com/playlist/...',
                  border: OutlineInputBorder(),
                ),
              ),
              if (errText != null) ...[
                const SizedBox(height: 8),
                Text(errText!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
              ),
              onPressed: loading
                  ? null
                  : () async {
                      setState(() {
                        loading = true;
                        errText = null;
                      });
                      try {
                        final pl = await widget.appState.importPlaylistFromUrl(ctrl.text);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Imported "${pl.title}" (${pl.tracks.length} songs)',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setState(() {
                          loading = false;
                          errText = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: loading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: p.onAccent),
                    )
                  : const Text('Import'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreatePlaylistDialog(WhisPalette p) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.popover,
        title: const Text('Give your playlist a name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'My Playlist'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              widget.appState.createPlaylist(ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
