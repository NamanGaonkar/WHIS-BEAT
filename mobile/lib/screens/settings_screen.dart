import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/whis_theme.dart';
import '../widgets/color_wheel_dialog.dart';
import '../widgets/liquid_glass.dart';
import 'yt_login_webview.dart';

class SettingsScreen extends StatelessWidget {
  final WhisAppState appState;

  const SettingsScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    final tc = appState.themeController;
    final p = tc.palette;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          // Matches desktop STREAMING SERVICES section
          _sectionLabel('STREAMING SERVICES', p),
          _glassCard(
            p,
            Column(
              children: [
                _providerTile(
                  context,
                  p: p,
                  id: 'spotify',
                  name: 'Spotify',
                  icon: Icons.graphic_eq_rounded,
                  iconColor: const Color(0xFF9CA3AF),
                  loginUrl: 'https://accounts.spotify.com/login',
                ),
                _divider(p),
                _providerTile(
                  context,
                  p: p,
                  id: 'apple',
                  name: 'Apple Music',
                  icon: Icons.music_note_rounded,
                  iconColor: const Color(0xFFFA2D48),
                  loginUrl: 'https://music.apple.com/',
                ),
                _divider(p),
                _providerTile(
                  context,
                  p: p,
                  id: 'youtube',
                  name: 'YouTube Music',
                  icon: Icons.play_circle_filled_rounded,
                  iconColor: const Color(0xFFFF0033),
                  loginUrl:
                      'https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fmusic.youtube.com',
                ),
                _divider(p),
                ListTile(
                  leading: const Icon(Icons.dns_rounded, color: Color(0xFFA1A1AA)),
                  title: const Text('Subsonic / Navidrome',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    appState.subsonic.isConfigured
                        ? 'Connected: ${appState.subsonic.serverUrl}'
                        : 'Self-hosted music server (optional)',
                    style: TextStyle(fontSize: 12, color: p.mutedForeground),
                  ),
                  trailing: Text(
                    appState.subsonic.isConfigured ? 'Configured' : 'Sign in',
                    style: TextStyle(
                      color: appState.subsonic.isConfigured ? p.accent : p.mutedForeground,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () => _showSubsonicDialog(context, p),
                ),
                _divider(p),
                _providerTile(
                  context,
                  p: p,
                  id: 'deezer',
                  name: 'Deezer',
                  icon: Icons.equalizer_rounded,
                  iconColor: const Color(0xFFA238FF),
                  loginUrl: 'https://www.deezer.com/login',
                ),
                _divider(p),
                _providerTile(
                  context,
                  p: p,
                  id: 'tidal',
                  name: 'Tidal',
                  icon: Icons.diamond_outlined,
                  iconColor: const Color(0xFFE4E4E7),
                  loginUrl: 'https://login.tidal.com/',
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.download_for_offline_rounded, color: p.accent),
                  title: const Text('Import Playlist from Link',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Spotify, Apple Music, Deezer, Tidal, or YouTube',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () => _showImportDialog(context, p),
                ),
                _divider(p),
                SwitchListTile(
                  secondary: Icon(Icons.person_outline_rounded, color: p.mutedForeground),
                  title: const Text('Guest mode',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Stream YouTube Music without signing in',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  value: appState.guestMode,
                  activeThumbColor: p.accent,
                  onChanged: appState.setGuestMode,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _sectionLabel('LOCAL FILES', p),
          _glassCard(
            p,
            Column(
              children: [
                ListTile(
                  leading: Icon(Icons.folder_rounded, color: p.accent),
                  title: const Text('Music folders',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    appState.localTracks.isEmpty
                        ? 'Not configured • Tap to add folder & scan'
                        : '${appState.localTracks.length} local tracks (${appState.musicFolders.length} custom folder)',
                    style: TextStyle(fontSize: 12, color: p.mutedForeground),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () async {
                    final added = await appState.addMusicFolder();
                    if (!added) await appState.scanLocalLibrary();
                  },
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.audio_file_rounded, color: p.foreground),
                  title: const Text('Pick audio files'),
                  subtitle: const Text('Open MP3, FLAC, M4A, WAV, OGG directly'),
                  onTap: appState.pickLocalFiles,
                ),
                if (appState.localTracks.isNotEmpty || appState.musicFolders.isNotEmpty) ...[
                  _divider(p),
                  ListTile(
                    leading: Icon(Icons.delete_outline_rounded, color: p.danger),
                    title: Text(
                      'Remove local music',
                      style: TextStyle(color: p.danger, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Clear ${appState.localTracks.length} local track(s) & ${appState.musicFolders.length} folder(s)',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground),
                    ),
                    onTap: () async {
                      await appState.clearLocalTracks();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Cleared local music & folders')),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          _sectionLabel('APPEARANCE & iOS GLASS', p),
          _glassCard(
            p,
            Column(
              children: [
                ListTile(
                  leading: Icon(Icons.palette_outlined, color: p.foreground),
                  title: const Text('Theme'),
                  trailing: DropdownButton<WhisThemeMode>(
                    value: tc.mode,
                    underline: const SizedBox.shrink(),
                    dropdownColor: p.popover,
                    items: const [
                      DropdownMenuItem(
                        value: WhisThemeMode.adaptiveDark,
                        child: Text('Adaptive Dark'),
                      ),
                      DropdownMenuItem(
                        value: WhisThemeMode.adaptiveLight,
                        child: Text('Adaptive Light'),
                      ),
                    ],
                    onChanged: (mode) {
                      if (mode != null) tc.setMode(mode);
                    },
                  ),
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.layers_outlined, color: p.foreground),
                  title: const Text('Player Style'),
                  trailing: DropdownButton<PlayerStyle>(
                    value: tc.playerStyle,
                    underline: const SizedBox.shrink(),
                    dropdownColor: p.popover,
                    items: const [
                      DropdownMenuItem(
                          value: PlayerStyle.gradient, child: Text('Classic Gradient')),
                      DropdownMenuItem(
                          value: PlayerStyle.fullCover, child: Text('Full Cover')),
                    ],
                    onChanged: (style) {
                      if (style != null) tc.setPlayerStyle(style);
                    },
                  ),
                ),
                _divider(p),
                ListTile(
                  leading: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: tc.accentColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white54),
                    ),
                  ),
                  title: const Text('App Accent Color Wheel'),
                  subtitle: const Text('Pick any accent color'),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () async {
                    final chosen = await showDialog<Color>(
                      context: context,
                      builder: (_) => ColorWheelDialog(
                        initialColor: tc.accentColor,
                        palette: p,
                      ),
                    );
                    if (chosen != null) tc.setAccentColor(chosen);
                  },
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.download_for_offline_rounded, color: p.accent),
                  title: const Text('Import Playlist from Link',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Spotify, Apple Music, Deezer, Tidal, or YouTube',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () => _showImportDialog(context, p),
                ),
                _divider(p),
                SwitchListTile(
                  secondary: const Icon(Icons.blur_on_rounded),
                  title: const Text('iOS Frosted Glass Blur'),
                  subtitle: const Text('Translucent glass cards, mini-player & tab bar'),
                  value: tc.blurEnabled,
                  activeThumbColor: p.accent,
                  onChanged: tc.setBlurEnabled,
                ),
                _divider(p),
                ListTile(
                  leading: const Icon(Icons.format_size_rounded),
                  title: const Text('Lyrics Font Scale'),
                  subtitle: Slider(
                    min: 0.75,
                    max: 1.5,
                    divisions: 6,
                    value: tc.lyricsScale,
                    activeColor: p.accent,
                    label: '${tc.lyricsScale.toStringAsFixed(2)}x',
                    onChanged: tc.setLyricsScale,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _sectionLabel('PLAYBACK', p),
          _glassCard(
            p,
            Column(
              children: [
                ListTile(
                  leading: Icon(Icons.high_quality_rounded, color: p.accent),
                  title: const Text('Audio stream quality'),
                  subtitle: Text(appState.streamQuality.label,
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  trailing: DropdownButton<StreamQuality>(
                    value: appState.streamQuality,
                    underline: const SizedBox.shrink(),
                    dropdownColor: p.popover,
                    items: StreamQuality.values
                        .map((q) => DropdownMenuItem(
                              value: q,
                              child: Text(q.label),
                            ))
                        .toList(),
                    onChanged: (q) {
                      if (q != null) appState.setStreamQuality(q);
                    },
                  ),
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.download_for_offline_rounded, color: p.accent),
                  title: const Text('Import Playlist from Link',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Spotify, Apple Music, Deezer, Tidal, or YouTube',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () => _showImportDialog(context, p),
                ),
                _divider(p),
                SwitchListTile(
                  secondary: const Icon(Icons.all_inclusive_rounded),
                  title: const Text('Gapless playback'),
                  value: appState.gaplessEnabled,
                  activeThumbColor: p.accent,
                  onChanged: appState.setGaplessEnabled,
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.download_for_offline_rounded, color: p.accent),
                  title: const Text('Import Playlist from Link',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Spotify, Apple Music, Deezer, Tidal, or YouTube',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                  trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
                  onTap: () => _showImportDialog(context, p),
                ),
                _divider(p),
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_rounded),
                  title: const Text('Audio normalization'),
                  value: appState.normalizationEnabled,
                  activeThumbColor: p.accent,
                  onChanged: appState.setNormalizationEnabled,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _sectionLabel('SCROBBLING (OPTIONAL)', p),
          _glassCard(
            p,
            ListTile(
              leading: const Icon(Icons.history_edu_rounded),
              title: const Text('ListenBrainz'),
              subtitle: Text(
                appState.scrobbler.listenBrainzToken.isNotEmpty
                    ? (appState.scrobbler.enabled ? 'Active' : 'Paused')
                    : 'Optional: logs listening history to ListenBrainz.org',
                style: TextStyle(fontSize: 12, color: p.mutedForeground),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: p.mutedForeground),
              onTap: () => _showListenBrainzDialog(context, p),
            ),
          ),

          const SizedBox(height: 20),
          _sectionLabel('DEVELOPER & ABOUT', p),
          _glassCard(
            p,
            Column(
              children: [
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/images/logo.png', width: 38, height: 38),
                  ),
                  title: const Text('WHIS BEATS Mobile',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('v0.46.2 • Native Music Streaming & Local Playback'),
                ),
                _divider(p),
                ListTile(
                  leading: Icon(Icons.person_rounded, color: p.accent),
                  title: const Text('Lead Maintainer & Developer',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Naman Gaonkar',
                      style: TextStyle(fontSize: 13, color: p.mutedForeground)),
                ),
                _divider(p),
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: const Text('GitHub Repository'),
                  subtitle: Text('github.com/NamanGaonkar/WHIS-BEAT',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                ),
                _divider(p),
                ListTile(
                  leading: const Icon(Icons.public_rounded),
                  title: const Text('Portfolio & License'),
                  subtitle: Text('naman-gaonkar.vercel.app • GNU GPL-3.0-or-later',
                      style: TextStyle(fontSize: 12, color: p.mutedForeground)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _providerTile(
    BuildContext context, {
    required WhisPalette p,
    required String id,
    required String name,
    required IconData icon,
    required Color iconColor,
    required String loginUrl,
  }) {
    final connected = appState.isProviderConnected(id);
    final inUse = appState.activeService == id && !appState.guestMode;

    return ListTile(
      leading: Icon(icon, color: iconColor, size: 26),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: connected
          ? Text(
              id == 'youtube'
                  ? (appState.syncingYt
                      ? 'Syncing playlists...'
                      : 'In use • ${appState.ytPlaylists.length} playlists synced')
                  : 'Connected',
              style: TextStyle(fontSize: 12, color: p.mutedForeground),
            )
          : null,
      trailing: connected
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (id == 'youtube')
                  IconButton(
                    icon: Icon(Icons.sync_rounded, size: 20, color: p.accent),
                    tooltip: 'Sync YT Music playlists',
                    onPressed: appState.syncYouTubeLibrary,
                  ),
                IconButton(
                  icon: Icon(Icons.logout_rounded, size: 20, color: p.mutedForeground),
                  tooltip: 'Sign out',
                  onPressed: () => appState.signOutProvider(id),
                ),
                Icon(
                  inUse ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: inUse ? p.accent : p.mutedForeground,
                  size: 20,
                ),
              ],
            )
          : Text('Sign in',
              style: TextStyle(color: p.mutedForeground, fontWeight: FontWeight.w500)),
      onTap: () async {
        await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => ProviderWebLogin(
              providerName: name,
              loginUrl: loginUrl,
              appState: appState,
              onCookieCaptured: (cookie) => appState.setProviderCookie(id, cookie),
            ),
          ),
        );
      },
    );
  }

  Widget _divider(WhisPalette p) => Divider(color: p.border, height: 1, indent: 56);

  Widget _sectionLabel(String text, WhisPalette p) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: p.mutedForeground,
        ),
      ),
    );
  }

  Widget _glassCard(WhisPalette p, Widget child) {
    return LiquidGlassCard(
      palette: p,
      radius: 18,
      blurSigma: 20,
      child: child,
    );
  }

  void _showImportDialog(BuildContext context, WhisPalette p) {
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
                'Paste a Spotify, Apple Music, Deezer, Tidal, or YouTube Music playlist/album link:',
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
                        final pl = await appState.importPlaylistFromUrl(ctrl.text);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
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

  void _showSubsonicDialog(BuildContext context, WhisPalette p) {
    final urlCtrl = TextEditingController(text: appState.subsonic.serverUrl);
    final userCtrl = TextEditingController(text: appState.subsonic.username);
    final passCtrl = TextEditingController(text: appState.subsonic.password);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.popover,
        title: const Text('Subsonic / Navidrome'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(labelText: 'Server URL (https://...)'),
            ),
            TextField(
              controller: userCtrl,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              await appState.subsonic.save(urlCtrl.text, userCtrl.text, passCtrl.text);
              final ok = await appState.subsonic.ping();
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text(ok ? 'Subsonic connected!' : 'Saved, but server ping failed'),
                  ),
                );
              }
            },
            child: const Text('Save & Test'),
          ),
        ],
      ),
    );
  }

  void _showListenBrainzDialog(BuildContext context, WhisPalette p) {
    final tokenCtrl = TextEditingController(text: appState.scrobbler.listenBrainzToken);
    var enabled = appState.scrobbler.enabled;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: p.popover,
          title: const Text('ListenBrainz Scrobbling'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable scrobbling'),
                value: enabled,
                onChanged: (v) => setState(() => enabled = v),
              ),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(labelText: 'User Token'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                await appState.scrobbler.save(
                  token: tokenCtrl.text,
                  isEnabled: enabled,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
