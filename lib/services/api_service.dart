import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/api_models.dart';

class ApiService {
  // Backend runs on a Lightning AI T4 studio. HTTPS + WSS are mandatory —
  // Lightning's edge terminates TLS and Flutter's WebSocket will refuse
  // an unencrypted ws:// upgrade against an https:// origin.
  static const String _baseUrl =
      'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
  static const String _wsUrl =
      'wss://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';

  WebSocketChannel? _wsChannel;
  final StreamController<LiveChunkResponse> _liveController =
      StreamController<LiveChunkResponse>.broadcast();

  Stream<LiveChunkResponse> get liveStream => _liveController.stream;

  Future<TranscriptResponse> transcribeFile(
    List<int> fileBytes,
    String fileName,
    String model, {
    String? authToken,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/transcribe');
    final request = http.MultipartRequest('POST', uri)
      ..fields['model'] = model
      ..files.add(
        http.MultipartFile.fromBytes('file', fileBytes, filename: fileName),
      );
    // Attach JWT so the backend's get_current_user resolves a real user,
    // otherwise the saved CollectedSample has user_id=NULL and never
    // shows up in /api/collections (which filters by user.id).
    if (authToken != null && authToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $authToken';
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return TranscriptResponse.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Transcription failed: ${response.statusCode}');
    }
  }

  Future<HealthResponse> healthCheck() async {
    final response = await http.get(Uri.parse('$_baseUrl/api/health'));
    if (response.statusCode == 200) {
      return HealthResponse.fromJson(jsonDecode(response.body));
    }
    throw Exception('Health check failed');
  }

  Future<Map<String, ModelInfo>> listModels() async {
    final response = await http.get(Uri.parse('$_baseUrl/api/models'));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final available = data['available'] as Map<String, dynamic>;
      final loaded = List<String>.from(data['loaded'] ?? []);
      return available.map((key, value) {
        final info = ModelInfo.fromJson(key, value as Map<String, dynamic>);
        return MapEntry(
          key,
          ModelInfo(
            id: info.id,
            description: info.description,
            language: info.language,
            loaded: loaded.contains(key),
          ),
        );
      });
    }
    throw Exception('Failed to load models');
  }

  void connectLive({String? authToken}) {
    // Backend reads the JWT from ?token=<jwt> (WebSockets can't reliably
    // carry Authorization headers from the Flutter client). Without it the
    // saved session row gets user_id=NULL and won't show up in the Library.
    final uri = (authToken != null && authToken.isNotEmpty)
        ? Uri.parse('$_wsUrl/api/live?token=${Uri.encodeQueryComponent(authToken)}')
        : Uri.parse('$_wsUrl/api/live');
    _wsChannel = WebSocketChannel.connect(uri);
    _wsChannel!.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message as String);
          _liveController.add(LiveChunkResponse.fromJson(data));
        } catch (_) {}
      },
      onError: (error) {
        _liveController.addError(error);
      },
      onDone: () {},
    );
  }

  void sendAudioChunk(Float32List audioData) {
    if (_wsChannel == null) return;
    // Backend (live.py) calls ws.receive_bytes() and parses raw float32 PCM
    // directly with np.frombuffer(data, dtype=np.float32).
    // Match Angular's behaviour: send the ArrayBuffer as binary, NOT JSON/base64.
    final bytes = audioData.buffer.asUint8List();
    _wsChannel!.sink.add(bytes);
  }

  void disconnectLive() {
    _wsChannel?.sink.close();
    _wsChannel = null;
  }

  void dispose() {
    disconnectLive();
    _liveController.close();
  }
}
