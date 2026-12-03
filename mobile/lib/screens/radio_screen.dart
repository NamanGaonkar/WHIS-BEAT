import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';

class RadioScreen extends StatefulWidget {
  final WhisAppState appState;

  const RadioScreen({super.key, required this.appState});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  final Map<String, List<Track>> _mixCache = {};
  bool _loading = false;

  static const _mixDefs = [
    (title: 'My Mix 1', query: 'Top Trending Hits Mix 2026', color: 0xFF6366F1),
    (title: 'My Mix 2', query: 'Chill Hip Hop R&B Mix', color: 0xFF0EA5E9),
    (title: 'My Mix 3', query: 'Bollywood Indie Pop Mix', color: 0xFFEC4899),
    (title: 'My Mix 4', query: 'Electronic Dance Workout Mix', color: 0xFF10B981),
  ];

  static const _moodMixDefs = [
    (title: 'Feel Good Mix', query: 'Feel Good Upbeat Pop Hits', color: 0xFFF59E0B),
    (title: 'Late Night Radio', query: 'Late Night R&B Chill Vibes', color: 0xFF8B5CF6),
    (title: 'Focus Radio', query: 'Lofi Beats Instrumental Study', color: 0xFF14B8A6),
    (title: 'Party Mix', query: 'Dance Club Party Anthems', color: 0xFFEF4444),
  ];

  @override
  void initState() {
    super.initState();
    _loadMixes();
  }

  Future<void> _loadMixes() async {
    if (_loading) return;
    setState(() => _loading = true);
    final allDefs = [..._mixDefs, ..._moodMixDefs];
    await Future.wait(
      allDefs.map((m) async {
        if (_mixCache.containsKey(m.title)) return;
        final tracks = await widget.appState.ytMusic.searchSongs(m.query);
        if (tracks.isNotEmpty) {
          _mixCache[m.title] = tracks;
        }
      }),
    );
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _playMix(String title, String fallbackQuery) async {
    var tracks = _mixCache[title];
    if (tracks == null || tracks.isEmpty) {
      tracks = await widget.appState.ytMusic.searchSongs(fallbackQuery);
      if (tracks.isNotEmpty && mounted) {
        setState(() => _mixCache[title] = tracks!);
      }
    }
    if (tracks != null && tracks.isNotEmpty) {
      await widget.appState.playTrack(tracks.first, queueContext: tracks);
    }
  }

  Future<void> _playSupermix() async {
    final combined = <Track>[
      ...widget.appState.likedTracks,
      ...widget.appState.historyTracks,
      ...widget.appState.quickPicks,
    ];
    final seen = <String>{};
    final unique = combined.where((t) => seen.add(t.id)).toList()..shuffle();
    if (unique.isNotEmpty) {
      await widget.appState.playTrack(unique.first, queueContext: unique);
    } else {
      await _playMix('My Mix 1', 'Top Trending Hits Mix 2026');
    }
  }

  Future<void> _playLikedRadio() async {
    final liked = List<Track>.from(widget.appState.likedTracks)..shuffle();
    if (liked.isNotEmpty) {
      await widget.appState.playTrack(liked.first, queueContext: liked);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Like some songs first to start Liked Music Radio')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadMixes,
        color: p.accent,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    Text(
                      'Radio',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: p.foreground,
                      ),
                    ),
                    const Spacer(),
                    if (_loading)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
                      ),
                  ],
                ),
              ),
            ),

            // Top Quick Radio Cards: My Supermix + Liked Music (Image 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _quickRadioCard(
                        title: 'My Supermix',
                        color: p.accent,
                        p: p,
                        onTap: _playSupermix,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickRadioCard(
                        title: 'Liked Music',
                        color: const Color(0xFF9333EA),
                        p: p,
                        onTap: _playLikedRadio,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Your Mixes
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                child: Text(
                  'Your Mixes',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: p.foreground,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 232,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _mixDefs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, idx) {
                    final def = _mixDefs[idx];
                    final tracks = _mixCache[def.title] ?? const <Track>[];
                    final artUrl = tracks.firstOrNull?.artUrl;
                    final artists = tracks
                        .map((t) => t.artist)
                        .where((a) => a.isNotEmpty)
                        .toSet()
                        .take(3)
                        .join(', ');
                    return _mixCard(
                      title: def.title,
                      subtitle: artists.isEmpty ? 'Personalized mix' : artists,
                      artUrl: artUrl,
                      tint: Color(def.color),
                      p: p,
                      width: 172,
                      onTap: () => _playMix(def.title, def.query),
                    );
                  },
                ),
              ),
            ),

            // Feel Good & Mood Mixes
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                child: Text(
                  'Feel Good & Moods',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: p.foreground,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 214,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _moodMixDefs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, idx) {
                    final def = _moodMixDefs[idx];
                    final tracks = _mixCache[def.title] ?? const <Track>[];
                    final artUrl = tracks.firstOrNull?.artUrl;
                    return _mixCard(
                      title: def.title,
                      subtitle: 'Radio Station',
                      artUrl: artUrl,
                      tint: Color(def.color),
                      p: p,
                      width: 154,
                      onTap: () => _playMix(def.title, def.query),
                    );
                  },
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 150)),
          ],
        ),
      ),
    );
  }

  Widget _quickRadioCard({
    required String title,
    required Color color,
    required WhisPalette p,
    required VoidCallback onTap,
  }) {
    return LiquidGlassCard(
      palette: p,
      radius: 18,
      onTap: onTap,
      child: Container(
        height: 118,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.48),
              color.withValues(alpha: 0.16),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Spacer(),
            Icon(Icons.sensors_rounded, size: 36, color: p.foreground),
            const Spacer(),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mixCard({
    required String title,
    required String subtitle,
    required String? artUrl,
    required Color tint,
    required WhisPalette p,
    required double width,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: width,
              height: width,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  colors: [tint.withValues(alpha: 0.7), p.surface],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: p.border, width: 0.7),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (artUrl != null && artUrl.isNotEmpty)
                    ArtworkImage(url: artUrl, size: width, radius: 0, palette: p),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.45, 1.0],
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.78),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.foreground,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}
