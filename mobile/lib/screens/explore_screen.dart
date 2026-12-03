import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../services/youtube_music_service.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/track_tile.dart';

class ExploreScreen extends StatefulWidget {
  final WhisAppState appState;

  const ExploreScreen({super.key, required this.appState});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  List<SearchCategory> _categories = [];
  final Map<String, String> _catImages = {};
  List<Track> _selectedTracks = [];
  String? _selectedTitle;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cats = await widget.appState.ytMusic.fetchDynamicCategories();
    if (mounted) {
      setState(() {
        _categories = cats;
        _loading = false;
      });
    }
    // Fetch real related artwork for each Explore category card (Image 2 style)
    await Future.wait(
      cats.take(12).map((cat) async {
        final tracks = await widget.appState.ytMusic.searchSongs(cat.query);
        final art = tracks.firstOrNull?.artUrl;
        if (art != null && art.isNotEmpty && mounted) {
          setState(() => _catImages[cat.title] = art);
        }
      }),
    );
  }

  Future<void> _openCategory(SearchCategory cat) async {
    setState(() {
      _selectedTitle = cat.title;
      _loading = true;
    });
    final tracks = await widget.appState.ytMusic.searchSongs(cat.query);
    if (mounted) {
      setState(() {
        _selectedTracks = tracks;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                if (_selectedTitle != null)
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: p.foreground),
                    onPressed: () => setState(() {
                      _selectedTitle = null;
                      _selectedTracks = [];
                    }),
                  )
                else
                  const SizedBox(width: 40),
                Expanded(
                  child: Text(
                    _selectedTitle ?? 'Explore',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: p.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
          ),
          if (_loading) LinearProgressIndicator(minHeight: 2, color: p.accent),
          Expanded(
            child: _selectedTitle != null
                ? ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 150),
                    itemCount: _selectedTracks.length,
                    itemBuilder: (_, idx) {
                      final t = _selectedTracks[idx];
                      return TrackTile(
                        track: t,
                        appState: widget.appState,
                        onTap: () => widget.appState.playTrack(
                          t,
                          queueContext: _selectedTracks,
                        ),
                      );
                    },
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 150),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.75,
                    ),
                    itemCount: _categories.length,
                    itemBuilder: (_, idx) {
                      final cat = _categories[idx];
                      final artUrl = _catImages[cat.title];
                      final catColor = Color(cat.colorValue);
                      return GestureDetector(
                        onTap: () => _openCategory(cat),
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border, width: 0.7),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (artUrl != null && artUrl.isNotEmpty)
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  bottom: 0,
                                  width: 105,
                                  child: ArtworkImage(
                                    url: artUrl,
                                    size: 105,
                                    radius: 0,
                                    palette: p,
                                  ),
                                ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    stops: const [0.0, 0.45, 1.0],
                                    colors: [
                                      catColor,
                                      catColor.withValues(alpha: 0.85),
                                      catColor.withValues(alpha: 0.28),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(13),
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    cat.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      shadows: [
                                        Shadow(color: Colors.black38, blurRadius: 6),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
