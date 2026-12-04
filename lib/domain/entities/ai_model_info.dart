import 'package:equatable/equatable.dart';

enum AiModelDownloadStatus { notDownloaded, downloading, downloaded, failed }

/// Represents a quantized Whisper GGML model managed by CapBitz AI.
class AiModelInfo extends Equatable {
  const AiModelInfo({
    required this.id,
    required this.fileName,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.sizeMb,
    required this.recommendedForIndic,
    this.isPaidPro = false,
    this.priceLabel,
    this.status = AiModelDownloadStatus.notDownloaded,
    this.progress = 0.0,
    this.downloadedMb = 0.0,
    this.localPath,
    this.errorMessage,
  });

  final String id;
  final String fileName;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final double sizeMb;
  final bool recommendedForIndic;
  final bool isPaidPro;
  final String? priceLabel;
  final AiModelDownloadStatus status;
  final double progress;
  final double downloadedMb;
  final String? localPath;
  final String? errorMessage;

  bool get isDownloaded => status == AiModelDownloadStatus.downloaded;
  bool get isDownloading => status == AiModelDownloadStatus.downloading;

  AiModelInfo copyWith({
    AiModelDownloadStatus? status,
    double? progress,
    double? downloadedMb,
    String? localPath,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiModelInfo(
      id: id,
      fileName: fileName,
      title: title,
      subtitle: subtitle,
      badgeLabel: badgeLabel,
      sizeMb: sizeMb,
      recommendedForIndic: recommendedForIndic,
      isPaidPro: isPaidPro,
      priceLabel: priceLabel,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedMb: downloadedMb ?? this.downloadedMb,
      localPath: localPath ?? this.localPath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    id,
    fileName,
    title,
    subtitle,
    badgeLabel,
    sizeMb,
    recommendedForIndic,
    isPaidPro,
    priceLabel,
    status,
    progress,
    downloadedMb,
    localPath,
    errorMessage,
  ];
}
