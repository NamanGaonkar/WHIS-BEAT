import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/track_tile.dart';
import 'playlist_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final WhisAppState appState;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.appState,
    required this.onOpenSettings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _chip = 'All';

  String _greeting() {
    final h = DateTime.now().toLocal().hour;
    if (h >= 5 && h < 12) return 'Good morning';
    if (h >= 12 && h < 17) return 'Good afternoon';
    if (h >= 17 && h < 21) return 'Good evening';
    return 'Good night';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;
    final tint = widget.appState.themeController.coverTint;
    final quickGridItems = _buildQuickGridItems();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(0.2, 0.35),
          colors: [
            (tint ?? p.accent).withValues(alpha: 0.22),
            p.background,
          ],
        ),
      ),
      child: RefreshIndicator(
        onRefresh: () async {
          await widget.appState.refreshHomeFeed();
          if (widget.appState.ytMusic.isSignedIn) {
            await widget.appState.syncYouTubeLibrary();
          }
        },
        color: p.accent,
        backgroundColor: p.elevatedSurface,
        child: CustomScrollView(
          slivers: [
            // Spotify-style top greeting + avatar + filter pills
            SliverToBoxAdapter(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset('assets/images/logo.png', width: 32, height: 32),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _greeting(),
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: p.foreground,
                                letterSpacing: -0.6,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.settings_outlined, color: p.foreground),
                            tooltip: 'Settings',
                            onPressed: widget.onOpenSettings,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ['All', 'Music', 'Local', 'Liked'].map((label) {
                            final active = _chip == label;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => setState(() => _chip = label),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: active ? p.accent : p.elevatedSurface,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: active ? p.onAccent : p.foreground,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // YouTube Music Sync Status banner if signed in but playlists empty
            if (widget.appState.ytMusic.isSignedIn &&
                widget.appState.ytPlaylists.isEmpty &&
                (_chip == 'All' || _chip == 'Music'))
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: widget.appState.syncingYt
                        ? null
                        : widget.appState.syncYouTubeLibrary,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: p.surface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.border, width: 0.7),
                      ),
                      child: Row(
                        children: [
                          if (widget.appState.syncingYt)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                            )
                          else
                            Icon(Icons.sync_rounded, size: 18, color: p.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              widget.appState.ytSyncStatus ??
                                  'Tap to sync your YouTube Music playlists & liked songs',
                              style: TextStyle(fontSize: 12.5, color: p.foreground),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Apple Music-inspired Featured "Top Picks" large horizontal cards
            if (quickGridItems.isNotEmpty && (_chip == 'All' || _chip == 'Music')) ...[
              _sectionHeader('Top Picks', p),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 222,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: quickGridItems.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, idx) {
                      final track = quickGridItems[idx];
                      return _appleFeaturedCard(track, p);
                    },
                  ),
                ),
              ),
            ],

            // Synced YouTube Music Playlists carousel
            if (widget.appState.ytPlaylists.isNotEmpty &&
                (_chip == 'All' || _chip == 'Music')) ...[
              _sectionHeader('Your YouTube Music Playlists', p),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 204,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.appState.ytPlaylists.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, idx) {
                      final pl = widget.appState.ytPlaylists[idx];
                      return GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlaylistDetailScreen(
                              appState: widget.appState,
                              playlist: pl,
                            ),
                          ),
                        ),
                        child: SizedBox(
                          width: 148,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ArtworkImage(
                                  url: pl.artUrl, size: 148, radius: 10, palette: p),
                              const SizedBox(height: 8),
                              Text(
                                pl.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.foreground,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pl.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: p.mutedForeground),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],

            // Horizontal "Jump back in" carousel
            if (widget.appState.historyTracks.isNotEmpty &&
                (_chip == 'All' || _chip == 'Music')) ...[
              _sectionHeader('Jump back in', p),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 204,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.appState.historyTracks.take(12).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, idx) {
                      final track = widget.appState.historyTracks[idx];
                      return _squareCard(
                        track,
                        p,
                        onTap: () => widget.appState.playTrack(track),
                      );
                    },
                  ),
                ),
              ),
            ],

            // Personalized YouTube Music Shelves (Listen again, Quick picks, etc.)
            if ((_chip == 'All' || _chip == 'Music') &&
                widget.appState.homeShelves.isNotEmpty)
              for (final shelf in widget.appState.homeShelves.take(5)) ...[
                _sectionHeader(shelf.title, p),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 204,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: shelf.tracks.take(12).length,
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) {
                        final track = shelf.tracks[idx];
                        return _squareCard(
                          track,
                          p,
                          onTap: () => widget.appState.playTrack(track),
                        );
                      },
                    ),
                  ),
                ),
              ],

            // Horizontal "Trending & Quick Picks" carousel
            if (_chip == 'All' || _chip == 'Music') ...[
              _sectionHeader('Trending & Quick Picks', p),
              if (widget.appState.quickPicks.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Loading YouTube Music picks... Pull down to refresh.',
                              style: TextStyle(color: p.mutedForeground, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 204,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.appState.quickPicks.take(10).length,
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) {
                        final track = widget.appState.quickPicks[idx];
                        return _squareCard(
                          track,
                          p,
                          onTap: () => widget.appState.playTrack(track),
                        );
                      },
                    ),
                  ),
                ),
                _sectionHeader('Popular Tracks', p),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverList.builder(
                    itemCount: widget.appState.quickPicks.length,
                    itemBuilder: (context, idx) {
                      final track = widget.appState.quickPicks[idx];
                      return TrackTile(
                        track: track,
                        appState: widget.appState,
                        onTap: () => widget.appState.playTrack(track),
                      );
                    },
                  ),
                ),
              ],
            ],

            // Local Tracks view/section
            if (_chip == 'All' || _chip == 'Local') ...[
              _sectionHeader('On Your Device', p),
              if (widget.appState.localTracks.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: OutlinedButton.icon(
                      onPressed: widget.appState.scanLocalLibrary,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: const Text('Scan Local Music'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.foreground,
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverList.builder(
                    itemCount: widget.appState.localTracks.take(15).length,
                    itemBuilder: (context, idx) {
                      final track = widget.appState.localTracks[idx];
                      return TrackTile(
                        track: track,
                        appState: widget.appState,
                        onTap: () => widget.appState.playTrack(
                          track,
                          queueContext: widget.appState.localTracks,
                        ),
                      );
                    },
                  ),
                ),
            ],

            // Liked Tracks view
            if (_chip == 'Liked') ...[
              _sectionHeader('Liked Songs', p),
              if (widget.appState.likedTracks.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text('No liked songs yet',
                          style: TextStyle(color: p.mutedForeground)),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverList.builder(
                    itemCount: widget.appState.likedTracks.length,
                    itemBuilder: (context, idx) {
                      final track = widget.appState.likedTracks[idx];
                      return TrackTile(
                        track: track,
                        appState: widget.appState,
                        onTap: () => widget.appState.playTrack(
                          track,
                          queueContext: widget.appState.likedTracks,
                        ),
                      );
                    },
                  ),
                ),
            ],

            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }

  List<Track> _buildQuickGridItems() {
    final combined = <Track>[
      ...widget.appState.historyTracks,
      ...widget.appState.likedTracks,
      ...widget.appState.quickPicks,
    ];
    final seen = <String>{};
    return combined.where((t) => seen.add(t.id)).take(6).toList();
  }

  Widget _appleFeaturedCard(Track track, WhisPalette p) {
    return GestureDetector(
      onTap: () => widget.appState.playTrack(track),
      child: Container(
        width: 186,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border, width: 0.6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: ArtworkImage(url: track.artUrl, size: 222, radius: 0, palette: p),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.42, 1.0],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.78),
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

  Widget _squareCard(
    Track track,
    WhisPalette p, {
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 148,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArtworkImage(url: track.artUrl, size: 148, radius: 12, palette: p),
            const SizedBox(height: 8),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: p.foreground,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }

  SliverToBoxAdapter _sectionHeader(String title, WhisPalette p) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: p.foreground,
          ),
        ),
      ),
    );
  }
}
