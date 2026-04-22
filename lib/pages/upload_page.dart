import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:file_picker/file_picker.dart';
import '../theme/app_theme.dart';
import '../models/api_models.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class UploadPage extends StatefulWidget {
  final AuthService? auth;
  const UploadPage({super.key, this.auth});

  @override
  State<UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends State<UploadPage> {
  final ApiService _api = ApiService();

  PlatformFile? _selectedFile;
  String _selectedModel = 'whisper-v4';
  bool _isTranscribing = false;
  double _progress = 0;
  String? _error;
  TranscriptResponse? _result;
  bool _copied = false;

  // Only one model is registered in the backend (config.MODEL_REGISTRY).
  final _models = [
    {'value': 'whisper-v4', 'label': 'Whisper V4'},
  ];

  Future<void> _pickFile() async {
    HapticFeedback.selectionClick();
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'wav', 'm4a', 'ogg', 'flac'],
      withData: true,
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        _selectedFile = result.files.first;
        _error = null;
        _result = null;
      });
    }
  }

  Future<void> _transcribe() async {
    if (_selectedFile == null || _selectedFile!.bytes == null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isTranscribing = true;
      _progress = 0;
      _error = null;
      _result = null;
    });

    final progressSteps = [10, 25, 40, 55, 70, 85];
    Timer? progressTimer;
    int stepIndex = 0;
    progressTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (stepIndex < progressSteps.length) {
        setState(() => _progress = progressSteps[stepIndex] / 100);
        stepIndex++;
      } else {
        progressTimer?.cancel();
      }
    });

    try {
      final response = await _api.transcribeFile(
        _selectedFile!.bytes!.toList(),
        _selectedFile!.name,
        _selectedModel,
        authToken: widget.auth?.token,
      );
      progressTimer.cancel();
      HapticFeedback.mediumImpact();
      setState(() {
        _progress = 1.0;
        _result = response;
        _isTranscribing = false;
      });
    } catch (e) {
      progressTimer.cancel();
      setState(() {
        _error = e.toString();
        _isTranscribing = false;
        _progress = 0;
      });
    }
  }

  void _copyResult() {
    if (_result == null) return;
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: _result!.text));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildDropZone(),
              const SizedBox(height: 16),
              _buildModelSelector(),
              const SizedBox(height: 20),
              _buildTranscribeButton(),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                child: _isTranscribing
                    ? Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: _buildProgressBar(),
                      )
                    : const SizedBox.shrink(),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SizeTransition(
                    sizeFactor: anim,
                    axisAlignment: -1.0,
                    child: child,
                  ),
                ),
                child: _error != null
                    ? Padding(
                        key: const ValueKey('err'),
                        padding: const EdgeInsets.only(top: 16),
                        child: _buildError(),
                      )
                    : _result != null
                        ? Padding(
                            key: ValueKey('result-${_result!.hashCode}'),
                            padding: const EdgeInsets.only(top: 20),
                            child: _buildResult(),
                          )
                        : const SizedBox.shrink(key: ValueKey('none')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'Upload audio',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Drop a file and we\'ll transcribe it.',
          style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
        ),
      ],
    );
  }

  Widget _buildDropZone() {
    final hasFile = _selectedFile != null;
    final borderColor = hasFile
        ? AppColors.success.withValues(alpha: 0.5)
        : AppColors.borderSecondary;
    final bgColor = hasFile
        ? AppColors.bgSuccess.withValues(alpha: 0.3)
        : AppColors.bgSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: _pickFile,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 1.5),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: hasFile
                ? Column(
                    key: const ValueKey('selected'),
                    children: [
                      const Icon(LucideIcons.fileAudio,
                          color: AppColors.success, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        _selectedFile!.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatFileSize(_selectedFile!.size),
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textTertiary),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _pickFile,
                        child: const Text(
                          'Change file',
                          style: TextStyle(
                              color: AppColors.accentBlue, fontSize: 13),
                        ),
                      ),
                    ],
                  )
                : Column(
                    key: const ValueKey('empty'),
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.bgTertiary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderPrimary),
                        ),
                        child: const Icon(LucideIcons.upload,
                            color: AppColors.accentBlue, size: 24),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Tap to pick an audio file',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textBody,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'MP3 · WAV · M4A · OGG · FLAC',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildModelSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Model',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textTertiary,
              letterSpacing: 0.6,
            ),
          ),
        ),
        SegmentedButton<String>(
          segments: _models
              .map((m) => ButtonSegment<String>(
                    value: m['value']!,
                    label: Text(m['label']!),
                    icon: const Icon(LucideIcons.cpu, size: 14),
                  ))
              .toList(),
          selected: {_selectedModel},
          showSelectedIcon: false,
          onSelectionChanged: (s) {
            HapticFeedback.selectionClick();
            setState(() => _selectedModel = s.first);
          },
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return AppColors.bgAccentBlue;
              }
              return AppColors.bgSecondary;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return AppColors.accentBlue;
              }
              return AppColors.textTertiary;
            }),
            side: WidgetStateProperty.resolveWith((states) => BorderSide(
                color: states.contains(WidgetState.selected)
                    ? AppColors.accentBlue.withValues(alpha: 0.5)
                    : AppColors.borderPrimary)),
            shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12))),
          ),
        ),
      ],
    );
  }

  Widget _buildTranscribeButton() {
    final enabled = _selectedFile != null && !_isTranscribing;
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: enabled ? _transcribe : null,
        icon: _isTranscribing
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(LucideIcons.sparkles, size: 18),
        label: Text(_isTranscribing ? 'Transcribing…' : 'Transcribe'),
        style: FilledButton.styleFrom(
          backgroundColor: enabled ? AppColors.accentBlue : AppColors.bgTertiary,
          foregroundColor: enabled ? Colors.white : AppColors.textMuted,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 8,
            backgroundColor: AppColors.bgTertiary,
            valueColor: const AlwaysStoppedAnimation(AppColors.accentBlue),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${(_progress * 100).toInt()}% — Processing audio…',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgError,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.alertCircle, color: AppColors.error, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 13, color: AppColors.error),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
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
                  child: Row(
                    children: [
                      Icon(LucideIcons.checkCircle,
                          color: AppColors.success, size: 16),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Result',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildCopyButton(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _result!.text,
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textBody,
                height: 1.6,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _badge(LucideIcons.cpu, _result!.model, AppColors.accentBlue,
                    AppColors.bgAccentBlue),
                _badge(
                  _result!.speechType.toLowerCase() == 'whispered'
                      ? LucideIcons.volumeX
                      : LucideIcons.volume2,
                  _result!.speechType,
                  _result!.speechType.toLowerCase() == 'whispered'
                      ? AppColors.orange
                      : AppColors.success,
                  _result!.speechType.toLowerCase() == 'whispered'
                      ? AppColors.bgOrange
                      : AppColors.bgSuccess,
                ),
                _badge(LucideIcons.clock,
                    '${_result!.processingTime.toStringAsFixed(2)}s',
                    AppColors.orange, AppColors.bgOrange),
                _badge(
                    LucideIcons.target,
                    '${(_result!.confidence * 100).toStringAsFixed(0)}%',
                    AppColors.success,
                    AppColors.bgConfidence),
                if (_result!.audioMetadata != null) ...[
                  _badge(
                    LucideIcons.timer,
                    '${_result!.audioMetadata!.duration.toStringAsFixed(1)}s',
                    AppColors.textSecondary,
                    AppColors.bgTertiary,
                  ),
                  _badge(
                    LucideIcons.activity,
                    'CPPS ${_result!.audioMetadata!.cpps.toStringAsFixed(1)} dB',
                    AppColors.textSecondary,
                    AppColors.bgTertiary,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyButton() {
    return GestureDetector(
      onTap: _copyResult,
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
            Icon(
              _copied ? LucideIcons.checkCircle : LucideIcons.copy,
              size: 13,
              color: _copied ? AppColors.success : AppColors.textTertiary,
            ),
            const SizedBox(width: 6),
            Text(
              _copied ? 'Copied' : 'Copy',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _copied ? AppColors.success : AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(IconData icon, String text, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
