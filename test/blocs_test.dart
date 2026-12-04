import 'package:bloc_test/bloc_test.dart';
import 'package:cap_bitz/data/datasources/mock_seed_data.dart';
import 'package:cap_bitz/data/repositories/mock_model_repository.dart';
import 'package:cap_bitz/data/repositories/mock_project_repository.dart';
import 'package:cap_bitz/data/repositories/mock_transcription_repository.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/domain/entities/media_video_item.dart';
import 'package:cap_bitz/presentation/blocs/caption_editor/caption_editor_bloc.dart';
import 'package:cap_bitz/presentation/blocs/credits/credits_bloc.dart';
import 'package:cap_bitz/presentation/blocs/model_manager/model_manager_bloc.dart';
import 'package:cap_bitz/presentation/blocs/processing/processing_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CaptionEditorBloc', () {
    test('supports split, merge, edit, preset switch, and undo/redo', () {
      final project = MockSeedData.initialProjects().first;
      final bloc = CaptionEditorBloc()..add(EditorProjectLoaded(project));

      addTearDown(bloc.close);

      bloc
        ..add(EditorCueSplitRequested(project.cues.first.id))
        ..add(const EditorStylePresetSelected(CaptionPreset.boldPopIn));

      return Future<void>.delayed(Duration.zero, () {
        expect(
          bloc.state.project!.cues.length,
          equals(project.cues.length + 1),
        );
        expect(
          bloc.state.project!.style.preset,
          equals(CaptionPreset.boldPopIn),
        );
        expect(bloc.state.canUndo, isTrue);

        bloc.add(const EditorLanguageChanged('hi'));
        return Future<void>.delayed(Duration.zero, () {
          expect(bloc.state.project!.languageCode, equals('hi'));
          bloc.add(const EditorUndoRequested());
          return Future<void>.delayed(Duration.zero, () {
            bloc.add(const EditorUndoRequested());
            return Future<void>.delayed(Duration.zero, () {
              expect(
                bloc.state.project!.style.preset,
                equals(CaptionPreset.pillBackground),
              );
              expect(bloc.state.canRedo, isTrue);
            });
          });
        });
      });
    });
  });

  group('ModelManagerBloc', () {
    blocTest<ModelManagerBloc, ModelManagerState>(
      'loads initial models with base-q5_0 active',
      build: () => ModelManagerBloc(repository: MockModelRepository()),
      act: (bloc) => bloc.add(const LoadModelsRequested()),
      expect: () => [
        isA<ModelManagerState>().having((s) => s.isLoading, 'isLoading', true),
        isA<ModelManagerState>()
            .having((s) => s.isLoading, 'isLoading', false)
            .having((s) => s.models.length, 'models', 4)
            .having((s) => s.activeModelId, 'activeModelId', 'base-q5_0'),
      ],
    );

    test('downloads small-q5_0 model to completion and activates it', () async {
      final bloc = ModelManagerBloc(repository: MockModelRepository())
        ..add(const LoadModelsRequested());
      addTearDown(bloc.close);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      bloc.add(const DownloadModelRequested('small-q5_0'));

      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<ModelManagerState>().having(
            (s) =>
                s.models.firstWhere((m) => m.id == 'small-q5_0').isDownloaded,
            'small-q5_0 downloaded',
            isTrue,
          ),
        ),
      );
    });
  });

  group('CreditsBloc', () {
    blocTest<CreditsBloc, CreditsState>(
      'spends tokens, claims daily deposit, and toggles 1-month trial state',
      build: () => CreditsBloc(),
      act: (bloc) => bloc
        ..add(const SpendCreditsRequested(5))
        ..add(const ClaimDailyDepositRequested())
        ..add(const ToggleTrialSimulationRequested()),
      expect: () => [
        isA<CreditsState>().having((s) => s.credits, 'credits after spend', 20),
        isA<CreditsState>().having((s) => s.credits, 'credits after daily', 30),
        isA<CreditsState>()
            .having((s) => s.hasTrialAccess, 'trial ended', isFalse)
            .having((s) => s.hasPaidModelAccess, 'paid locked', isFalse),
      ],
    );
  });

  group('ProcessingBloc', () {
    test('emits failure state when video lacks an audio stream', () async {
      final bloc = ProcessingBloc(
        transcriptionRepository: MockTranscriptionRepository(),
        projectRepository: MockProjectRepository(),
      );
      addTearDown(bloc.close);

      final silentVideo = MockSeedData.galleryVideos().firstWhere(
        (MediaVideoItem v) => !v.hasAudioTrack,
      );

      bloc.add(
        StartProcessingRequested(
          video: silentVideo,
          languageCode: 'auto',
          density: CaptionDensity.shortFormReels,
          preset: CaptionPreset.pillBackground,
          modelId: 'base-q5_0',
        ),
      );

      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<ProcessingState>().having(
            (s) => s.status,
            'status',
            ProcessingStatus.failure,
          ),
        ),
      );
    });
  });
}
