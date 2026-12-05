import 'dart:io';

import 'package:cap_bitz/core/di/injection_container.dart';
import 'package:cap_bitz/domain/entities/caption_cue.dart';
import 'package:cap_bitz/domain/entities/caption_project.dart';
import 'package:cap_bitz/domain/entities/caption_style_config.dart';
import 'package:cap_bitz/main.dart';
import 'package:cap_bitz/presentation/blocs/caption_editor/caption_editor_bloc.dart';
import 'package:cap_bitz/presentation/blocs/credits/credits_bloc.dart';
import 'package:cap_bitz/presentation/blocs/model_manager/model_manager_bloc.dart';
import 'package:cap_bitz/presentation/blocs/projects/projects_bloc.dart';
import 'package:cap_bitz/presentation/blocs/processing/processing_bloc.dart';
import 'package:cap_bitz/presentation/blocs/settings/settings_bloc.dart';
import 'package:cap_bitz/presentation/pages/caption_editor_page.dart';
import 'package:cap_bitz/presentation/pages/processing_page.dart';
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

    // Active 30-day Free Trial behaves as Pro: single PRO trial pill, Unlimited badge, no Upgrade/Premium/Tokens clutter
    expect(find.text('Base Q5'), findsOneWidget);
    expect(find.text('PRO • 30D'), findsOneWidget);
    expect(find.text('Tokens'), findsNothing);
    expect(find.text('Premium'), findsNothing);
    expect(find.text('5 Tokens'), findsNothing);
    expect(find.text('Unlimited'), findsWidgets);
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Home screen renders 2 Pro-eligible hero slides (Green -> Red; no Go Premium slide)
    expect(find.text('Import Video'), findsNWidgets(2));
    expect(find.text('AI Models'), findsOneWidget);
    expect(find.text('🔥 Recent Projects'), findsOneWidget);

    // Slide 2 (Pro Trial / Red)
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Get it now'), findsOneWidget);
    expect(find.text('Go Premium'), findsNothing);

    // Loops cleanly back to Slide 1 (Green / Import Video)
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Import Video'), findsNWidgets(2));

    // Open Notifications sheet during Pro Trial
    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Notifications & Daily Tokens'), findsOneWidget);
    expect(find.text('Unlimited Pro Tokens'), findsOneWidget);
    expect(
      find.text('Pro trial active (30d left) • Unlimited generations'),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    // Tapping PRO • 30D opens plan summary with no pricing/upgrade/ad buttons during active trial
    await tester.tap(find.text('PRO • 30D'));
    await tester.pumpAndSettle();
    expect(find.text('CapBitz Pro & Paid Models'), findsOneWidget);
    expect(find.text('Current Plan • Pro Trial (30d Left)'), findsOneWidget);
    expect(find.text('₹49'), findsNothing);
    expect(find.text('+5 Tokens'), findsNothing);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('🔥 Caption Template'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('🔥 Caption Template'), findsOneWidget);

    // Switch to Projects tab
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Recent Projects'), findsOneWidget);
    expect(find.text('11,000 Volts Safety Reel'), findsOneWidget);

    // Switch to Settings tab during Pro Trial: shows PRO TRIAL • 30D LEFT & hides Upgrade banner
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('PRO TRIAL • 30D LEFT'), findsOneWidget);
    expect(find.text('Upgrade'), findsNothing);
    expect(find.text('Unlimited Tokens (Pro Trial)'), findsOneWidget);
    await tester.tap(find.text('Unlimited Tokens (Pro Trial)'));
    await tester.pumpAndSettle();
    expect(find.text('Tokens & Usage Guide'), findsOneWidget);
    expect(find.text('Unlimited Pro Tokens'), findsOneWidget);
    expect(find.text('Watch Ad (+5)'), findsNothing);
    expect(find.text('Buy Premium • Unlimited'), findsNothing);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    final settingsScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .last;
    await tester.drag(settingsScrollable, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Country & Region'));
    await tester.pumpAndSettle();
    expect(find.text('Country & Region'), findsOneWidget);
    expect(find.text('🇺🇸 United States'), findsOneWidget);

    await tester.ensureVisible(find.text('Clear Cache'));
    await tester.pumpAndSettle();
    await tester.drag(settingsScrollable, const Offset(0, -140));
    await tester.pumpAndSettle();
    expect(find.text('Clear Cache'), findsOneWidget);
    expect(find.text('11.30 MB'), findsOneWidget);
    await tester.tap(find.text('Clear Cache'));
    await tester.pumpAndSettle();
    expect(find.text('0.00 MB'), findsOneWidget);

    await tester.ensureVisible(find.text('Check for Updates'));
    await tester.pumpAndSettle();
    await tester.drag(settingsScrollable, const Offset(0, -140));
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

    // Simulate trial expiry -> Free plan enables tokens, Watch Ad (+5), and Upgrade prompts
    sl<CreditsBloc>().add(const ToggleTrialSimulationRequested());
    await tester.pumpAndSettle();
    await tester.drag(settingsScrollable, const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('FREE PLAN'), findsOneWidget);
    expect(find.text('Upgrade'), findsOneWidget);
    expect(find.text('20 Tokens Remaining'), findsOneWidget);

    await tester.tap(find.text('20 Tokens Remaining'));
    await tester.pumpAndSettle();
    expect(find.text('Watch Ad (+5)'), findsOneWidget);
    expect(find.text('Buy Premium • Unlimited'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Upgrade'));
    await tester.pumpAndSettle();
    expect(find.text('₹49'), findsOneWidget);
    expect(find.text('₹399'), findsOneWidget);
    expect(find.text('50% OFF'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.text('Current Plan • Free'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Current Plan • Free'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Cancel anytime'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Cancel anytime'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    // System back from Settings tab returns to Home tab instead of exiting app
    final NavigatorState navigator = tester.state(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('🔥 Recent Projects'), findsOneWidget);
    expect(find.text('Tokens'), findsOneWidget);
    expect(find.text('Premium'), findsOneWidget);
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
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('00:49'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('AI Captions'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Spoken Language'));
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
    // Active 30-day Pro trial shows PRO and consumes 0 tokens
    expect(find.text('PRO'), findsOneWidget);
    expect(sl<CreditsBloc>().state.credits, 20);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Styles'));
    await tester.pumpAndSettle();
    expect(find.text('Creator Animation Presets'), findsOneWidget);

    await tester.tap(find.text('Customize'));
    await tester.pumpAndSettle();
    expect(find.text('Vertical Safe Position'), findsOneWidget);

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Export Captioned Video'), findsOneWidget);
    expect(find.text('Export to Gallery'), findsOneWidget);

    await tester.tap(find.text('Export to Gallery'));
    await tester.pump();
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

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('AI Models'));
      await tester.pumpAndSettle();
      expect(find.text('AI Speech Models'), findsOneWidget);
      expect(
        find.text('1-Month Free Trial Active (30 days left)'),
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

      // Simulate full app restart by re-initializing DI & pumping fresh CapBitzApp
      await configureTestDependencies();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      expect(find.text('1. Select Country'), findsNothing);
      expect(find.text('🔥 Recent Projects'), findsOneWidget);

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

      // End 30-day trial so Free-tier duration token billing is active.
      final creditsBloc = sl<CreditsBloc>()
        ..add(const ToggleTrialSimulationRequested());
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
      expect(
        find.text('Re-transcribe Audio in Hindi (10 Tokens)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Re-transcribe Audio in Hindi (10 Tokens)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(creditsBloc.state.credits, 10);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Insufficient tokens opens Watch Ad (+5) sheet and processing failure refunds tokens',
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
        modelId: 'base-q5_0',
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

      final creditsBloc = sl<CreditsBloc>()
        ..add(const ToggleTrialSimulationRequested())
        ..add(const SpendCreditsRequested(15));
      await tester.pump();
      expect(creditsBloc.state.credits, 5);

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
      await tester.tap(find.text('Re-transcribe Audio in Hindi (10 Tokens)'));
      await tester.pumpAndSettle();

      // Insufficient balance opens Tokens & Usage Guide sheet with shortfall info
      expect(
        find.text('Need 10 tokens for 10 – 30 mins video (5 more required).'),
        findsOneWidget,
      );
      await tester.tap(find.text('Watch Ad (+5)'));
      await tester.pumpAndSettle();
      expect(creditsBloc.state.credits, 10);
      expect(find.text('10 Tokens Remaining'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();

      // Processing failure automatically refunds spent tokens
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
                    modelId: 'base-q5_0',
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
    'Pro trial and subscribed Pro users see no Upgrade CTA until trial expires',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const CapBitzApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Active 30-day Free Trial behaves as Pro (no Upgrade banner in Settings).
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('PRO TRIAL • 30D LEFT'), findsOneWidget);
      expect(find.text('Upgrade'), findsNothing);
      expect(find.text('Unlimited Tokens (Pro Trial)'), findsOneWidget);

      // Once trial expires, Upgrade and token prompts appear cleanly.
      sl<CreditsBloc>().add(const ToggleTrialSimulationRequested());
      await tester.pumpAndSettle();
      expect(find.text('FREE PLAN'), findsOneWidget);
      expect(find.text('Upgrade'), findsOneWidget);

      await tester.tap(find.text('Upgrade'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Get Pro'));
      await tester.pumpAndSettle();

      expect(find.text('PRO MEMBER'), findsOneWidget);
      expect(find.text('Upgrade'), findsNothing);
      expect(find.text('50% OFF Launch Offer'), findsNothing);
      expect(find.text('Unlimited Tokens (Pro Active)'), findsOneWidget);

      await tester.tap(find.text('Unlimited Tokens (Pro Active)'));
      await tester.pumpAndSettle();
      expect(find.text('Watch Ad (+5)'), findsNothing);
      expect(find.text('Buy Premium • Unlimited'), findsNothing);
      expect(find.text('Ad-Free Pro'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();

      // Home reflects Pro state: Unlimited badge, single PRO pill, no upgrade slide.
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Unlimited'), findsWidgets);
      expect(find.text('5 Tokens'), findsNothing);
      expect(find.text('Go Premium'), findsNothing);
      expect(find.text('PRO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
