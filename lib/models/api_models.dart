class AudioMetadata {
  final double amplitude;
  final double loudnessLufs;
  final double dbfs;
  final double duration;
  final int sampleRate;
  final double cppMean;
  final double cppStd;
  final double cpps;

  AudioMetadata({
    required this.amplitude,
    required this.loudnessLufs,
    required this.dbfs,
    required this.duration,
    required this.sampleRate,
    required this.cppMean,
    required this.cppStd,
    required this.cpps,
  });

  factory AudioMetadata.fromJson(Map<String, dynamic> json) {
    return AudioMetadata(
      amplitude: (json['amplitude'] ?? 0).toDouble(),
      loudnessLufs: (json['loudness_lufs'] ?? 0).toDouble(),
      dbfs: (json['dbfs'] ?? 0).toDouble(),
      duration: (json['duration'] ?? 0).toDouble(),
      sampleRate: (json['sample_rate'] ?? 16000) as int,
      cppMean: (json['cpp_mean'] ?? 0).toDouble(),
      cppStd: (json['cpp_std'] ?? 0).toDouble(),
      cpps: (json['cpps'] ?? 0).toDouble(),
    );
  }
}

class TranscriptResponse {
  final String text;
  final String language;
  final String model;
  final String speechType;
  final double processingTime;
  final double confidence;
  final AudioMetadata? audioMetadata;

  TranscriptResponse({
    required this.text,
    required this.language,
    required this.model,
    required this.speechType,
    required this.processingTime,
    required this.confidence,
    this.audioMetadata,
  });

  factory TranscriptResponse.fromJson(Map<String, dynamic> json) {
    return TranscriptResponse(
      text: json['text'] ?? '',
      language: json['language'] ?? 'en',
      model: json['model'] ?? '',
      speechType: json['speech_type'] ?? 'unknown',
      processingTime: (json['processing_time'] ?? 0).toDouble(),
      confidence: (json['confidence'] ?? 0).toDouble(),
      audioMetadata: json['audio_metadata'] != null
          ? AudioMetadata.fromJson(
              json['audio_metadata'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class LiveChunkResponse {
  final String text;
  final String speechType;
  final bool isFinal;

  LiveChunkResponse({
    required this.text,
    required this.speechType,
    required this.isFinal,
  });

  factory LiveChunkResponse.fromJson(Map<String, dynamic> json) {
    return LiveChunkResponse(
      text: json['text'] ?? '',
      speechType: json['speech_type'] ?? 'unknown',
      isFinal: json['is_final'] ?? false,
    );
  }
}

class HealthResponse {
  final String status;
  final List<String> modelsLoaded;

  HealthResponse({required this.status, required this.modelsLoaded});

  factory HealthResponse.fromJson(Map<String, dynamic> json) {
    return HealthResponse(
      status: json['status'] ?? 'unknown',
      modelsLoaded: List<String>.from(json['models_loaded'] ?? []),
    );
  }
}

class ModelInfo {
  final String id;
  final String description;
  final String language;
  final bool loaded;

  ModelInfo({
    required this.id,
    required this.description,
    required this.language,
    required this.loaded,
  });

  factory ModelInfo.fromJson(String id, Map<String, dynamic> json) {
    return ModelInfo(
      id: id,
      description: json['description'] ?? '',
      language: json['language'] ?? 'en',
      loaded: json['loaded'] ?? false,
    );
  }
}
