import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/caption_style_config.dart';
import '../../../domain/entities/media_video_item.dart';

enum GalleryFilterTab { all, reels, landscape }

sealed class ImportConfigEvent extends Equatable {
  const ImportConfigEvent();

  @override
  List<Object?> get props => [];
}

final class GalleryFilterChanged extends ImportConfigEvent {
  const GalleryFilterChanged(this.tab);
  final GalleryFilterTab tab;

  @override
  List<Object?> get props => [tab];
}

final class VideoSelected extends ImportConfigEvent {
  const VideoSelected(this.video);
  final MediaVideoItem video;

  @override
  List<Object?> get props => [video];
}

final class ImportConfigInitialized extends ImportConfigEvent {
  const ImportConfigInitialized({
    required this.video,
    required this.defaultLanguageCode,
    required this.defaultDensity,
    this.initialPreset,
  });

  final MediaVideoItem video;
  final String defaultLanguageCode;
  final CaptionDensity defaultDensity;
  final CaptionPreset? initialPreset;

  @override
  List<Object?> get props => [
    video,
    defaultLanguageCode,
    defaultDensity,
    initialPreset,
  ];
}

final class LanguageSelected extends ImportConfigEvent {
  const LanguageSelected(this.languageCode);
  final String languageCode;

  @override
  List<Object?> get props => [languageCode];
}

final class DensitySelected extends ImportConfigEvent {
  const DensitySelected(this.density);
  final CaptionDensity density;

  @override
  List<Object?> get props => [density];
}

final class PresetSelected extends ImportConfigEvent {
  const PresetSelected(this.preset);
  final CaptionPreset preset;

  @override
  List<Object?> get props => [preset];
}

final class ClearSelectionRequested extends ImportConfigEvent {
  const ClearSelectionRequested();
}

class ImportConfigState extends Equatable {
  const ImportConfigState({
    this.galleryTab = GalleryFilterTab.all,
    this.selectedVideo,
    this.languageCode = 'auto',
    this.density = CaptionDensity.shortFormReels,
    this.preset = CaptionPreset.pillBackground,
  });

  final GalleryFilterTab galleryTab;
  final MediaVideoItem? selectedVideo;
  final String languageCode;
  final CaptionDensity density;
  final CaptionPreset preset;

  ImportConfigState copyWith({
    GalleryFilterTab? galleryTab,
    MediaVideoItem? selectedVideo,
    bool clearVideo = false,
    String? languageCode,
    CaptionDensity? density,
    CaptionPreset? preset,
  }) {
    return ImportConfigState(
      galleryTab: galleryTab ?? this.galleryTab,
      selectedVideo: clearVideo ? null : (selectedVideo ?? this.selectedVideo),
      languageCode: languageCode ?? this.languageCode,
      density: density ?? this.density,
      preset: preset ?? this.preset,
    );
  }

  @override
  List<Object?> get props => [
    galleryTab,
    selectedVideo,
    languageCode,
    density,
    preset,
  ];
}

class ImportConfigBloc extends Bloc<ImportConfigEvent, ImportConfigState> {
  ImportConfigBloc() : super(const ImportConfigState()) {
    on<GalleryFilterChanged>(
      (e, emit) => emit(state.copyWith(galleryTab: e.tab)),
    );
    on<VideoSelected>(
      (e, emit) => emit(
        state.copyWith(
          selectedVideo: e.video,
          languageCode: e.video.suggestedLanguageCode,
        ),
      ),
    );
    on<ImportConfigInitialized>((e, emit) {
      final preferredLang = e.defaultLanguageCode.trim();
      emit(
        state.copyWith(
          selectedVideo: e.video,
          // Preserve explicit user defaults including 'auto' (Auto-Detect)
          // instead of overriding with a previously saved video language tag.
          languageCode: preferredLang.isEmpty
              ? e.video.suggestedLanguageCode
              : preferredLang,
          density: e.defaultDensity,
          preset: e.initialPreset,
        ),
      );
    });
    on<LanguageSelected>(
      (e, emit) => emit(state.copyWith(languageCode: e.languageCode)),
    );
    on<DensitySelected>((e, emit) => emit(state.copyWith(density: e.density)));
    on<PresetSelected>((e, emit) => emit(state.copyWith(preset: e.preset)));
    on<ClearSelectionRequested>(
      (e, emit) => emit(state.copyWith(clearVideo: true)),
    );
  }
}
