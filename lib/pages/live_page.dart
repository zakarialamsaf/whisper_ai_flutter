import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:record/record.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/waveform_painter.dart';

class LivePage extends StatefulWidget {
  final bool isModal;
  final AuthService? auth;
  const LivePage({super.key, this.isModal = false, this.auth});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with TickerProviderStateMixin {
  final ApiService _api = ApiService();
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String _transcript = '';
  String _speechType = 'idle';
  bool _copied = false;
  StreamSubscription? _liveSub;
  StreamSubscription<Uint8List>? _micSub;

  late AnimationController _rippleController;
  late AnimationController _blinkController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  @override
  void dispose() {
    _stopRecording();
    _rippleController.dispose();
    _blinkController.dispose();
    _recorder.dispose();
    _api.dispose();
    super.dispose();
  }

  /// Convert a raw PCM16-LE byte buffer to normalised Float32 (-1.0 .. 1.0).
  /// The backend's `/api/live` handler reads float32 via
  /// `np.frombuffer(data, dtype=np.float32)`, so we must match that shape.
  Float32List _pcm16ToFloat32(Uint8List bytes) {
    // Reinterpret the byte buffer as Int16 little-endian samples.
    // Use ByteData so we don't depend on alignment of the underlying buffer.
    final sampleCount = bytes.lengthInBytes ~/ 2;
    final bd = ByteData.sublistView(bytes);
    final out = Float32List(sampleCount);
    for (var i = 0; i < sampleCount; i++) {
      out[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return out;
  }

  Future<void> _startRecording() async {
    // Ask for mic permission up-front. If the user denies, surface it.
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission denied')),
        );
      }
      return;
    }

    HapticFeedback.heavyImpact();
    setState(() {
      _isRecording = true;
      _speechType = 'listening';
    });
    _rippleController.repeat();
    _blinkController.repeat(reverse: true);

    // Subscribe to server chunks BEFORE we start streaming mic data.
    // Pass the JWT so the backend can attach user_id to the saved session.
    _api.connectLive(authToken: widget.auth?.token);
    _liveSub = _api.liveStream.listen((chunk) {
      if (!mounted) return;
      final incoming = chunk.text;
      if (incoming.isEmpty) return;
      setState(() {
        // Ensure a single space between chunks so words don't glue together.
        // Skip the separator when the existing transcript already ends with
        // whitespace or the new chunk starts with punctuation/whitespace.
        final needsSep = _transcript.isNotEmpty &&
            !_transcript.endsWith(' ') &&
            !_transcript.endsWith('\n') &&
            !RegExp(r'^[\s.,!?;:)\]}]').hasMatch(incoming);
        _transcript += (needsSep ? ' ' : '') + incoming;
        if (chunk.speechType.isNotEmpty) {
          _speechType = chunk.speechType;
        }
      });
    }, onError: (_) {});

    // Start a live PCM16 stream at 16 kHz mono — the backend's fixed sample rate.
    try {
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        // autoGain / echoCancel defaults are fine for speech.
      ));

