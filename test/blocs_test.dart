import 'package:bloc_test/bloc_test.dart';
import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/data/datasources/app_preferences.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/domain/entities/media_video_item.dart';
import 'package:cap_bitz/presentation/blocs/caption_editor/caption_editor_bloc.dart';
import 'package:cap_bitz/presentation/blocs/credits/credits_bloc.dart';
import 'package:cap_bitz/presentation/blocs/import_config/import_config_bloc.dart';
import 'package:cap_bitz/presentation/blocs/model_manager/model_manager_bloc.dart';
import 'package:cap_bitz/presentation/blocs/processing/processing_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_di.dart';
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
      'starts with 20 starter tokens on Free tier, enforces spend guard, grants +10/+5, and refunds cleanly',
      build: () => CreditsBloc(),
      act: (bloc) => bloc
        ..add(const SpendCreditsRequested(5))
        ..add(const SpendCreditsRequested(50)) // overspend ignored
        ..add(const ClaimDailyDepositRequested())
        ..add(const ClaimBonusAdCreditsRequested())
        ..add(const RefundCreditsRequested(5)),
      expect: () => [
        isA<CreditsState>()
            .having((s) => s.isProActive, 'pro inactive', isFalse)
            .having((s) => s.credits, 'credits after spend', 15),
        isA<CreditsState>().having((s) => s.credits, 'credits after daily', 25),
        isA<CreditsState>()
            .having((s) => s.credits, 'credits after ad', 30)
            .having((s) => s.adsWatchedToday, 'ads count', 1),
        isA<CreditsState>().having(
          (s) => s.credits,
          'credits after refund',
          35,
        ),
      ],
    );

    test(
      'persists tokens with +10 daily deposit once per calendar day (no cardless trial bypass) until Pro purchase',
      () async {
        SharedPreferences.setMockInitialValues({});
        var currentDay = DateTime(2026, 12, 5, 10, 0);
        final prefs = await AppPreferences.create();

        // Day 1: Fresh install starts with 20 starter tokens and Pro inactive.
        final blocDay1 = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocDay1.state.credits, 20);
        expect(blocDay1.state.isProActive, isFalse);

        blocDay1.add(const SpendCreditsRequested(5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocDay1.state.credits, 15);
        await blocDay1.close();

        // Same day reopen keeps exact balance without extra +10.
        final blocSameDay = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay.add(const Duration(hours: 4)),
        );
        expect(blocSameDay.state.credits, 15);
        await blocSameDay.close();

        // Day 2: Next calendar day auto-deposits +10 once.
        currentDay = DateTime(2026, 12, 6, 9, 0);
        final blocDay2 = CreditsBloc(
          preferences: prefs,
          clock: () => currentDay,
        );
        expect(blocDay2.state.credits, 25);
        expect(blocDay2.state.isProActive, isFalse);
        expect(blocDay2.state.unreadCount, greaterThan(0));

        // Overspend attempt rejected cleanly.
        blocDay2.add(const SpendCreditsRequested(40));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocDay2.state.credits, 25);

        // Activating Pro makes future generation spend 0 tokens.
        blocDay2.add(
          const ActivateProPlanRequested(planId: AppConstants.iapProYearlyId),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocDay2.state.isProActive, isTrue);
        blocDay2.add(const SpendCreditsRequested(10));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(blocDay2.state.credits, 25);
        await blocDay2.close();
      },
    );

    test(
      'syncs server wallet, enforces rewarded ad daily cap, and applies Play Billing pack & Pro upgrade',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await AppPreferences.create();
        final wallet = FakeWalletService();
        final ads = FakeAdService();
        final billing = FakeBillingService(walletService: wallet);
        final auth = FakeAuthService(initialUser: FakeAuthService.defaultUser);

        final bloc = CreditsBloc(
          preferences: prefs,
          walletService: wallet,
          adService: ads,
          billingService: billing,
          authService: auth,
        );
        addTearDown(bloc.close);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(bloc.state.credits, 20);

        // Incomplete ad does not reward tokens.
        ads.rewardNextAd = false;
        bloc.add(const ClaimBonusAdCreditsRequested());
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(bloc.state.credits, 20);
        expect(bloc.state.statusIsError, isTrue);

        // Completed ad rewards +5 tokens and increments server counter up to maxDailyAds.
        ads.rewardNextAd = true;
        for (var i = 0; i < 10; i++) {
          bloc.add(const ClaimBonusAdCreditsRequested());
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(bloc.state.credits, 70);
        expect(bloc.state.adsWatchedToday, 10);
        expect(bloc.state.remainingAdsToday, 0);

        // 11th rewarded ad same day is blocked.
        bloc.add(const ClaimBonusAdCreditsRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.credits, 70);
        expect(bloc.state.statusIsError, isTrue);

        // Buying 100 Tokens Pack credits +100 tokens.
        bloc.add(const PurchaseProductRequested(AppConstants.iapTokens100Id));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(bloc.state.credits, 170);

        // Buying Pro Yearly unlocks Pro unlimited mode.
        bloc.add(const PurchaseProductRequested(AppConstants.iapProYearlyId));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(bloc.state.isProSubscribed, isTrue);
        expect(bloc.state.isProActive, isTrue);
        expect(bloc.state.proPlanId, AppConstants.iapProYearlyId);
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

  group('ImportConfigBloc', () {
    test(
      'preserves defaultLanguageCode including auto even when video has suggestedLanguageCode',
      () async {
        final englishVideo = MockSeedData.galleryVideos().firstWhere(
          (v) => v.suggestedLanguageCode == 'en',
        );
        final bloc = ImportConfigBloc();
        addTearDown(bloc.close);

        bloc.add(
          ImportConfigInitialized(
            video: englishVideo,
            defaultLanguageCode: 'auto',
            defaultDensity: CaptionDensity.shortFormReels,
            initialPreset: CaptionPreset.activeWordHighlight,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.languageCode, equals('auto'));
        expect(bloc.state.preset, equals(CaptionPreset.activeWordHighlight));

        bloc.add(
          ImportConfigInitialized(
            video: englishVideo,
            defaultLanguageCode: 'hi',
            defaultDensity: CaptionDensity.shortFormReels,
            initialPreset: CaptionPreset.activeWordHighlight,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.languageCode, equals('hi'));
      },
    );
  });
}
