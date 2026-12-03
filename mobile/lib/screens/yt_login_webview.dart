import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/audio_engine.dart';

class ProviderWebLogin extends StatefulWidget {
  final String providerName;
  final String loginUrl;
  final Future<void> Function(String cookie) onCookieCaptured;
  final WhisAppState appState;

  const ProviderWebLogin({
    super.key,
    required this.providerName,
    required this.loginUrl,
    required this.onCookieCaptured,
    required this.appState,
  });

  @override
  State<ProviderWebLogin> createState() => _ProviderWebLoginState();
}

class _ProviderWebLoginState extends State<ProviderWebLogin> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _captured = false;
  String? _errorText;
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.loginUrl;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageStarted: (url) {
            if (mounted) setState(() => _currentUrl = url);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _currentUrl = url);
            _checkCookies(autoOnly: true);
          },
          onWebResourceError: (err) {
            if (mounted && err.isForMainFrame == true) {
              setState(() => _errorText = err.description);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.loginUrl));
  }

  static const _cookieChannel = MethodChannel('whis_beats/cookies');

  Future<String> _readNativeCookies() async {
    try {
      final ytMusic = await _cookieChannel.invokeMethod<String>(
            'getCookies',
            {'url': 'https://music.youtube.com'},
          ) ??
          '';
      final yt = await _cookieChannel.invokeMethod<String>(
            'getCookies',
            {'url': 'https://www.youtube.com'},
          ) ??
          '';
      final merged = <String, String>{};
      for (final raw in [yt, ytMusic]) {
        for (final part in raw.split(';')) {
          final idx = part.indexOf('=');
          if (idx > 0) {
            merged[part.substring(0, idx).trim()] = part.substring(idx + 1).trim();
          }
        }
      }
      return merged.entries.map((e) => '${e.key}=${e.value}').join('; ');
    } catch (_) {
      return '';
    }
  }

  Future<void> _checkCookies({bool autoOnly = false}) async {
    if (_captured) return;
    try {
      var cookieStr = await _readNativeCookies();
      if (cookieStr.isEmpty) {
        final raw = await _controller.runJavaScriptReturningResult('document.cookie');
        cookieStr = raw.toString();
        if (cookieStr.startsWith('"') && cookieStr.endsWith('"')) {
          cookieStr = cookieStr.substring(1, cookieStr.length - 1);
        }
      }

      final onYtMusic = _currentUrl.contains('music.youtube.com');
      final hasYtAuth =
          cookieStr.contains('SAPISID') || cookieStr.contains('__Secure-3PAPISID');

      if ((onYtMusic && hasYtAuth) || (!autoOnly && cookieStr.isNotEmpty)) {
        _captured = true;
        await widget.onCookieCaptured(cookieStr);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${widget.providerName} connected & syncing!')),
          );
          Navigator.pop(context, true);
        }
      } else if (!autoOnly && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Finish signing in first, or tap the key icon to paste cookie.'),
          ),
        );
      }
    } catch (_) {}
  }

  void _showPasteCookieDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18181D),
        title: Text('Paste ${widget.providerName} Cookie'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Paste Cookie header here...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final text = ctrl.text.trim();
              if (text.isNotEmpty) {
                await widget.onCookieCaptured(text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) Navigator.pop(context, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.appState.themeController.palette.accent;

    return Scaffold(
      backgroundColor: const Color(0xFF09090B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF09090B),
        title: Text('Sign in • ${widget.providerName}', style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Paste cookie manually',
            icon: const Icon(Icons.key_rounded),
            onPressed: _showPasteCookieDialog,
          ),
          TextButton(
            onPressed: () => _checkCookies(autoOnly: false),
            child: Text('Sync & Done', style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
          ),
        ],
        bottom: _progress < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _progress / 100.0,
                  minHeight: 3,
                  color: accent,
                ),
              )
            : null,
      ),
      body: _errorText != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.white54),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load sign-in page:\n$_errorText',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            setState(() => _errorText = null);
                            _controller.reload();
                          },
                          child: const Text('Retry'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: _showPasteCookieDialog,
                          child: const Text('Paste Cookie'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : WebViewWidget(controller: _controller),
    );
  }
}
