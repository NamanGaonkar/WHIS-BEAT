import 'dart:async';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/track_tile.dart';

class SearchScreen extends StatefulWidget {
  final WhisAppState appState;

  const SearchScreen({super.key, required this.appState});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _filter = 'All';
  bool _searching = false;
  List<String> _suggestions = [];
  List<Track> _results = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      setState(() {
        _suggestions = [];
        _results = [];
        _searching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 180), () async {
      final suggFuture = widget.appState.ytMusic.getSearchSuggestions(q);
      final searchFuture = _fetchTracks(q);
      final sugg = await suggFuture;
      final tracks = await searchFuture;
      if (!mounted || _controller.text.trim() != q) return;
      setState(() {
        _suggestions = sugg;
        _results = tracks;
        _searching = false;
      });
    });
  }

  Future<List<Track>> _fetchTracks(String q) async {
    final lower = q.toLowerCase();
    final localMatches = (_filter == 'All' || _filter == 'Local')
        ? widget.appState.localTracks
            .where((t) =>
                t.title.toLowerCase().contains(lower) ||
                t.artist.toLowerCase().contains(lower))
            .toList()
        : <Track>[];

    final ytMatches = (_filter == 'All' || _filter == 'YouTube')
        ? await widget.appState.ytMusic.searchSongs(q)
        : <Track>[];

    final subMatches = (_filter == 'All' || _filter == 'Subsonic')
        ? await widget.appState.subsonic.searchSongs(q)
        : <Track>[];

    return [...localMatches, ...ytMatches, ...subMatches];
  }

  Future<void> _runSearch(String query) async {
    _debounce?.cancel();
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _suggestions = [];
        _results = [];
      });
      return;
    }

    setState(() {
      _searching = true;
      _suggestions = [];
    });
    final tracks = await _fetchTracks(q);
    if (!mounted) return;
    setState(() {
      _results = tracks;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;
    final hasQuery = _controller.text.trim().isNotEmpty;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Center(
              child: Text(
                'Search',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: p.foreground,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _runSearch,
              onChanged: _onQueryChanged,
              style: TextStyle(
                color: p.foreground,
                fontWeight: FontWeight.w500,
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText: 'Artists, Songs, Lyrics and More',
                hintStyle: TextStyle(color: p.mutedForeground, fontWeight: FontWeight.w500),
                prefixIcon: Icon(Icons.search_rounded, color: p.mutedForeground, size: 22),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: p.mutedForeground),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _suggestions = [];
                            _results = [];
                            _searching = false;
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: p.elevatedSurface.withValues(alpha: 0.9),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: p.border, width: 0.7),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: p.border, width: 0.7),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: ['All', 'YouTube', 'Local', 'Subsonic'].map((f) {
                final selected = _filter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _filter = f);
                      if (_controller.text.trim().isNotEmpty) {
                        _runSearch(_controller.text);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? p.accent : p.elevatedSurface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        f,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? p.onAccent : p.foreground,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          if (_searching) LinearProgressIndicator(minHeight: 2, color: p.accent),
          Expanded(
            child: !hasQuery
                ? _recentSearchesView(p)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 120),
                    children: [
                      if (_suggestions.isNotEmpty) ...[
                        for (final s in _suggestions.take(5))
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.search_rounded, size: 20, color: p.mutedForeground),
                            title: Text(
                              s,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.foreground,
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.north_west_rounded,
                                  size: 18, color: p.mutedForeground),
                              onPressed: () {
                                _controller.text = s;
                                _controller.selection = TextSelection.fromPosition(
                                  TextPosition(offset: s.length),
                                );
                                _onQueryChanged(s);
                              },
                            ),
                            onTap: () {
                              _controller.text = s;
                              _runSearch(s);
                            },
                          ),
                        if (_results.isNotEmpty) Divider(color: p.border, height: 12),
                      ],
                      for (final track in _results)
                        TrackTile(
                          track: track,
                          appState: widget.appState,
                          onTap: () {
                            widget.appState.addRecentSearch(track);
                            widget.appState.playTrack(track);
                          },
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _recentSearchesView(WhisPalette p) {
    final recents = widget.appState.recentSearches;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 150),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent searches',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: p.foreground,
              ),
            ),
            if (recents.isNotEmpty)
              TextButton(
                onPressed: widget.appState.clearRecentSearches,
                child: Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (recents.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.history_rounded, size: 44, color: p.mutedForeground),
                  const SizedBox(height: 10),
                  Text(
                    'Your recent searches will appear here',
                    style: TextStyle(fontSize: 14, color: p.mutedForeground),
                  ),
                ],
              ),
            ),
          )
        else
          for (final track in recents)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 2),
              leading: ArtworkImage(url: track.artUrl, size: 48, radius: 8, palette: p),
              title: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                  color: p.foreground,
                ),
              ),
              subtitle: Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: p.mutedForeground),
              ),
              trailing: IconButton(
                icon: Icon(Icons.close_rounded, size: 18, color: p.mutedForeground),
                onPressed: () => widget.appState.removeRecentSearch(track.id),
              ),
              onTap: () {
                widget.appState.addRecentSearch(track);
                widget.appState.playTrack(track);
              },
            ),
      ],
    );
  }
}
