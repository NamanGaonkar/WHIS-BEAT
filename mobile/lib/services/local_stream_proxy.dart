import 'dart:async';
import 'dart:io';

class StreamEntry {
  final List<({String url, Map<String, String> headers, String mimeType, int? contentLength})>
      candidates;
  final DateTime createdAt;

  StreamEntry(this.candidates) : createdAt = DateTime.now();
}

/// Local 127.0.0.1 ranged HTTP stream proxy (mirrors desktop's ranged downloader).
/// ExoPlayer reads from localhost while Dart fetches ranges from YouTube CDN with matched headers.
class LocalStreamProxy {
  HttpServer? _server;
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  final Map<String, StreamEntry> _entries = {};

  int get port => _server?.port ?? 0;
  bool get isRunning => _server != null;

  Future<void> start() async {
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handleRequest, onError: (_) {});
  }

  void register(
    String videoId,
    List<({String url, Map<String, String> headers, String mimeType, int? contentLength})>
        candidates,
  ) {
    _entries[videoId] = StreamEntry(candidates);
  }

  String streamUrlFor(String videoId) {
    return 'http://127.0.0.1:$port/stream?id=${Uri.encodeQueryComponent(videoId)}';
  }

  Future<void> _handleRequest(HttpRequest req) async {
    final id = req.uri.queryParameters['id'];
    if (id == null || !_entries.containsKey(id)) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }

    final entry = _entries[id]!;
    final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);

    for (final c in entry.candidates) {
      try {
        final upstreamReq = await _http.getUrl(Uri.parse(c.url));
        c.headers.forEach((k, v) => upstreamReq.headers.set(k, v));
        if (rangeHeader != null) {
          upstreamReq.headers.set(HttpHeaders.rangeHeader, rangeHeader);
        } else if (c.contentLength != null) {
          upstreamReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-');
        }

        final upstreamRes = await upstreamReq.close();
        if (upstreamRes.statusCode >= 400) {
          await upstreamRes.drain<void>();
          continue;
        }

        req.response.statusCode = upstreamRes.statusCode;
        req.response.headers.set(HttpHeaders.contentTypeHeader, c.mimeType);
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');

        final contentRange =
            upstreamRes.headers.value(HttpHeaders.contentRangeHeader);
        if (contentRange != null) {
          req.response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
        }
        if (upstreamRes.contentLength >= 0) {
          req.response.contentLength = upstreamRes.contentLength;
        }

        await upstreamRes.pipe(req.response);
        return;
      } catch (_) {
        // Try next candidate
      }
    }

    try {
      req.response.statusCode = HttpStatus.badGateway;
      await req.response.close();
    } catch (_) {}
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _http.close(force: true);
  }
}
