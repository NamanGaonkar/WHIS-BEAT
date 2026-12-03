import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/explore_screen.dart';
import 'screens/home_screen.dart';
import 'screens/library_screen.dart';
import 'screens/radio_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'services/audio_engine.dart';
import 'theme/whis_theme.dart';
import 'widgets/whis_mini_player.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF09090B),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final themeController = WhisThemeController();
  final appState = WhisAppState(themeController: themeController);

  // Start UI immediately — never block first frame on AudioService/network!
  runApp(WhisBeatsApp(appState: appState));
  appState.init();
}

class WhisBeatsApp extends StatelessWidget {
  final WhisAppState appState;

  const WhisBeatsApp({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState.themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'WHIS BEATS',
          debugShowCheckedModeBanner: false,
          theme: appState.themeController.themeData,
          themeAnimationDuration: Duration.zero,
          home: WhisShell(appState: appState),
        );
      },
    );
  }
}

class WhisShell extends StatefulWidget {
  final WhisAppState appState;

  const WhisShell({super.key, required this.appState});

  @override
  State<WhisShell> createState() => _WhisShellState();
}

class _WhisShellState extends State<WhisShell> {
  int _tab = 0;

  static const _navItems = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Explore'),
    (Icons.sensors_rounded, Icons.sensors_rounded, 'Radio'),
    (Icons.library_music_outlined, Icons.library_music_rounded, 'Library'),
    (Icons.search_rounded, Icons.search_rounded, 'Search'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.appState, widget.appState.themeController]),
      builder: (context, _) {
        final p = widget.appState.themeController.palette;
        final blur = widget.appState.themeController.blurEnabled;
        final isLight = p.brightness == Brightness.light;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: p.background,
            systemNavigationBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
          ),
        );
        final pages = [
          HomeScreen(
            appState: widget.appState,
            onOpenSettings: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  backgroundColor: p.background,
                  appBar: AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    title: Text(
                      'Settings',
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.foreground),
                    ),
                    centerTitle: true,
                    iconTheme: IconThemeData(color: p.foreground),
                  ),
                  body: SettingsScreen(appState: widget.appState),
                ),
              ),
            ),
          ),
          ExploreScreen(appState: widget.appState),
          RadioScreen(appState: widget.appState),
          LibraryScreen(appState: widget.appState),
          SearchScreen(appState: widget.appState),
        ];

        return Scaffold(
          backgroundColor: p.background,
          extendBody: true,
          body: Stack(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.02, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: pages[_tab],
                ),
              ),
              // BitChord-style floating pill Mini-Player + floating pill 5-tab Bottom Bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      WhisMiniPlayer(appState: widget.appState),
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: (isLight ? Colors.white : const Color(0xFF141418))
                              .withValues(alpha: blur ? 0.78 : 0.96),
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(color: p.border, width: 0.8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isLight ? 0.12 : 0.5),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: blur ? 26 : 0,
                            sigmaY: blur ? 26 : 0,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: List.generate(_navItems.length, (idx) {
                                final (icon, activeIcon, label) = _navItems[idx];
                                final selected = _tab == idx;
                                return Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => _tab = idx),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(vertical: 7),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? p.accent.withValues(alpha: 0.18)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(28),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            selected ? activeIcon : icon,
                                            size: 22,
                                            color: selected
                                                ? p.foreground
                                                : p.mutedForeground,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? p.foreground
                                                  : p.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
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
}