      _micSub = stream.listen(
        (pcm16Bytes) {
          if (!_isRecording) return;
          final float32 = _pcm16ToFloat32(pcm16Bytes);
          _api.sendAudioChunk(float32);
        },
        onError: (e) {
          debugPrint('Mic stream error: $e');
        },
      );
    } catch (e) {
      debugPrint('startStream failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Microphone error: $e')),
        );
      }
      await _stopRecording();
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) {
      // Idempotent — safe to call from dispose() even if never started.
      _liveSub?.cancel();
      _micSub?.cancel();
      _api.disconnectLive();
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _isRecording = false;
      _speechType = 'idle';
    });
    _rippleController.stop();
    _rippleController.reset();
    _blinkController.stop();
    _blinkController.reset();

    await _micSub?.cancel();
    _micSub = null;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}

    await _liveSub?.cancel();
    _liveSub = null;
    _api.disconnectLive();
  }

  void _toggleRecording() {
    if (_isRecording) {
      _stopRecording();
    } else {
      _startRecording();
    }
  }

  void _clearTranscript() {
    HapticFeedback.selectionClick();
    setState(() {
      _transcript = '';
      _speechType = 'idle';
    });
  }

  void _copyTranscript() {
    if (_transcript.isEmpty) return;
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: _transcript));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildWaveformSection(),
              const SizedBox(height: 36),
              _buildMicButton(),
              const SizedBox(height: 20),
              _buildStatusChip(),
              const SizedBox(height: 24),
              _buildTranscriptSection(),
              const SizedBox(height: 16),
              _buildModelInfo(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );

    if (!widget.isModal) return body;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(LucideIcons.chevronDown, size: 24),
          onPressed: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop();
          },
        ),
        title: const Text(
          'Recorder',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.bg),
        child: SafeArea(child: body),
      ),
    );
  }

  Widget _buildHeader() {
    if (widget.isModal) {
      // Modal already has the app bar title, keep header minimal
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _isRecording
            ? _buildRecordingBadge()
            : const SizedBox(
                key: ValueKey('idle-sub'),
                height: 0,
              ),
      );
    }
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Flexible(
              child: Text(
                'Live Transcription',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_isRecording) ...[
              const SizedBox(width: 10),
              _buildRecordingBadge(),
            ],
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Speak into your microphone for real-time transcription',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
        ),
      ],
    );
  }

  Widget _buildRecordingBadge() {
    return Container(
      key: const ValueKey('rec-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _blinkController,
            builder: (context, _) => Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.error.withValues(alpha: _blinkController.value),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'RECORDING',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.error,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaveformSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: WaveformWidget(isActive: _isRecording, height: 96),
    );
  }

  Widget _buildMicButton() {
    const baseSize = 108.0;
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 3 concentric pulsing rings when recording
          if (_isRecording)
            for (int i = 0; i < 3; i++)
              AnimatedBuilder(
                animation: _rippleController,
                builder: (context, _) {
                  final phase = ((_rippleController.value + i / 3) % 1.0);
                  final size = baseSize + phase * 120;
                  final opacity = (1.0 - phase).clamp(0.0, 1.0) * 0.6;
                  return Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: opacity),
                        width: 2,
                      ),
                    ),
                  );
                },
              ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _toggleRecording,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                width: baseSize,
                height: baseSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _isRecording ? AppGradients.record : null,
                  color: _isRecording ? null : AppColors.bgSecondary,
                  border: Border.all(
                    color: _isRecording
                        ? AppColors.error.withValues(alpha: 0.6)
                        : AppColors.borderSecondary,
                    width: 2,
                  ),
                  boxShadow: _isRecording
                      ? AppShadows.glow(AppColors.error)
                      : [
                          BoxShadow(
                            color: AppColors.accentBlue.withValues(alpha: 0.15),
                            blurRadius: 20,
                          ),
                        ],
                ),
                child: Icon(
                  _isRecording ? LucideIcons.square : LucideIcons.mic,
                  color: _isRecording ? Colors.white : AppColors.accentBlue,
                  size: _isRecording ? 32 : 38,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip() {
    Color color;
    Color bgColor;
    String label;
    IconData icon;
    switch (_speechType) {
      case 'whispered':
        color = AppColors.orange;
        bgColor = AppColors.bgOrange;
        label = 'Whispered detected';
        icon = LucideIcons.volumeX;
        break;
      case 'normal':
        color = AppColors.success;
        bgColor = AppColors.bgSuccess;
        label = 'Normal detected';
        icon = LucideIcons.volume2;
        break;
      case 'listening':
        color = AppColors.accentBlue;
        bgColor = AppColors.bgAccentBlue;
        label = 'Listening...';
        icon = LucideIcons.ear;
        break;
      default:
        color = AppColors.textSecondary;
        bgColor = AppColors.bgTertiary;
        label = 'Tap the mic to start';
        icon = LucideIcons.mic;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.2),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: Container(
        key: ValueKey(_speechType),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTranscriptSection() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.bgResultHeader,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(
                  child: Text(
                    'Transcript',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _actionButton(
                      icon: _copied ? LucideIcons.checkCircle : LucideIcons.copy,
                      label: _copied ? 'Copied' : 'Copy',
                      color: _copied ? AppColors.success : AppColors.textTertiary,
                      onTap: _copyTranscript,
                    ),
                    const SizedBox(width: 6),
                    _actionButton(
                      icon: LucideIcons.trash2,
                      label: 'Clear',
                      color: AppColors.textTertiary,
                      onTap: _clearTranscript,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 160),
            padding: const EdgeInsets.all(16),
            child: _transcript.isEmpty
                ? Text(
                    _isRecording
                        ? 'Listening for speech...'
                        : 'Transcription will appear here...',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                    ),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _transcript,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textBody,
                            height: 1.6,
                          ),
                        ),
                      ),
                      if (_isRecording)
                        AnimatedBuilder(
                          animation: _blinkController,
                          builder: (context, _) {
                            return Opacity(
                              opacity: _blinkController.value,
                              child: Container(
                                width: 2,
                                height: 18,
                                margin: const EdgeInsets.only(left: 2),
                                color: AppColors.accentBlue,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderPrimary),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 6,
        children: [
          _infoPill('Whisper V4', AppColors.accentBlue),
          _infoPill('~120ms latency', AppColors.orange),
          _infoPill('EN', AppColors.success),
        ],
      ),
    );
  }

  Widget _infoPill(String text, Color color) {
    return Text(
      text,
      style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.bgTertiary,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.borderSecondary),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}
