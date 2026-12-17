import 'dart:io';

import 'package:cap_bitz/core/constants/app_constants.dart';
import 'package:cap_bitz/core/di/injection_container.dart';
import 'package:cap_bitz/data/datasources/ad_service.dart';
import 'package:cap_bitz/domain/entities/caption_cue.dart';
import 'package:cap_bitz/domain/entities/caption_project.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/main.dart';
import 'package:cap_bitz/presentation/blocs/caption_editor/caption_editor_bloc.dart';
import 'package:cap_bitz/presentation/blocs/credits/credits_bloc.dart';
import 'package:cap_bitz/presentation/blocs/export/export_bloc.dart';
import 'package:cap_bitz/presentation/blocs/model_manager/model_manager_bloc.dart';
import 'package:cap_bitz/presentation/blocs/projects/projects_bloc.dart';
import 'package:cap_bitz/presentation/blocs/processing/processing_bloc.dart';
import 'package:cap_bitz/presentation/blocs/settings/settings_bloc.dart';
import 'package:cap_bitz/presentation/pages/caption_editor_page.dart';
import 'package:cap_bitz/presentation/pages/model_manager_page.dart';
import 'package:cap_bitz/presentation/pages/processing_page.dart';
import 'package:cap_bitz/presentation/widgets/caption_overlay_renderer.dart';
import 'package:cap_bitz/presentation/widgets/export_bottom_sheet.dart';
import 'package:cap_bitz/presentation/widgets/top_bar_right_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_di.dart';
import 'mocks/mock_seed_data.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await configureTestDependencies();
  });

  testWidgets('Shell tabs, top bar tokens, notifications, and Premium render cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CapBitzApp());
    await tester.pumpAndSettle();

    // First launch asks for Country & Language before entering the main flow
    expect(find.text('1. Select Country'), findsOneWidget);
    expect(find.text('2. Caption Language'), findsOneWidget);
    expect(
      find.textContaining('default video subtitle language'),
      findsOneWidget,
    );
    expect(find.textContaining('Subtitles:'), findsOneWidget);
    expect(find.text('Hinglish • Hindi + English'), findsOneWidget);
    await tester.tap(find.text('United States'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Phase 2+3 Hero & Top Bar: compact CapBitz brand badge + 40px Tokens pill + Bell + Go Pro
    expect(find.byTooltip('CapBitz'), findsOneWidget);
    expect(find.text('Tokens'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Go Pro'), findsOneWidget);
    expect(find.text('Base Q5'), findsNothing);
    expect(find.text('Bitz AI'), findsWidgets);
    // Verify top-bar Tokens, bell, and Go Pro render at full 1.0x size (40 px, never shrunk)
    expect(tester.getRect(find.byType(TokensPill)).height, closeTo(40.0, 0.5));
    expect(
      tester.getRect(find.byType(TopBarRightActions)).height,
      closeTo(40.0, 0.5),
    );
    expect(tester.takeException(), isNull);

    // Home screen renders 3 slides (Auto Bitz AI Captions, Creator Templates, Go Ad-Free Pro)
    expect(find.text('Import Video'), findsNWidgets(2));
    expect(find.text('Templates'), findsOneWidget);
    expect(find.text('🔥 Recent Projects'), findsOneWidget);

    // Slide 2 (Creator Templates)
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Explore Styles'), findsOneWidget);

    // Slide 3 (Go Ad-Free CapBitz Pro Unlimited)
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Go Pro'), findsNWidgets(2));

    // Loops seamlessly back to Slide 1
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Import Video'), findsNWidgets(2));

    // Tokens pill opens Tokens & Usage sheet with Watch Ad (+5) & daily cap indicator
    await tester.tap(find.text('Tokens'));
    await tester.pumpAndSettle();
    expect(find.text('Tokens & Usage Guide'), findsOneWidget);
    expect(find.text('20 Tokens Remaining'), findsOneWidget);
    expect(find.text('10/10 Ads Left Today'), findsOneWidget);
    await tester.tap(find.text('Watch Ad (+5)'));
    await tester.pumpAndSettle();
    expect(find.text('25 Tokens Remaining'), findsOneWidget);
    expect(find.text('9/10 Ads Left Today'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('🔥 Caption Template'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('🔥 Caption Template'), findsOneWidget);

    // Switch to Projects tab -> Landscape 16:9 replaces hardcoded Hindi/English tabs
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Recent Projects'), findsOneWidget);
    expect(find.text('Reels 9:16'), findsOneWidget);
    expect(find.text('Landscape 16:9'), findsOneWidget);
    expect(find.text('Hindi / Marathi'), findsNothing);
    expect(find.text('11,000 Volts Safety Reel'), findsOneWidget);

    // Search filters by language name as well as title
    await tester.enterText(find.byType(TextField), 'english');
    await tester.pumpAndSettle();
    expect(find.text('Creator AI Workflow Hook'), findsOneWidget);
    expect(find.text('11,000 Volts Safety Reel'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    // Switch to Settings tab -> shows FREE plan badge, Upgrade CTA, Token balance & Restore Purchases
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('FREE'), findsOneWidget);
    expect(find.text('Upgrade'), findsOneWidget);
    expect(find.text('25 Tokens Remaining'), findsOneWidget);
    expect(find.text('Tokens & Usage Guide'), findsOneWidget);
    expect(find.text('AI Speech Models'), findsNothing);

    final settingsScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .last;
    await tester.drag(settingsScrollable, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Country & Region'));
    await tester.pumpAndSettle();
    expect(find.text('Country & Region'), findsOneWidget);
    expect(find.text('🇺🇸 United States'), findsOneWidget);

    await tester.ensureVisible(find.text('Clear Cache'));
    await tester.pumpAndSettle();
    await tester.drag(settingsScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.text('Clear Cache'), findsOneWidget);
    expect(find.text('11.30 MB'), findsOneWidget);
    await tester.tap(find.text('Clear Cache'));
    await tester.pumpAndSettle();
    expect(find.text('0.00 MB'), findsOneWidget);

    await tester.ensureVisible(find.text('Check for Updates'));
    await tester.pumpAndSettle();
    await tester.drag(settingsScrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.text('Check for Updates'), findsOneWidget);
    expect(find.text('Rate Us'), findsOneWidget);
    await tester.tap(find.text('Check for Updates'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.textContaining('up to date'), findsOneWidget);

    await tester.ensureVisible(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);

    // System back from Settings tab returns to Home tab instead of exiting app
    final NavigatorState navigator = tester.state(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('🔥 Recent Projects'), findsOneWidget);
  });

  testWidgets('Picker, Config, Processing, Editor, and Export render cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CapBitzApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import Video').last);
    await tester.pumpAndSettle();
    expect(find.text('All Videos'), findsOneWidget);
    expect(find.byTooltip('Import from Files'), findsNothing);
    expect(find.text('Pick from Gallery'), findsNothing);
    expect(find.text('Browse Files'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('00:49'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Bitz AI Captions'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Subtitle Language'));
    await tester.pumpAndSettle();
    expect(find.text('Hindi'), findsOneWidget);
    await tester.tap(find.text('Hindi'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Generate Captions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Extracting Audio'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Export'), findsOneWidget);
    // 00:49 clip deducts 5 tokens (20 -> 15) on Free tier
    expect(find.text('Bitz AI'), findsOneWidget);
    expect(sl<CreditsBloc>().state.credits, 15);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Styles'));
    await tester.pumpAndSettle();
    expect(find.text('Creator Animation Presets'), findsOneWidget);

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    expect(find.text('Vertical Position'), findsOneWidget);

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Export Captioned Video'), findsOneWidget);
    expect(
      find.text('Free exports show a short ad • Go Pro for ad-free HD'),
      findsOneWidget,
    );
    expect(find.text('Export to Gallery'), findsOneWidget);

    await tester.tap(find.text('Export to Gallery'));
    await tester.pump();
    expect((sl<AdService>() as FakeAdService).exportInterstitialsShown, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Saved to Device Gallery!'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Test Segment Edit sheet from Edit Text tab
    await tester.tap(find.text('Edit Text'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maan lijiye baarish mein').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit Caption Cue'), findsOneWidget);
    await tester.tap(find.text('Apply Changes'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Model Manager displays 1-month trial and downloads paid Pro model',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: sl<CreditsBloc>()),
            BlocProvider<ModelManagerBloc>.value(
              value: sl<ModelManagerBloc>()..add(const LoadModelsRequested()),
            ),
          ],
          child: const MaterialApp(home: ModelManagerPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Speech Models'), findsOneWidget);
      expect(
        find.text('Upgrade to CapBitz Pro for ad-free unlimited access'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Small Q5 (Hindi & Indic Pro)'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Small Q5 (Hindi & Indic Pro)'), findsOneWidget);

      await tester.ensureVisible(find.text('Download (~190 MB)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Download (~190 MB)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Cancel'), findsOneWidget);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(find.text('Set Active'), findsOneWidget);
      await tester.tap(find.text('Set Active'));
      await tester.pumpAndSettle();
      expect(find.text('Active'), findsOneWidget);
    },
  );

  testWidgets(
    'App restart remembers Country & Language and skips first-launch screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('United States'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('🔥 Recent Projects'), findsOneWidget);
      // First-launch onboarding does not trigger a surprise launch ad.
      expect((sl<AdService>() as FakeAdService).launchAdsShown, 0);

      // Simulate returning Free user app launch -> triggers Launch App Open Ad once.
      await configureTestDependencies();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      expect(find.text('1. Select Country'), findsNothing);
      expect(find.text('🔥 Recent Projects'), findsOneWidget);
      expect((sl<AdService>() as FakeAdService).launchAdsShown, 1);

      // Returning Pro user launch -> Launch App Open Ad is skipped cleanly.
      await configureTestDependencies(
        walletService: FakeWalletService(isProSubscribed: true),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();
      expect((sl<AdService>() as FakeAdService).launchAdsShown, 0);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('🇺🇸 United States'), findsOneWidget);
    },
  );

  testWidgets(
    'Caption Templates View more opens dedicated screen with filter, audio toggle & video flow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('🔥 Caption Template'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('View more').first);
      await tester.pumpAndSettle();

      expect(find.text('Caption Templates'), findsOneWidget);
      expect(find.text('6 Styles'), findsOneWidget);
      // Top preview is removed: 'Use in My Video' stays inside modal bottom sheet until a card is tapped
      expect(find.text('Use in My Video'), findsNothing);
      expect(find.text('Active Word Pop'), findsOneWidget);

      // Filter by Hindi & Indic category
      await tester.tap(find.text('Hindi & Indic'));
      await tester.pumpAndSettle();
      expect(find.text('Hindi & Indic Pro'), findsOneWidget);

      // Tap card to directly play preview in modal bottom sheet with audio + Use in My Video
      await tester.tap(find.text('Hindi & Indic Pro'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Audio On'), findsOneWidget);
      expect(find.text('Use in My Video'), findsOneWidget);

      // Toggle audio mute button inside bottom sheet
      await tester.tap(find.text('Audio On'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Muted'), findsOneWidget);

      // Clicking Use in My Video closes bottom sheet and triggers video file selection
      await tester.tap(find.text('Use in My Video'));
      await tester.pumpAndSettle();
      expect(find.text('All Videos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Selecting a template preserves user default language instead of forcing English on Generate screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      // Leave default Auto-Detect selected and enter Home.
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('🔥 Caption Template'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('View more').first);
      await tester.pumpAndSettle();

      // Pick an English-sample template ('Active Word Pop') -> Use -> pick English-tagged vid_2 (00:34) -> Next.
      await tester.tap(find.text('Active Word Pop').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Use in My Video'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('00:34'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Generate Captions'), findsOneWidget);
      expect(find.text('Subtitle Language'), findsOneWidget);
      expect(find.text('Auto-Detect'), findsOneWidget);
      expect(find.text('English • English'), findsNothing);
      expect(find.text('Active Word'), findsOneWidget);

      // Go back to Templates, switch default language to Hindi, re-select Active Word Pop -> Hindi is shown.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hindi');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text('Hindi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Showing Hindi subtitle samples.'), findsOneWidget);

      // Card 0 is Hindi & Indic Pro; card 1 is Active Word Pop (English sample).
      await tester.tap(find.text('Use').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('00:34'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Generate Captions'), findsOneWidget);
      expect(find.text('Hindi • हिंदी'), findsOneWidget);
      expect(find.text('Active Word'), findsOneWidget);
      expect(find.text('English • English'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Regenerate in Editor shows duration-based token cost and deducts respective tokens',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final tmpDir = Directory.systemTemp.createTempSync('capbitz_regen_');
      final videoFile = File('${tmpDir.path}/sample.mp4')
        ..writeAsBytesSync(const [0, 1, 2, 3]);
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });

      final project = CaptionProject(
        id: 'proj_20m',
        title: 'Long Interview',
        videoPath: videoFile.path,
        durationMs: 20 * 60 * 1000, // 20 mins -> 10 tokens
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.shortFormReels,
        modelId: 'base-q5_0',
        cues: const [
          CaptionCue(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            text: 'नमस्ते दोस्तो',
            words: [WordTiming(word: 'नमस्ते', startMs: 0, endMs: 1200)],
          ),
        ],
        style: CaptionStyleConfig.forPreset(CaptionPreset.activeWordHighlight),
        lastEdited: DateTime.now(),
        sceneKind: MockSceneKind.techPodcast,
      );

      // Free-tier duration token billing starts at 20 starter tokens.
      final creditsBloc = sl<CreditsBloc>();
      await tester.pump();
      expect(creditsBloc.state.credits, 20);
      expect(creditsBloc.state.isProActive, isFalse);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: creditsBloc),
            BlocProvider<ModelManagerBloc>.value(
              value: sl<ModelManagerBloc>()..add(const LoadModelsRequested()),
            ),
            BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
            BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
            BlocProvider<CaptionEditorBloc>(
              create: (_) =>
                  sl<CaptionEditorBloc>()..add(EditorProjectLoaded(project)),
            ),
          ],
          child: const MaterialApp(home: CaptionEditorPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      expect(find.text('Translate Captions to Hindi'), findsOneWidget);
      expect(
        find.text('Re-transcribe Audio in Hindi (10 Tokens)'),
        findsOneWidget,
      );

      // Change Hindi -> English and translate existing captions instantly (0 tokens)
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').first);
      await tester.pumpAndSettle();
      expect(find.text('Translate Captions to English'), findsOneWidget);

      await tester.ensureVisible(find.text('Translate Captions to English'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Translate Captions to English'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Captions translated to English'), findsOneWidget);
      expect(creditsBloc.state.credits, 20);

      // Re-transcribe Audio in English deducts 10 tokens (20 -> 10) for 20-min project
      await tester.ensureVisible(
        find.text('Re-transcribe Audio in English (10 Tokens)'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Re-transcribe Audio in English (10 Tokens)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(creditsBloc.state.credits, 10);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Caption overlay scales proportionally between small and fullscreen editor preview at the same 14 px setting',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final project = CaptionProject(
        id: 'proj_scale_check',
        title: 'Preview Scale Parity',
        videoPath: '/nonexistent/preview_scale.mp4',
        durationMs: 35000,
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.shortFormReels,
        modelId: 'cloud-gemini-3.5',
        cues: const [
          CaptionCue(
            id: 'c1',
            startMs: 0,
            endMs: 4000,
            text: 'यानि ये कोई डिफेक्ट नहीं',
            words: [
              WordTiming(word: 'यानि', startMs: 0, endMs: 800),
              WordTiming(word: 'ये', startMs: 800, endMs: 1400),
              WordTiming(word: 'कोई', startMs: 1400, endMs: 2000),
              WordTiming(word: 'डिफेक्ट', startMs: 2000, endMs: 3000),
              WordTiming(word: 'नहीं', startMs: 3000, endMs: 4000),
            ],
          ),
        ],
        style: CaptionStyleConfig.forPreset(
          CaptionPreset.pillBackground,
        ).copyWith(fontSize: 14.0, verticalPosition: 0.80),
        lastEdited: DateTime.now(),
        sceneKind: MockSceneKind.stormyPowerline,
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: sl<CreditsBloc>()),
            BlocProvider<ModelManagerBloc>.value(
              value: sl<ModelManagerBloc>()..add(const LoadModelsRequested()),
            ),
            BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
            BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
            BlocProvider<CaptionEditorBloc>(
              create: (_) =>
                  sl<CaptionEditorBloc>()..add(EditorProjectLoaded(project)),
            ),
          ],
          child: const MaterialApp(home: CaptionEditorPage()),
        ),
      );
      await tester.pumpAndSettle();

      final smallOverlayFinder = find.byType(CaptionOverlayRenderer).first;
      final smallWidth = tester.getSize(smallOverlayFinder).width;
      final smallFontSize = tester
          .widget<Text>(
            find.descendant(
              of: smallOverlayFinder,
              matching: find.text('डिफेक्ट'),
            ),
          )
          .style!
          .fontSize!;

      // Switch to expanded/fullscreen preview while keeping fontSize == 14 px.
      await tester.tap(find.byTooltip('Toggle Fullscreen Preview'));
      await tester.pumpAndSettle();

      final fullOverlayFinder = find.byType(CaptionOverlayRenderer).first;
      final fullWidth = tester.getSize(fullOverlayFinder).width;
      final fullFontSize = tester
          .widget<Text>(
            find.descendant(
              of: fullOverlayFinder,
              matching: find.text('डिफेक्ट'),
            ),
          )
          .style!
          .fontSize!;

      expect(fullWidth, greaterThan(smallWidth));
      expect(smallFontSize, lessThan(10.0));
      expect(fullFontSize, greaterThan(smallFontSize * 1.4));
      // Rendered font size tracks the video preview width ratio proportionally.
      expect(
        smallFontSize / fullFontSize,
        closeTo(smallWidth / fullWidth, 0.02),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Editor supports transport audio mute, expandable timeline zoom, 10 px font, outside safe-zone vertical position, and custom color pickers',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final project = CaptionProject(
        id: 'proj_editor_upgrades',
        title: 'Editor Controls Upgrade',
        videoPath: '/nonexistent/editor_upgrade.mp4',
        durationMs: 30000,
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.shortFormReels,
        modelId: 'cloud-gemini-3.5',
        cues: const [
          CaptionCue(
            id: 'c1',
            startMs: 0,
            endMs: 3000,
            text: 'पहला टेस्ट कैप्शन',
            words: [
              WordTiming(word: 'पहला', startMs: 0, endMs: 1000),
              WordTiming(word: 'टेस्ट', startMs: 1000, endMs: 2000),
              WordTiming(word: 'कैप्शन', startMs: 2000, endMs: 3000),
            ],
          ),
        ],
        style: CaptionStyleConfig.forPreset(CaptionPreset.pillBackground),
        lastEdited: DateTime.now(),
        sceneKind: MockSceneKind.stormyPowerline,
      );

      final editorBloc = sl<CaptionEditorBloc>()
        ..add(EditorProjectLoaded(project));

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: sl<CreditsBloc>()),
            BlocProvider<ModelManagerBloc>.value(
              value: sl<ModelManagerBloc>()..add(const LoadModelsRequested()),
            ),
            BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
            BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
            BlocProvider<CaptionEditorBloc>.value(value: editorBloc),
          ],
          child: const MaterialApp(home: CaptionEditorPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Audio mute control moved to transport row (next to Undo/Redo), not timeline left column.
      expect(find.text('Turn off'), findsNothing);
      await tester.tap(find.byTooltip('Mute Audio'));
      await tester.pumpAndSettle();
      expect(editorBloc.state.isMuted, isTrue);
      expect(find.byTooltip('Unmute Audio'), findsOneWidget);

      // Expand timeline horizontally and verify track width increases proportionally.
      expect(find.text('1.0x'), findsOneWidget);
      final baseTrackWidth = tester
          .getSize(
            find
                .descendant(
                  of: find.byType(SingleChildScrollView).first,
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .width;

      await tester.tap(find.byTooltip('Zoom In Timeline'));
      await tester.pumpAndSettle();
      expect(find.text('1.5x'), findsOneWidget);
      final zoomedTrackWidth = tester
          .getSize(
            find
                .descendant(
                  of: find.byType(SingleChildScrollView).first,
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .width;
      expect(zoomedTrackWidth, closeTo(baseTrackWidth * 1.5, 1.0));

      await tester.tap(find.byTooltip('Zoom Out Timeline'));
      await tester.pumpAndSettle();
      expect(find.text('1.0x'), findsOneWidget);

      // Open Customize tab and verify 10 px min font & outside-safe-zone vertical bounds.
      await tester.tap(find.text('Customize'));
      await tester.pumpAndSettle();
      final sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
      expect(sliders[0].min, 10.0); // Font Size min 10 px
      expect(sliders[1].min, lessThan(0.14)); // Vertical above top safe zone
      expect(
        sliders[1].max,
        greaterThan(0.86),
      ); // Vertical below bottom safe zone

      editorBloc.add(
        EditorStyleConfigUpdated(
          project.style.copyWith(fontSize: 10.0, verticalPosition: 0.04),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('10 px'), findsOneWidget);
      expect(find.text('Top Edge'), findsOneWidget);

      // Test custom Color Picker for Text, Highlight, and Outline Color.
      for (final tip in [
        'Pick Text Color',
        'Pick Highlight Color',
        'Pick Outline Color',
      ]) {
        await tester.ensureVisible(find.byTooltip(tip));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(tip));
        await tester.pumpAndSettle();
        expect(find.text('Apply Color'), findsOneWidget);
        await tester.tap(find.text('Apply Color'));
        await tester.pumpAndSettle();
      }

      // Picking Outline Color enables Outline cleanly without throwing overflow/layout errors.
      expect(editorBloc.state.project!.style.hasOutline, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Insufficient tokens opens Watch Ad (+5) gate and processing failure auto-refunds tokens',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final tmpVideo = File(
        '${Directory.systemTemp.path}/capbitz_refund_${DateTime.now().microsecondsSinceEpoch}.mp4',
      )..writeAsBytesSync(const [0, 1, 2, 3]);
      addTearDown(() {
        if (tmpVideo.existsSync()) tmpVideo.deleteSync();
      });

      final project = CaptionProject(
        id: 'proj_insufficient',
        title: 'Long Video',
        videoPath: tmpVideo.path,
        durationMs: 20 * 60 * 1000, // 20 mins -> 10 tokens
        width: 1080,
        height: 1920,
        languageCode: 'hi',
        density: CaptionDensity.shortFormReels,
        modelId: 'cloud-gemini-3.5',
        cues: const [
          CaptionCue(
            id: 'c1',
            startMs: 0,
            endMs: 1200,
            text: 'Hello',
            words: [WordTiming(word: 'Hello', startMs: 0, endMs: 1200)],
          ),
        ],
        style: CaptionStyleConfig.forPreset(CaptionPreset.activeWordHighlight),
        lastEdited: DateTime.now(),
        sceneKind: MockSceneKind.techPodcast,
      );

      await configureTestDependencies(
        walletService: FakeWalletService(credits: 5),
      );
      final creditsBloc = sl<CreditsBloc>();
      await tester.pumpAndSettle();
      expect(creditsBloc.state.credits, 5);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: creditsBloc),
            BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
            BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
            BlocProvider<CaptionEditorBloc>(
              create: (_) =>
                  sl<CaptionEditorBloc>()..add(EditorProjectLoaded(project)),
            ),
          ],
          child: const MaterialApp(home: CaptionEditorPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text('Re-transcribe Audio in Hindi (10 Tokens)'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Re-transcribe Audio in Hindi (10 Tokens)'));
      await tester.pumpAndSettle();

      // Opens Tokens & Usage Guide sheet showing deficit and Watch Ad (+5) CTA.
      expect(
        find.text('Need 10 tokens for 10 – 30 mins video (5 more required).'),
        findsOneWidget,
      );
      await tester.tap(find.text('Watch Ad (+5)'));
      await tester.pumpAndSettle();
      expect(creditsBloc.state.credits, 10);

      // Processing failure automatically refunds spent tokens.
      final silentVideo = MockSeedData.galleryVideos().firstWhere(
        (v) => !v.hasAudioTrack,
      );
      creditsBloc.add(const SpendCreditsRequested(5));
      await tester.pump();
      expect(creditsBloc.state.credits, 5);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: creditsBloc),
            BlocProvider<ModelManagerBloc>.value(value: sl<ModelManagerBloc>()),
            BlocProvider<ProjectsBloc>.value(value: sl<ProjectsBloc>()),
            BlocProvider<ProcessingBloc>(
              create: (_) => sl<ProcessingBloc>()
                ..add(
                  StartProcessingRequested(
                    video: silentVideo,
                    languageCode: 'en',
                    density: CaptionDensity.shortFormReels,
                    preset: CaptionPreset.activeWordHighlight,
                    modelId: 'cloud-gemini-3.5',
                  ),
                ),
            ),
          ],
          child: const MaterialApp(home: ProcessingPage(chargedTokens: 5)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(
        find.text('Your 5 tokens were refunded automatically.'),
        findsOneWidget,
      );
      expect(creditsBloc.state.credits, 10);
    },
  );

  testWidgets(
    'Personalizes Home and Templates in selected Hinglish subtitle language while app stays English',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('India'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Hinglish • Hindi + English'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hinglish • Hindi + English'));
      await tester.pumpAndSettle();
      expect(
        find.text('Subtitles: Hinglish (Hindi + English)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(
        find.text('Tailored for Hinglish video subtitles'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('🔥 Caption Template'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('KAREGA'), findsWidgets);
      expect(find.text('ABHI RUKO DEKHO'), findsWidgets);

      await tester.tap(find.text('View more').first);
      await tester.pumpAndSettle();
      expect(find.text('Showing Hinglish subtitle samples.'), findsOneWidget);
      expect(find.text('KAREGA'), findsWidgets);
      expect(find.text('ABHI RUKO DEKHO'), findsWidgets);

      // Opening preview supports synced Voice Demo & localized Beat SFX mode.
      await tester.tap(find.text('Active Word Pop').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Voice Demo'), findsOneWidget);
      expect(find.text('Hinglish + Beat'), findsOneWidget);
      expect(find.text('WATCH'), findsWidgets);
      await tester.tap(find.text('Hinglish + Beat'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('WATCH'), findsNothing);
      expect(find.text('KAREGA'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Forces Continue with Google at launch before onboarding/home and supports Settings Sign Out',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await configureTestDependencies(
        authenticated: false,
        failNextGoogleSignIn: true,
      );
      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      // Forced Google Sign-In screen: no Skip option, main screens unreachable.
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('1. Select Country'), findsNothing);
      expect(find.text('Home'), findsNothing);

      // Canceled/failed Google attempt shows friendly error and stays locked.
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.text('Google sign-in was canceled.'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);

      // Successful Continue with Google unlocks onboarding -> Home -> Settings.
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.text('1. Select Country'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('CapBitz'), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('creator@capbitz.app'), findsOneWidget);

      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign out of CapBitz?'), findsOneWidget);

      await tester.tap(find.text('Sign Out').last);
      await tester.pumpAndSettle();
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Free users see Upgrade & ads until buying 100 Tokens Pack or Pro, then become Ad-Free Unlimited',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Free user sees Upgrade banner and Token card on Settings.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('Upgrade'), findsOneWidget);
      expect(find.text('50% OFF • ₹199/mo'), findsOneWidget);
      expect(find.text('20 Tokens Remaining'), findsOneWidget);

      await tester.tap(find.text('Upgrade'));
      await tester.pumpAndSettle();
      expect(find.text('₹199'), findsOneWidget);
      expect(find.text('₹1,199'), findsOneWidget);
      expect(find.text('100 Tokens Pack'), findsOneWidget);

      // Buy 100 Tokens Pack -> wallet increases 20 -> 120.
      await tester.tap(find.text('Buy ₹99'));
      await tester.pumpAndSettle();
      expect(find.text('120 Tokens Available'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Restore Purchases'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Restore Purchases'), findsOneWidget);

      // Buy Pro Yearly -> unlocks Ad-Free Unlimited Pro.
      await tester.tap(find.text('Get Pro • ₹1,199/yr'));
      await tester.pumpAndSettle();
      expect(sl<CreditsBloc>().state.isProActive, isTrue);
      expect(sl<CreditsBloc>().state.proPlanId, AppConstants.iapProYearlyId);

      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();

      expect(find.text('CAPBITZ PRO'), findsOneWidget);
      expect(find.text('Upgrade'), findsNothing);
      expect(find.text('50% OFF • ₹199/mo'), findsNothing);
      expect(find.text('Unlimited Tokens (Pro Active)'), findsOneWidget);

      await tester.tap(find.text('Unlimited Tokens (Pro Active)'));
      await tester.pumpAndSettle();
      expect(find.text('Watch Ad (+5)'), findsNothing);
      expect(find.text('Buy Premium • Unlimited'), findsNothing);
      expect(find.text('Ad-Free Pro'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();

      // Home hides Upgrade/Go Pro & Tokens pill, shows CapBitz text & non-upgrade PRO status badge.
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Tokens'), findsNothing);
      expect(find.text('Go Pro'), findsNothing);
      expect(find.text('CapBitz'), findsOneWidget);
      expect(find.text('PRO'), findsOneWidget);
      // Tapping PRO badge does NOT open an Upgrade wall for already-Pro users.
      await tester.tap(find.text('PRO'));
      await tester.pumpAndSettle();
      expect(find.text('CapBitz Pro & Token Packs'), findsNothing);

      // Opening Export sheet as Pro user skips ads cleanly.
      final sampleProject = MockSeedData.initialProjects().first;
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<CreditsBloc>.value(value: sl<CreditsBloc>()),
            BlocProvider<ExportBloc>(
              create: (_) =>
                  sl<ExportBloc>()..add(const ResetExportRequested()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ExportBottomSheet(project: sampleProject),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Free exports show a short ad • Go Pro for ad-free HD'),
        findsNothing,
      );
      await tester.tap(find.text('Export to Gallery'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect((sl<AdService>() as FakeAdService).exportInterstitialsShown, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
