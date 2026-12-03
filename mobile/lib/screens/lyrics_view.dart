import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';

class LyricsView extends StatefulWidget {
  final WhisAppState appState;

  const LyricsView({super.key, required this.appState});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  int _lastActiveIndex = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _findActiveLine(List<LyricLine> lines, Duration position) {
    if (lines.isEmpty) return -1;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (position >= lines[i].time) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.themeController.palette;
    final scale = widget.appState.themeController.lyricsScale;
    final lyrics = widget.appState.currentLyrics;

    if (widget.appState.loadingLyrics) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: p.foreground, strokeWidth: 2),
            const SizedBox(height: 14),
            Text('Fetching synced lyrics...', style: TextStyle(color: p.mutedForeground)),
          ],
        ),
      );
    }

    if (lyrics.synced.isNotEmpty) {
      return StreamBuilder<Duration>(
        stream: widget.appState.player.positionStream,
        builder: (context, snap) {
          final pos = snap.data ?? widget.appState.player.position;
          final active = _findActiveLine(lyrics.synced, pos);
          if (active != _lastActiveIndex && active >= 0 && _scrollController.hasClients) {
            _lastActiveIndex = active;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!_scrollController.hasClients) return;
              final target = (active * 58.0 - 160.0).clamp(
                0.0,
                _scrollController.position.maxScrollExtent,
              );
              _scrollController.animateTo(
                target,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
              );
            });
          }

          return ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            itemCount: lyrics.synced.length,
            itemBuilder: (context, index) {
              final line = lyrics.synced[index];
              final isActive = index == active;
              final isPast = index < active;

              return GestureDetector(
                onTap: () => widget.appState.seek(line.time),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: (isActive ? 22 : 17.5) * scale,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      height: 1.35,
                      color: isActive
                          ? p.foreground
                          : isPast
                              ? p.mutedForeground.withValues(alpha: 0.5)
                              : p.mutedForeground.withValues(alpha: 0.8),
                    ),
                    child: Text(line.text),
                  ),
                ),
              );
            },
          );
        },
      );
    }

    if (lyrics.plain != null && lyrics.plain!.trim().isNotEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Text(
          lyrics.plain!,
          style: TextStyle(
            fontSize: 17 * scale,
            height: 1.6,
            fontWeight: FontWeight.w500,
            color: p.foreground.withValues(alpha: 0.9),
          ),
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lyrics_outlined, size: 42, color: p.mutedForeground),
          const SizedBox(height: 12),
          Text(
            'No lyrics found for this track',
            style: TextStyle(color: p.mutedForeground, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
