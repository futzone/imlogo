// Local HTTP server on 127.0.0.1: an MCP endpoint (Streamable HTTP transport, JSON responses) at /mcp,
// and a small REST API (/v1/audio/speech, OpenAI-compatible shape) for scripts.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:gapiring_core/native.dart';


/// Debug builds only: lets tooling switch settings and capture the window (GET /debug/shot?theme=light&script=kirill&page=0).
Future<List<int>> Function(Map<String, String> q)? debugScreenshot;

class SynthResult {
  final String path;
  final double seconds;
  final List<int> wav;
  SynthResult(this.path, this.seconds, this.wav);
}

abstract class TtsBackend {
  bool get ready;
  String get modelTitle;
  List<String> get voices;
  Future<SynthResult> synthesize(String text, Map<String, dynamic> style);
  Future<void> play(SynthResult r);
}

const _protocolVersions = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
const serverVersion = '1.0.2';

class LocalServer {
  final TtsBackend backend;
  HttpServer? _server;
  final _log = StreamController<String>.broadcast();
  LocalServer(this.backend);

  Stream<String> get log => _log.stream;
  bool get running => _server != null;
  int? get port => _server?.port;
  String get mcpUrl => 'http://127.0.0.1:$port/mcp';

  Future<void> start(int port) async {
    await stop();
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server!.listen(_handle);
    _log.add('Server ishga tushdi: http://127.0.0.1:$port');
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  bool _originOk(HttpRequest r) {
    final origin = r.headers.value('origin');
    if (origin == null) return true;
    final host = Uri.tryParse(origin)?.host ?? '';
    return host == 'localhost' || host == '127.0.0.1' || host == '[::1]' || host == '::1';
  }

  Future<void> _handle(HttpRequest r) async {
    final res = r.response;
    res.headers.set('Access-Control-Allow-Origin', 'http://localhost');
    try {
      if (!_originOk(r)) {
        res.statusCode = HttpStatus.forbidden;
        res.write('Forbidden origin');
        return;
      }
      final path = r.uri.path;
      if (kDebugMode && path == '/debug/shot' && debugScreenshot != null) {
        res.headers.contentType = ContentType('image', 'png');
        res.add(await debugScreenshot!(r.uri.queryParameters));
      } else if (path == '/health') {
        _json(res, {'ok': true, 'ready': backend.ready, 'model': backend.modelTitle, 'version': serverVersion});
      } else if (path == '/mcp' || path == '/mcp/') {
        await _mcp(r);
      } else if (path == '/v1/audio/speech' && r.method == 'POST') {
        final body = jsonDecode(await utf8.decodeStream(r)) as Map<String, dynamic>;
        final text = (body['input'] ?? body['text'] ?? '') as String;
        if (text.trim().isEmpty) {
          res.statusCode = 400;
          _json(res, {'error': 'input bo\'sh'});
          return;
        }
        final out = await backend.synthesize(text, body);
        res.headers.contentType = ContentType('audio', 'wav');
        res.add(out.wav);
        _log.add('REST: ${out.seconds.toStringAsFixed(1)} s audio');
      } else if (path == '/' ) {
        res.headers.contentType = ContentType.html;
        res.write('<h3>Gapiring local server</h3><p>MCP: <code>/mcp</code> &middot; REST: '
            '<code>POST /v1/audio/speech</code> &middot; <code>/health</code></p>');
      } else {
        res.statusCode = HttpStatus.notFound;
        res.write('Not found');
      }
    } catch (e) {
      try {
        res.statusCode = 500;
        _json(res, {'error': e.toString()});
      } catch (_) {}
    } finally {
      await res.close();
    }
  }

  void _json(HttpResponse res, Object body) {
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(body));
  }

  Future<void> _mcp(HttpRequest r) async {
    final res = r.response;
    if (r.method == 'GET') {
      // no server-initiated stream
      res.statusCode = HttpStatus.methodNotAllowed;
      return;
    }
    if (r.method == 'DELETE') {
      res.statusCode = HttpStatus.ok;
      return;
    }
    if (r.method != 'POST') {
      res.statusCode = HttpStatus.methodNotAllowed;
      return;
    }
    final raw = jsonDecode(await utf8.decodeStream(r));
    final batch = raw is List;
    final msgs = batch ? raw : [raw];
    final replies = <Map<String, dynamic>>[];
    for (final m in msgs) {
      final msg = (m as Map).cast<String, dynamic>();
      if (!msg.containsKey('id')) continue; // notification
      replies.add(await _rpc(msg));
    }
    if (replies.isEmpty) {
      res.statusCode = HttpStatus.accepted;
      return;
    }
    _json(res, batch ? replies : replies.first);
  }

