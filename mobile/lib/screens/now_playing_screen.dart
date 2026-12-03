import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/save_to_playlist_sheet.dart';
import 'lyrics_view.dart';

class NowPlayingScreen extends StatefulWidget {
  final WhisAppState appState;

  const NowPlayingScreen({super.key, required this.appState});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  void _openFullLyrics(WhisPalette p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.elevatedSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        maxChildSize: 0.95,
        builder: (_, _) => ListenableBuilder(
          listenable: widget.appState,
          builder: (_, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.appState.currentTrack?.title ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            widget.appState.currentTrack?.artist ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: p.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(color: p.border, height: 1),
              Expanded(child: LyricsView(appState: widget.appState)),
            ],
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
        final track = widget.appState.currentTrack;
        final p = widget.appState.themeController.palette;
        final tint = widget.appState.themeController.coverTint;

        if (track == null) {
          return Scaffold(
            backgroundColor: p.background,
            appBar: AppBar(),
            body: const Center(child: Text('Nothing playing')),
          );
        }

        final liked = widget.appState.isLiked(track);
        final isLight = p.brightness == Brightness.light;
        final isFullCover =
            widget.appState.themeController.playerStyle == PlayerStyle.fullCover;
        final glowColor = tint ?? p.accent;
        final topGrad = Color.lerp(
          isLight ? const Color(0xFFF4F4F6) : const Color(0xFF141418),
          glowColor,
          isLight ? 0.22 : 0.52,
        )!;

        return Scaffold(
          backgroundColor: p.background,
          body: Stack(
            children: [
              // Base color-theme gradient + ambient radial glow
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.55, 1.0],
                      colors: [
                        topGrad,
                        Color.lerp(topGrad, p.background, isLight ? 0.85 : 0.72)!,
                        p.background,
                      ],
                    ),
                  ),
                ),
              ),
              if (isFullCover && track.artUrl != null && track.artUrl!.isNotEmpty) ...[
                // Crisp full-bleed cover art fading smoothly into background (like Image 2)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: MediaQuery.of(context).size.height * 0.68,
                  child: CachedNetworkImage(
                    imageUrl: track.artUrl!,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.22, 0.46, 0.64, 1.0],
                        colors: isLight
                            ? [
                                Colors.white.withValues(alpha: 0.72),
                                Colors.white.withValues(alpha: 0.08),
                                p.background.withValues(alpha: 0.78),
                                p.background.withValues(alpha: 0.98),
                                p.background,
                              ]
                            : [
                                Colors.black.withValues(alpha: 0.68),
                                Colors.black.withValues(alpha: 0.08),
                                p.background.withValues(alpha: 0.78),
                                p.background.withValues(alpha: 0.98),
                                p.background,
                              ],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Ambient color-theme radial glow behind artwork
                Positioned(
                  top: -80,
                  left: -60,
                  right: -60,
                  height: 440,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.78,
                          colors: [
                            p.accent.withValues(alpha: isLight ? 0.22 : 0.32),
                            glowColor.withValues(alpha: isLight ? 0.10 : 0.16),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Column(
                    children: [
                      // Symmetric Top Bar (Liquid Glass buttons, perfectly centered)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: Row(
                          children: [
                            LiquidGlassIconButton(
                              icon: Icons.keyboard_arrow_down_rounded,
                              iconSize: 28,
                              palette: p,
                              onPressed: () => Navigator.pop(context),
                            ),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'PLAYING FROM ${track.source.name.toUpperCase()}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                      color: isFullCover
                                          ? p.foreground.withValues(alpha: 0.88)
                                          : p.mutedForeground,
                                    ),
                                  ),
                                  if (track.album.isNotEmpty)
                                    Text(
                                      track.album,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.foreground,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            LiquidGlassIconButton(
                              tooltip: isFullCover
                                  ? 'Switch to Classic Gradient'
                                  : 'Switch to Full Cover Background',
                              icon: isFullCover
                                  ? Icons.crop_square_rounded
                                  : Icons.wallpaper_rounded,
                              iconColor: p.accent,
                              iconSize: 20,
                              palette: p,
                              onPressed: () {
                                widget.appState.themeController.setPlayerStyle(
                                  isFullCover
                                      ? PlayerStyle.gradient
                                      : PlayerStyle.fullCover,
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                            child: child,
                          ),
                        ),
                        child: isFullCover
                            ? SizedBox(
                                key: const ValueKey('full'),
                                height: MediaQuery.of(context).size.height * 0.28,
                              )
                            : Padding(
                                key: const ValueKey('grad'),
                                padding: const EdgeInsets.fromLTRB(26, 16, 26, 28),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: [
                                        BoxShadow(
                                          color: glowColor.withValues(alpha: 0.28),
                                          blurRadius: 34,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: ArtworkImage(
                                      url: track.artUrl,
                                      size: 360,
                                      radius: 14,
                                      palette: p,
                                    ),
                                  ),
                                ),
                              ),
                      ),

                    if (widget.appState.playbackError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
                        child: Text(
                          widget.appState.playbackError!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                        ),
                      ),

                    // Title + Artist + Save to Playlist (Centered in Full Cover mode like Image 2)
                    if (isFullCover)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        child: Column(
                          children: [
                            Text(
                              track.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: p.foreground,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              track.artist,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: p.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: p.foreground,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: p.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                liked
                                    ? Icons.check_circle_rounded
                                    : Icons.add_circle_outline_rounded,
                                color: liked ? p.accent : p.foreground,
                                size: 30,
                              ),
                              onPressed: () => showSaveToPlaylistSheet(
                                context,
                                appState: widget.appState,
                                track: track,
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 10),

                    if (isFullCover) ...[
                      const SizedBox(height: 18),
                      // Image 2 style: Waveform + Central Glowing Play/Pause + Time + Controls
                      StreamBuilder<Duration>(
                        stream: widget.appState.player.positionStream,
                        builder: (context, snap) {
                          final pos = snap.data ?? Duration.zero;
                          final dur = widget.appState.player.duration ?? track.duration;
                          final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                          final curMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);
                          final progress = (curMs / maxMs).clamp(0.0, 1.0);
                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                child: SizedBox(
                                  height: 76,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: _WaveformPainter(
                                            progress: progress,
                                            activeColor: p.accent,
                                            inactiveColor: p.foreground.withValues(alpha: 0.22),
                                            playing: widget.appState.isPlaying,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: widget.appState.togglePlayPause,
                                        child: Container(
                                          width: 68,
                                          height: 68,
                                          decoration: BoxDecoration(
                                            color: p.primary,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: p.accent.withValues(alpha: 0.45),
                                                blurRadius: 24,
                                                spreadRadius: 2,
                                              ),
                                            ],
                                          ),
                                          alignment: Alignment.center,
                                          child: widget.appState.isLoadingTrack
                                              ? SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.5,
                                                    color: p.primaryForeground,
                                                  ),
                                                )
                                              : Icon(
                                                  widget.appState.isPlaying
                                                      ? Icons.pause_rounded
                                                      : Icons.play_arrow_rounded,
                                                  size: 38,
                                                  color: p.primaryForeground,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${_fmt(pos)} / ${_fmt(dur)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.mutedForeground,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                                    activeTrackColor: p.accent,
                                    inactiveTrackColor: p.foreground.withValues(alpha: 0.16),
                                    thumbColor: p.accent,
                                  ),
                                  child: Slider(
                                    value: curMs,
                                    max: maxMs,
                                    onChanged: (val) => widget.appState.seek(
                                      Duration(milliseconds: val.round()),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _dotButton(
                              icon: Icons.shuffle_rounded,
                              active: widget.appState.isShuffle,
                              p: p,
                              onTap: widget.appState.toggleShuffle,
                            ),
                            IconButton(
                              icon: Icon(Icons.skip_previous_rounded,
                                  size: 36, color: p.foreground),
                              onPressed: widget.appState.previous,
                            ),
                            IconButton(
                              icon: Icon(
                                liked ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                                color: liked ? p.accent : p.foreground,
                                size: 28,
                              ),
                              onPressed: () => showSaveToPlaylistSheet(
                                context,
                                appState: widget.appState,
                                track: track,
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.skip_next_rounded,
                                  size: 36, color: p.foreground),
                              onPressed: widget.appState.next,
                            ),
                            _dotButton(
                              icon: widget.appState.repeatMode == PlaybackRepeatMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                              active: widget.appState.repeatMode != PlaybackRepeatMode.off,
                              p: p,
                              onTap: widget.appState.cycleRepeatMode,
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // Thin Spotify Scrubber
                      StreamBuilder<Duration>(
                        stream: widget.appState.player.positionStream,
                        builder: (context, snap) {
                          final pos = snap.data ?? Duration.zero;
                          final dur = widget.appState.player.duration ?? track.duration;
                          final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                          final curMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Column(
                              children: [
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3,
                                    thumbShape:
                                        const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                                    overlayShape:
                                        const RoundSliderOverlayShape(overlayRadius: 12),
                                    activeTrackColor: p.progressBar,
                                    inactiveTrackColor: p.foreground.withValues(alpha: 0.22),
                                    thumbColor: p.progressBar,
                                  ),
                                  child: Slider(
                                    value: curMs,
                                    max: maxMs,
                                    onChanged: (val) => widget.appState.seek(
                                      Duration(milliseconds: val.round()),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(_fmt(pos),
                                          style: TextStyle(
                                              fontSize: 11.5, color: p.mutedForeground)),
                                      Text(_fmt(dur),
                                          style: TextStyle(
                                              fontSize: 11.5, color: p.mutedForeground)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 8),

                      // Spotify Transport Row (White circle Play button + green active dots)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _dotButton(
                              icon: Icons.shuffle_rounded,
                              active: widget.appState.isShuffle,
                              p: p,
                              onTap: widget.appState.toggleShuffle,
                            ),
                            IconButton(
                              icon: Icon(Icons.skip_previous_rounded,
                                  size: 42, color: p.foreground),
                              onPressed: widget.appState.previous,
                            ),
                            GestureDetector(
                              onTap: widget.appState.togglePlayPause,
                              child: Container(
                                width: 66,
                                height: 66,
                                decoration: BoxDecoration(
                                  color: p.primary,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: widget.appState.isLoadingTrack
                                    ? SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: p.primaryForeground,
                                        ),
                                      )
                                    : Icon(
                                        widget.appState.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 38,
                                        color: p.primaryForeground,
                                      ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.skip_next_rounded,
                                  size: 42, color: p.foreground),
                              onPressed: widget.appState.next,
                            ),
                            _dotButton(
                              icon: widget.appState.repeatMode == PlaybackRepeatMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                              active: widget.appState.repeatMode != PlaybackRepeatMode.off,
                              p: p,
                              onTap: widget.appState.cycleRepeatMode,
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Utility row: EQ, Sleep, Speed, Queue
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(Icons.equalizer_rounded,
                                color: widget.appState.eqEnabled
                                    ? p.accent
                                    : p.mutedForeground),
                            tooltip: 'Equalizer',
                            onPressed: () => _showEqualizerSheet(context, p),
                          ),
                          IconButton(
                            icon: Icon(Icons.bedtime_outlined,
                                color: (widget.appState.sleepRemaining != null ||
                                        widget.appState.sleepAfterTrack)
                                    ? p.accent
                                    : p.mutedForeground),
                            tooltip: 'Sleep Timer',
                            onPressed: () => _showSleepSheet(context, p),
                          ),
                          TextButton(
                            onPressed: () => _showSpeedSheet(context, p),
                            child: Text(
                              '${widget.appState.playbackSpeed.toStringAsFixed(2)}x',
                              style: TextStyle(
                                color: widget.appState.playbackSpeed != 1.0
                                    ? p.accent
                                    : p.mutedForeground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.queue_music_rounded,
                                color: p.mutedForeground),
                            tooltip: 'Queue',
                            onPressed: () => _showQueueSheet(context, p),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Embedded Lyrics Preview Card (adapts cleanly to Light & Dark modes)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: GestureDetector(
                        onTap: () => _openFullLyrics(p),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: tint != null
                                ? Color.lerp(
                                    p.elevatedSurface,
                                    tint,
                                    isLight ? 0.16 : 0.42,
                                  )!
                                : p.elevatedSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border, width: 0.6),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Lyrics',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: p.foreground,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: p.foreground.withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('Expand',
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: p.foreground)),
                                        const SizedBox(width: 4),
                                        Icon(Icons.open_in_full_rounded,
                                            size: 13, color: p.foreground),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _lyricsPreviewText(p),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ],
          ),
        );
      },
    );
  }

  Widget _lyricsPreviewText(WhisPalette p) {
    if (widget.appState.loadingLyrics) {
      return Text(
        'Loading synced lyrics...',
        style: TextStyle(color: p.mutedForeground, fontSize: 15, fontWeight: FontWeight.w600),
      );
    }
    final lyrics = widget.appState.currentLyrics;
    if (lyrics.synced.isNotEmpty) {
      final preview = lyrics.synced.take(4).map((l) => l.text).join('\n');
      return Text(
        preview,
        style: TextStyle(
          color: p.foreground,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1.45,
        ),
      );
    }
    if (lyrics.plain != null && lyrics.plain!.trim().isNotEmpty) {
      final lines = lyrics.plain!.trim().split('\n').take(4).join('\n');
      return Text(
        lines,
        style: TextStyle(
          color: p.foreground,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.45,
        ),
      );
    }
    return Text(
      'Tap to view or search lyrics',
      style: TextStyle(color: p.mutedForeground, fontSize: 14),
    );
  }

  Widget _dotButton({
    required IconData icon,
    required bool active,
    required WhisPalette p,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: active ? p.accent : p.mutedForeground, size: 24),
            const SizedBox(height: 3),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: active ? p.accent : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showQueueSheet(BuildContext context, WhisPalette p) {
    showModalBottomSheet(
      context: context,
      backgroundColor: p.popover,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.92,
        builder: (_, controller) => ListenableBuilder(
          listenable: widget.appState,
          builder: (_, _) {
            final q = widget.appState.queue;
            final cur = widget.appState.currentIndex;
            return Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.mutedForeground.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Up Next (${q.length})',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: p.foreground,
                              ),
                            ),
                            Text(
                              q.isEmpty
                                  ? 'Queue is empty'
                                  : 'Playing #${cur + 1} of ${q.length}',
                              style: TextStyle(fontSize: 12, color: p.mutedForeground),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Shuffle Queue',
                        icon: Icon(
                          Icons.shuffle_rounded,
                          size: 20,
                          color: widget.appState.isShuffle ? p.accent : p.mutedForeground,
                        ),
                        onPressed: widget.appState.toggleShuffle,
                      ),
                      if (q.length > 1)
                        TextButton(
                          onPressed: widget.appState.clearUpcomingQueue,
                          child: Text('Clear', style: TextStyle(color: p.accent)),
                        ),
                    ],
                  ),
                ),
                Divider(color: p.border, height: 1),
                Expanded(
                  child: q.isEmpty
                      ? Center(
                          child: Text(
                            'No songs in queue',
                            style: TextStyle(color: p.mutedForeground),
                          ),
                        )
                      : ReorderableListView.builder(
                          scrollController: controller,
                          itemCount: q.length,
                          onReorder: widget.appState.reorderQueue,
                          itemBuilder: (_, idx) {
                            final t = q[idx];
                            final isCurrent = idx == cur;
                            return ListTile(
                              key: ValueKey('q_${t.id}_$idx'),
                              leading: Stack(
                                alignment: Alignment.center,
                                children: [
                                  ArtworkImage(url: t.artUrl, size: 44, radius: 6, palette: p),
                                  if (isCurrent)
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Icon(Icons.equalizer_rounded, color: p.accent, size: 22),
                                    ),
                                ],
                              ),
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                                  color: isCurrent ? p.accent : p.foreground,
                                ),
                              ),
                              subtitle: Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: p.mutedForeground),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.close_rounded, size: 18, color: p.mutedForeground),
                                    onPressed: () => widget.appState.removeFromQueue(idx),
                                  ),
                                  ReorderableDragStartListener(
                                    index: idx,
                                    child: Icon(Icons.drag_handle_rounded, size: 20, color: p.mutedForeground),
                                  ),
                                ],
                              ),
                              onTap: () => widget.appState.jumpToQueueIndex(idx),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showSleepSheet(BuildContext context, WhisPalette p) {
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
            const ListTile(
              title: Text('Sleep Timer', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final mins in [15, 30, 45, 60])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$mins minutes'),
                onTap: () {
                  widget.appState.setSleepTimer(Duration(minutes: mins));
                  Navigator.pop(ctx);
                },
              ),
            ListTile(
              leading: const Icon(Icons.music_note_outlined),
              title: const Text('End of current track'),
              onTap: () {
                widget.appState.setSleepAfterTrack(true);
                Navigator.pop(ctx);
              },
            ),
            if (widget.appState.sleepRemaining != null || widget.appState.sleepAfterTrack)
              ListTile(
                leading: const Icon(Icons.cancel_outlined, color: Colors.redAccent),
                title: const Text('Cancel timer', style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  widget.appState.cancelSleepTimer();
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showSpeedSheet(BuildContext context, WhisPalette p) {
    showModalBottomSheet(
      context: context,
      backgroundColor: p.popover,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text('Playback Speed', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final speed in [0.75, 0.9, 1.0, 1.1, 1.25, 1.5])
              ListTile(
                title: Text('${speed}x'),
                trailing: widget.appState.playbackSpeed == speed
                    ? Icon(Icons.check, color: p.accent)
                    : null,
                onTap: () {
                  widget.appState.setPlaybackSpeed(speed);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showEqualizerSheet(BuildContext context, WhisPalette p) {
    const presets = <String, List<double>>{
      'Flat': [0, 0, 0, 0, 0],
      'Bass Boost': [6, 4.5, 0, 1, 2],
      'Vocal': [-2, 1, 5, 4, 1],
      'Electronic': [5.5, 3, -1, 3, 5.5],
      'Acoustic': [2.5, 1.5, 2, 2.5, 3],
      'Rock': [4.5, 2, -1, 2.5, 4.5],
      'Late Night': [3, 2, 1, -2, -3],
      'Podcast': [-3, 0, 4.5, 3.5, 0],
    };
    const bandLabels = ['60Hz', '230Hz', '910Hz', '3.6k', '14k'];

    showModalBottomSheet(
      context: context,
      backgroundColor: p.popover,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: widget.appState,
          builder: (_, _) {
            final enabled = widget.appState.eqEnabled;
            final gains = widget.appState.eqGains;
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.mutedForeground.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.equalizer_rounded, color: p.accent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Audio & Equalizer',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: p.foreground,
                              ),
                            ),
                            Text(
                              enabled
                                  ? '${widget.appState.eqPreset} • 5-Band Graphic EQ'
                                  : 'Equalizer bypassed',
                              style: TextStyle(fontSize: 12, color: p.mutedForeground),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Reset to Flat',
                        icon: Icon(Icons.refresh_rounded, color: p.mutedForeground, size: 20),
                        onPressed: () => widget.appState.applyEqPreset('Flat', [0, 0, 0, 0, 0]),
                      ),
                      Switch(
                        value: enabled,
                        activeThumbColor: p.accent,
                        onChanged: widget.appState.setEqEnabled,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Preset pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: presets.entries.map((e) {
                        final selected = widget.appState.eqPreset == e.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => widget.appState.applyEqPreset(e.key, e.value),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: selected ? p.accent : p.elevatedSurface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected ? p.accent : p.border,
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                e.key,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? (p.accent.computeLuminance() > 0.55
                                          ? Colors.black
                                          : Colors.white)
                                      : p.foreground,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Live Frequency Response Curve
                  Container(
                    height: 82,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: p.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border, width: 0.7),
                    ),
                    child: CustomPaint(
                      painter: _EqCurvePainter(
                        gains: gains,
                        accent: enabled ? p.accent : p.mutedForeground,
                        gridColor: p.border,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // 5 Vertical Fader Sliders
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    decoration: BoxDecoration(
                      color: p.surface.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.border, width: 0.7),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(5, (i) {
                        final g = gains[i];
                        final sign = g > 0 ? '+' : '';
                        return Expanded(
                          child: Column(
                            children: [
                              Text(
                                '$sign${g.toStringAsFixed(1)}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: enabled ? p.accent : p.mutedForeground,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SizedBox(
                                height: 140,
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 4,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 7,
                                      ),
                                      overlayShape: const RoundSliderOverlayShape(
                                        overlayRadius: 14,
                                      ),
                                      activeTrackColor: enabled ? p.accent : p.mutedForeground,
                                      inactiveTrackColor: p.elevatedSurface,
                                      thumbColor: enabled ? p.accent : p.mutedForeground,
                                    ),
                                    child: Slider(
                                      min: -10,
                                      max: 10,
                                      value: g,
                                      onChanged: enabled
                                          ? (v) => widget.appState.setEqBand(i, v)
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bandLabels[i],
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: p.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // BitChord-style Audio Engine quick toggles
                  Row(
                    children: [
                      Expanded(
                        child: _eqTogglePill(
                          icon: Icons.all_inclusive_rounded,
                          label: 'Gapless',
                          active: widget.appState.gaplessEnabled,
                          p: p,
                          onTap: () => widget.appState
                              .setGaplessEnabled(!widget.appState.gaplessEnabled),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _eqTogglePill(
                          icon: Icons.graphic_eq_rounded,
                          label: 'Normalize',
                          active: widget.appState.normalizationEnabled,
                          p: p,
                          onTap: () => widget.appState
                              .setNormalizationEnabled(!widget.appState.normalizationEnabled),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _eqTogglePill({
    required IconData icon,
    required String label,
    required bool active,
    required WhisPalette p,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.16) : p.elevatedSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? p.accent.withValues(alpha: 0.5) : p.border,
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: active ? p.accent : p.mutedForeground),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: active ? p.accent : p.foreground,
              ),
            ),
          ],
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

class _EqCurvePainter extends CustomPainter {
  final List<double> gains;
  final Color accent;
  final Color gridColor;

  _EqCurvePainter({
    required this.gains,
    required this.accent,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), gridPaint);

    if (gains.isEmpty) return;
    final pts = <Offset>[];
    for (var i = 0; i < gains.length; i++) {
      final x = gains.length == 1
          ? size.width / 2
          : (i / (gains.length - 1)) * size.width;
      final norm = (gains[i] / 10.0).clamp(-1.0, 1.0);
      final y = midY - norm * (size.height * 0.42);
      pts.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: 0.35),
          accent.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = accent
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final dotPaint = Paint()..color = accent;
    for (final pt in pts) {
      canvas.drawCircle(pt, 3.6, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter old) =>
      old.gains != gains || old.accent != accent;
}

class _WaveformPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final bool playing;

  _WaveformPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.playing,
  });

  static const _bars = [
    0.22, 0.45, 0.30, 0.72, 0.55, 0.88, 0.40, 0.65, 0.92, 0.50,
    0.35, 0.78, 0.60, 0.28, 0.84, 0.48, 0.70, 0.38, 0.62, 0.90,
    0.42, 0.76, 0.52, 0.34, 0.82, 0.64, 0.44, 0.74, 0.36, 0.58,
    0.86, 0.46, 0.68, 0.32, 0.54, 0.24,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final count = _bars.length;
    final step = size.width / count;
    final barW = (step * 0.48).clamp(2.0, 4.0);
    final centerGap = 42.0;

    for (var i = 0; i < count; i++) {
      final x = i * step + step / 2;
      if ((x - size.width / 2).abs() < centerGap) continue;
      final amp = _bars[i] * (size.height * 0.42) * (playing ? 1.0 : 0.72);
      final frac = i / count;
      final paint = Paint()
        ..color = frac <= progress ? activeColor : inactiveColor
        ..strokeWidth = barW
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, midY - amp), Offset(x, midY + amp), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter old) =>
      old.progress != progress || old.playing != playing || old.activeColor != activeColor;
}
