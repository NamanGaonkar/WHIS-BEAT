import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/track_tile.dart';
import '../widgets/whis_mini_player.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final WhisAppState appState;
  final PlaylistModel? playlist;
  final bool isLikedSongs;

  const PlaylistDetailScreen({
    super.key,
    required this.appState,
    this.playlist,
    this.isLikedSongs = false,
  });

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  PlaylistModel? _loaded;
  bool _loading = false;

  bool get _isCustomPlaylist =>
      !widget.isLikedSongs &&
      _loaded != null &&
      _loaded!.id.startsWith('pl:');

  @override
  void initState() {
    super.initState();
    _loaded = widget.playlist;
    if (!widget.isLikedSongs &&
        _loaded != null &&
        _loaded!.tracks.isEmpty &&
        _loaded!.source == TrackSource.youtube) {
      _fetchRemote();
    }
  }

  Future<void> _fetchRemote() async {
    setState(() => _loading = true);
    final updated = await widget.appState.loadPlaylistTracks(_loaded!);
    if (mounted) {
      setState(() {
        _loaded = updated;
        _loading = false;
      });
    }
  }

  void _openAddSongsSheet(WhisPalette p) {
    final searchCtrl = TextEditingController();
    Timer? debounce;
    List<Track> searchResults = [];
    bool searching = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.popover,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (_, scrollCtrl) => ListenableBuilder(
            listenable: widget.appState,
            builder: (_, _) {
              final currentPl = widget.appState.customPlaylists.firstWhere(
                (pl) => pl.id == _loaded!.id,
                orElse: () => _loaded!,
              );
              final existingIds = currentPl.tracks.map((t) => t.id).toSet();

              final pool = <Track>[
                ...widget.appState.likedTracks,
                ...widget.appState.historyTracks,
                ...widget.appState.quickPicks,
                ...widget.appState.localTracks,
              ];
              final seen = <String>{};
              final suggestions = pool.where((t) => seen.add(t.id)).toList();
              final displayList =
                  searchCtrl.text.trim().isNotEmpty ? searchResults : suggestions;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Add to "${currentPl.title}"',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search songs to add...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                      onChanged: (val) {
                        debounce?.cancel();
                        final q = val.trim();
                        if (q.isEmpty) {
                          setModalState(() {
                            searchResults = [];
                            searching = false;
                          });
                          return;
                        }
                        debounce = Timer(const Duration(milliseconds: 220), () async {
                          setModalState(() => searching = true);
                          final yt = await widget.appState.ytMusic.searchSongs(q);
                          final local = widget.appState.localTracks
                              .where((t) =>
                                  t.title.toLowerCase().contains(q.toLowerCase()) ||
                                  t.artist.toLowerCase().contains(q.toLowerCase()))
                              .toList();
                          if (ctx.mounted) {
                            setModalState(() {
                              searchResults = [...local, ...yt];
                              searching = false;
                            });
                          }
                        });
                      },
                    ),
                  ),
                  if (searching)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: LinearProgressIndicator(minHeight: 2, color: p.accent),
                    ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: displayList.length,
                      itemBuilder: (_, idx) {
                        final t = displayList[idx];
                        final added = existingIds.contains(t.id);
                        return ListTile(
                          leading: ArtworkImage(
                              url: t.artUrl, size: 44, radius: 8, palette: p),
                          title: Text(t.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(t.artist,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            icon: Icon(
                              added
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              color: added ? p.accent : p.foreground,
                            ),
                            onPressed: () {
                              if (added) {
                                widget.appState.removeTrackFromPlaylist(currentPl.id, t);
                              } else {
                                widget.appState.addTrackToPlaylist(currentPl.id, t);
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.appState, widget.appState.themeController]),
      builder: (context, _) {
        final p = widget.appState.themeController.palette;

        PlaylistModel? activePl = _loaded;
        if (_isCustomPlaylist) {
          activePl = widget.appState.customPlaylists.firstWhere(
            (pl) => pl.id == _loaded!.id,
            orElse: () => _loaded!,
          );
        }

        final tracks = widget.isLikedSongs
            ? widget.appState.likedTracks
            : (activePl?.tracks ?? const <Track>[]);
        final title = widget.isLikedSongs ? 'Liked Songs' : (activePl?.title ?? 'Playlist');
        final artUrl = widget.isLikedSongs
            ? (tracks.isNotEmpty ? tracks.first.artUrl : null)
            : activePl?.artUrl;

        return Scaffold(
          backgroundColor: p.background,
          bottomNavigationBar: SafeArea(
            top: false,
            child: WhisMiniPlayer(appState: widget.appState),
          ),
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                centerTitle: true,
                expandedHeight: 255,
                backgroundColor: p.background,
                flexibleSpace: FlexibleSpaceBar(
                  centerTitle: true,
                  titlePadding: const EdgeInsets.symmetric(horizontal: 56, vertical: 14),
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: p.foreground,
                    ),
                  ),
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          p.accent.withValues(alpha: 0.32),
                          p.background,
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 34, bottom: 26),
                      child: widget.isLikedSongs && artUrl == null
                          ? Container(
                              width: 136,
                              height: 136,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [p.accent, const Color(0xFF6366F1)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.favorite_rounded,
                                  size: 56, color: Colors.white),
                            )
                          : ArtworkImage(
                              url: artUrl,
                              size: 140,
                              radius: 14,
                              palette: p,
                            ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.mutedForeground,
                          ),
                        ),
                      ),
                      if (_isCustomPlaylist) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.foreground,
                            side: BorderSide(color: p.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          onPressed: () => _openAddSongsSheet(p),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Songs'),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (tracks.isNotEmpty) ...[
                        IconButton(
                          icon: Icon(Icons.shuffle_rounded, color: p.foreground),
                          tooltip: 'Shuffle Play',
                          onPressed: () {
                            final idx = Random().nextInt(tracks.length);
                            if (!widget.appState.isShuffle) {
                              widget.appState.toggleShuffle();
                            }
                            widget.appState.playTrack(tracks[idx], queueContext: tracks);
                          },
                        ),
                        const SizedBox(width: 4),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          onPressed: () => widget.appState.playTrack(
                            tracks.first,
                            queueContext: tracks,
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Play'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_loading)
                SliverFillRemaining(
                  child: Center(
                    child: CircularProgressIndicator(color: p.accent, strokeWidth: 2.5),
                  ),
                )
              else if (tracks.isEmpty)
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.isLikedSongs
                              ? 'No liked songs yet. Tap the heart on any track!'
                              : (_isCustomPlaylist
                                  ? 'This playlist is empty'
                                  : 'No tracks found in this playlist.'),
                          style: TextStyle(color: p.mutedForeground),
                        ),
                        if (_isCustomPlaylist) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.accent,
                              foregroundColor: p.onAccent,
                            ),
                            onPressed: () => _openAddSongsSheet(p),
                            icon: const Icon(Icons.add_rounded, color: Colors.white),
                            label: const Text('Add Songs',
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 48),
                  sliver: SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, idx) {
                      final t = tracks[idx];
                      return TrackTile(
                        track: t,
                        appState: widget.appState,
                        playlistId: _isCustomPlaylist ? activePl?.id : null,
                        playlistTitle: _isCustomPlaylist ? activePl?.title : null,
                        onTap: () => widget.appState.playTrack(t, queueContext: tracks),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