  Future<Map<String, dynamic>> _rpc(Map<String, dynamic> m) async {
    final id = m['id'];
    final params = (m['params'] as Map?)?.cast<String, dynamic>() ?? {};
    Map<String, dynamic> ok(Object result) => {'jsonrpc': '2.0', 'id': id, 'result': result};
    Map<String, dynamic> err(int code, String msg) =>
        {'jsonrpc': '2.0', 'id': id, 'error': {'code': code, 'message': msg}};
    switch (m['method']) {
      case 'initialize':
        final asked = params['protocolVersion'] as String?;
        _log.add('MCP: ${(params['clientInfo'] as Map?)?['name'] ?? 'mijoz'} ulandi');
        return ok({
          'protocolVersion': _protocolVersions.contains(asked) ? asked : _protocolVersions.first,
          'capabilities': {
            'tools': {'listChanged': false}
          },
          'serverInfo': {'name': 'gapiring', 'title': 'Gapiring — o\'zbek TTS', 'version': serverVersion},
          'instructions': 'Gapiring turns Uzbek text (Latin or Cyrillic) into natural speech, fully offline on this '
              'computer. Use speak_aloud to say something to the user through the speakers, synthesize_speech to '
              'save a WAV file. Write numbers as digits or words; English words are read as written.',
        });
      case 'ping':
        return ok({});
      case 'tools/list':
        return ok({'tools': _tools});
      case 'tools/call':
        final name = params['name'] as String?;
        final args = (params['arguments'] as Map?)?.cast<String, dynamic>() ?? {};
        try {
          return ok(await _call(name, args));
        } on StyleError catch (e) {
          return ok(_textResult('Uslub xatosi: ${e.message}. list_voices_and_styles ni ko\'ring.', isError: true));
        } catch (e) {
          return ok(_textResult('Xato: $e', isError: true));
        }
      case 'resources/list':
        return ok({'resources': []});
      case 'prompts/list':
        return ok({'prompts': []});
      default:
        return err(-32601, 'Method not found: ${m['method']}');
    }
  }

  Map<String, dynamic> _textResult(String text, {bool isError = false}) => {
        'content': [
          {'type': 'text', 'text': text}
        ],
        'isError': isError,
      };

  Future<Map<String, dynamic>> _call(String? name, Map<String, dynamic> a) async {
    if (name == 'list_voices_and_styles') {
      return _textResult(const JsonEncoder.withIndent('  ').convert({
        'voices': {for (final v in backend.voices) v: v.startsWith('f') ? 'ayol ovozi' : 'erkak ovozi'},
        'roles_and_manners': roleManners,
        'pace': paceManners,
        'serious': 'narrator + article/news',
        'hesitant': 'assistant + $hesitantManners',
        'event_tags': events.keys.toList(),
        'model': backend.modelTitle,
      }));
    }
    if (name != 'speak_aloud' && name != 'synthesize_speech') {
      throw ArgumentError('Noma\'lum tool: $name');
    }
    if (!backend.ready) {
      return _textResult('Model hali yuklanmagan. Gapiring ilovasini oching va modelni o\'rnating.', isError: true);
    }
    final text = (a['text'] as String? ?? '').trim();
    if (text.isEmpty) return _textResult('text bo\'sh', isError: true);
    final out = await backend.synthesize(text, a);
    _log.add('MCP $name: ${out.seconds.toStringAsFixed(1)} s');
    if (name == 'speak_aloud') {
      await backend.play(out);
      return _textResult('Aytildi (${out.seconds.toStringAsFixed(1)} s). Fayl: ${out.path}');
    }
    final content = <Map<String, dynamic>>[
      {'type': 'text', 'text': 'WAV saqlandi: ${out.path} (${out.seconds.toStringAsFixed(1)} s, 24 kHz mono)'}
    ];
    if (a['include_audio'] == true) {
      content.add({'type': 'audio', 'mimeType': 'audio/wav', 'data': base64Encode(out.wav)});
    }
    return {'content': content, 'isError': false};
  }

  static final _styleProps = {
    'voice': {'type': 'string', 'description': 'f1 (ayol) yoki m1 (erkak). Default f1.', 'enum': ['f1', 'm1']},
    'role': {
      'type': 'string',
      'enum': roleManners.keys.toList(),
      'description': 'operator, assistant (default), assistant_formal, narrator (uzun matn), emotional',
    },
    'manner': {
      'type': 'string',
      'enum': manners.keys.toList(),
      'description': 'Uslub; rolga mos bo\'lishi kerak (list_voices_and_styles). narrator uchun janr: book/article/news/tale.',
    },
    'pace': {'type': 'string', 'enum': ['slow', 'fast']},
    'serious': {'type': 'boolean', 'description': 'narrator article/news jiddiy ohangda'},
    'hesitant': {'type': 'boolean', 'description': 'assistant jonli nutqdagi kichik ikkilanishlar bilan'},
  };

  static final _tools = [
    {
      'name': 'speak_aloud',
      'title': 'Ovoz chiqarib aytish',
      'description': 'Say Uzbek text out loud through this computer\'s speakers (offline Uzbek TTS). '
          'Supports [laugh] [pause] [breath] [sigh] tags.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'text': {'type': 'string', 'description': 'O\'zbekcha matn (lotin yoki kirill)'},
          ..._styleProps,
        },
        'required': ['text'],
      },
    },
    {
      'name': 'synthesize_speech',
      'title': 'Audio fayl yaratish',
      'description': 'Convert Uzbek text to a 24 kHz WAV file saved on this computer; returns the file path. '
          'Set include_audio to also get the audio inline (base64).',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'text': {'type': 'string', 'description': 'O\'zbekcha matn (lotin yoki kirill), istalgan uzunlikda'},
          ..._styleProps,
          'include_audio': {'type': 'boolean', 'description': 'Audio ma\'lumotni ham qaytarish (base64)'},
        },
        'required': ['text'],
      },
    },
    {
      'name': 'list_voices_and_styles',
      'title': 'Ovozlar va uslublar',
      'description': 'List the available voices, roles, manners, pace options and event tags.',
      'inputSchema': {'type': 'object', 'properties': {}},
    },
  ];
}
