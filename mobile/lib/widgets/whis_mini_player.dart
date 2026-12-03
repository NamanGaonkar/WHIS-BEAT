import 'dart:ui';
import 'package:flutter/material.dart';
import '../screens/now_playing_screen.dart';
import '../services/audio_engine.dart';
import 'artwork_image.dart';

class WhisMiniPlayer extends StatelessWidget {
  final WhisAppState appState;

  const WhisMiniPlayer({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final track = appState.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final p = appState.themeController.palette;
    final blur = appState.themeController.blurEnabled;
    final isLight = p.brightness == Brightness.light;
    final tint = appState.themeController.coverTint;
    final pillBg = tint != null
        ? Color.lerp(
            isLight ? Colors.white : const Color(0xFF141418),
            tint,
            isLight ? 0.14 : 0.28,
          )!
            .withValues(alpha: blur ? 0.78 : 0.95)
        : (isLight ? Colors.white : const Color(0xFF16161C))
            .withValues(alpha: blur ? 0.80 : 0.96);

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 280),
            reverseTransitionDuration: const Duration(milliseconds: 240),
            pageBuilder: (_, _, _) => NowPlayingScreen(appState: appState),
            transitionsBuilder: (_, anim, _, child) {
              final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
              return FadeTransition(
                opacity: curved,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.18),
                    end: Offset.zero,
                  ).animate(curved),
                  child: child,
                ),
              );
            },
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: p.border, width: 0.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isLight ? 0.12 : 0.45),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: blur ? 26 : 0,
            sigmaY: blur ? 26 : 0,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Row(
              children: [
                // Circular artwork with subtle accent ring (BitChord style)
                Container(
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: p.accent.withValues(alpha: 0.85),
                      width: 1.5,
                    ),
                  ),
                  child: ArtworkImage(
                    url: track.artUrl,
                    size: 38,
                    radius: 19,
                    palette: p,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.foreground,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: p.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                if (appState.isLoadingTrack)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.accent,
                      ),
                    ),
                  )
                else
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      appState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: p.foreground,
                      size: 26,
                    ),
                    onPressed: appState.togglePlayPause,
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.fast_forward_rounded,
                    color: p.foreground,
                    size: 24,
                  ),
                  onPressed: appState.next,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
