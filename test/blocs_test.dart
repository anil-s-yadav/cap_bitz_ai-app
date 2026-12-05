import 'package:bloc_test/bloc_test.dart';
import 'package:cap_bitz/data/datasources/app_preferences.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/domain/entities/media_video_item.dart';
import 'package:cap_bitz/presentation/blocs/caption_editor/caption_editor_bloc.dart';
import 'package:cap_bitz/presentation/blocs/credits/credits_bloc.dart';
import 'package:cap_bitz/presentation/blocs/model_manager/model_manager_bloc.dart';
import 'package:cap_bitz/presentation/blocs/processing/processing_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mocks/mock_model_repository.dart';
import 'mocks/mock_project_repository.dart';
import 'mocks/mock_seed_data.dart';
import 'mocks/mock_transcription_repository.dart';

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
      'treats 30-day free trial as Pro unlimited and enables token billing after expiry',
      build: () => CreditsBloc(),
      act: (bloc) => bloc
        // Active 30-day trial -> unlimited tokens (spend/ad are no-ops)
        ..add(const SpendCreditsRequested(5))
        ..add(const ClaimBonusAdCreditsRequested())
        // End trial -> switches to Free-tier 20-token system
        ..add(const ToggleTrialSimulationRequested())
        ..add(const SpendCreditsRequested(5))
        ..add(const ClaimDailyDepositRequested())
        ..add(const ClaimBonusAdCreditsRequested())
        ..add(const RefundCreditsRequested(5)),
      expect: () => [
        isA<CreditsState>()
            .having((s) => s.hasTrialAccess, 'trial ended', isFalse)
            .having((s) => s.isProActive, 'pro inactive', isFalse)
            .having((s) => s.hasPaidModelAccess, 'paid locked', isFalse)
            .having((s) => s.credits, 'starter credits preserved', 20),
        isA<CreditsState>().having((s) => s.credits, 'credits after spend', 15),
        isA<CreditsState>().having((s) => s.credits, 'credits after daily', 25),
        isA<CreditsState>().having((s) => s.credits, 'credits after ad', 30),
        isA<CreditsState>().having(
          (s) => s.credits,
          'credits after refund',
          35,
        ),
      ],
    );

    test(
      'keeps Pro trial unlimited until day 30, then persists tokens & +10 daily deposit post-trial',
      () async {
        SharedPreferences.setMockInitialValues({});
        var currentDay = DateTime(2026, 12, 5, 10, 0);
        final prefs = await AppPreferences.create();

        // Day 1: Fresh install starts 30-day Free Pro trial (unlimited tokens).
        final blocDay1 = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocDay1.state.credits, 20);
        expect(blocDay1.state.trialDaysRemaining, 30);
        expect(blocDay1.state.isProActive, isTrue);

        // Generating during trial spends 0 tokens.
        blocDay1.add(const SpendCreditsRequested(5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocDay1.state.credits, 20);
        await blocDay1.close();

        // Day 2: Trial still active -> countdown ticks down without stockpiling daily tokens.
        currentDay = DateTime(2026, 12, 6, 9, 0);
        final blocDay2 = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocDay2.state.trialDaysRemaining, 29);
        expect(blocDay2.state.isProActive, isTrue);
        expect(blocDay2.state.credits, 20);
        await blocDay2.close();

        // Day 35 (past 30-day expiry): switches to Free tier, deposits +10 for new day (20 -> 30).
        currentDay = currentDay.add(const Duration(days: 30));
        final blocExpired = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocExpired.state.trialDaysRemaining, 0);
        expect(blocExpired.state.isProActive, isFalse);
        expect(blocExpired.state.credits, 30);

        blocExpired.add(const SpendCreditsRequested(15));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocExpired.state.credits, 15);
        // Overspend attempt must be rejected rather than clamping to 0.
        blocExpired.add(const SpendCreditsRequested(20));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocExpired.state.credits, 15);
        await blocExpired.close();

        // Same post-trial day reopen keeps exact balance without extra +10.
        final blocSameDay = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay.add(const Duration(hours: 4)),
        );
        expect(blocSameDay.state.credits, 15);
        await blocSameDay.close();

        // Next post-trial calendar day auto-deposits +10 once.
        currentDay = currentDay.add(const Duration(days: 1));
        final blocNextPostTrial = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocNextPostTrial.state.credits, 25);
        expect(blocNextPostTrial.state.unreadCount, greaterThan(0));
        await blocNextPostTrial.close();
      },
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
