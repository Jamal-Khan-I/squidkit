import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:squidkit/app/app.dart';
import 'package:squidkit/app/theme/app_theme.dart';
import 'package:squidkit/app/theme/liquid_tokens.dart';
import 'package:squidkit/core/auth/auth_notifier.dart';
import 'package:squidkit/core/auth/auth_service.dart';
import 'package:squidkit/core/auth/auth_state.dart';
import 'package:squidkit/core/database/app_database.dart';
import 'package:squidkit/core/widgets/refractive_glass_lens.dart';
import 'package:squidkit/features/settings/view/settings_screen.dart';
import 'package:squidkit/features/welcome/view/welcome_orb_physics.dart';
import 'package:squidkit/features/welcome/view/welcome_screen.dart';

class MockAuthService extends Mock implements AuthService {}

class _UnconfiguredAuthService implements AuthService {
  @override
  bool get isConfigured => false;

  @override
  AuthUser? get currentUser => null;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<AuthSignInResult> signInWithGoogle() async {
    return const AuthFirebaseUnconfigured();
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> pumpViewport(WidgetTester tester, Size logicalSize) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = logicalSize;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpFrames(WidgetTester tester, {int steps = 32}) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 32));
    }
  }

  Finder sketchLogoFinder() {
    return find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName ==
              'assets/images/squidkit_sketch_logo.png',
    );
  }

  Finder launcherIconFinder() {
    return find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName ==
              'assets/images/squidkit_icon.png',
    );
  }

  group('GoRouter onboarding redirect', () {
    testWidgets('redirects fresh install to /welcome', (tester) async {
      await pumpViewport(tester, const Size(412, 915));
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
          ],
          child: const SquidkitApp(),
        ),
      );
      await pumpFrames(tester, steps: 8);

      expect(find.text('A new era of\nLinkedIn craft.'), findsOneWidget);
      expect(find.text('SWIPE UP TO ENTER'), findsOneWidget);
      expect(launcherIconFinder(), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });

    testWidgets('routes returning user directly to /studio', (tester) async {
      await pumpViewport(tester, const Size(412, 915));
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.setOnboardingCompleted(true);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
          ],
          child: const SquidkitApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your writing studio is empty'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('Light-Mode-only Welcome Screen (Sketch Logo + 18 Flat Bubbles)', () {
    test('defines exactly 18 Squidkit feature icons', () {
      expect(WabiFountainPhysicsController.bubbleCount, 18);
    });

    testWidgets(
      'Stage 1 -> Stage 2 renders borderless sketch logo without center orb, reverses, and enters Studio',
      (tester) async {
        await pumpViewport(tester, const Size(412, 915));
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
            ],
            child: const SquidkitApp(),
          ),
        );
        await pumpFrames(tester, steps: 8);

        // Drag upward past 35% to transition into Stage 2.
        await tester.drag(find.byType(WelcomeScreen), const Offset(0, -180));
        await pumpFrames(tester, steps: 42);

        // Borderless sketch logo rendered directly on canvas; no center lens orb.
        expect(sketchLogoFinder(), findsOneWidget);
        expect(launcherIconFinder(), findsNothing);
        expect(find.byType(RefractiveGlassLens), findsNothing);
        expect(
          find.ancestor(
            of: sketchLogoFinder(),
            matching: find.byType(ClipOval),
          ),
          findsNothing,
        );

        expect(find.text('Meet Squidkit.', findRichText: true), findsOneWidget);
        expect(
          find.text('The offline-first\nLinkedIn creator studio.'),
          findsOneWidget,
        );
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Enter Studio Offline'), findsOneWidget);
        expect(
          find.text('Zero LinkedIn APIs · Private by default'),
          findsOneWidget,
        );

        // Pull downward past 35% to reverse cleanly back to Stage 1.
        await tester.drag(find.byType(WelcomeScreen), const Offset(0, 210));
        await pumpFrames(tester, steps: 38);
        expect(find.text('A new era of\nLinkedIn craft.'), findsOneWidget);

        // Tap dome to advance back to Stage 2, then Enter Studio Offline.
        await tester.tap(find.text('SWIPE UP TO ENTER'));
        await pumpFrames(tester, steps: 42);

        await tester.tap(find.text('Enter Studio Offline'));
        await pumpFrames(tester, steps: 18);
        await tester.pumpAndSettle();

        expect(find.text('Your writing studio is empty'), findsOneWidget);
        final prefs = await db.getOrCreatePreferences();
        expect(prefs.hasCompletedOnboarding, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    testWidgets(
      'always renders Light porcelain Welcome even when app theme is Dark',
      (tester) async {
        await pumpViewport(tester, const Size(412, 915));
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                brightness: Brightness.dark,
                accent: LiquidAccent.vermilion,
              ),
              home: const WelcomeScreen(),
            ),
          ),
        );
        await pumpFrames(tester, steps: 8);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, const Color(0xFFFAF8F5));
        expect(find.text('A new era of\nLinkedIn craft.'), findsOneWidget);

        await tester.tap(find.text('SWIPE UP TO ENTER'));
        await pumpFrames(tester, steps: 42);

        expect(sketchLogoFinder(), findsOneWidget);
        expect(find.byType(RefractiveGlassLens), findsNothing);
        expect(find.text('WELCOME TO SQUIDKIT'), findsNothing);
      },
    );

    testWidgets('unconfigured Firebase shows frosted snackbar on Welcome', (
      tester,
    ) async {
      await pumpViewport(tester, const Size(412, 915));
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
          ],
          child: const SquidkitApp(),
        ),
      );
      await pumpFrames(tester, steps: 8);

      await tester.tap(find.text('SWIPE UP TO ENTER'));
      await pumpFrames(tester, steps: 42);

      await tester.tap(find.text('Continue with Google'));
      await pumpFrames(tester, steps: 12);

      expect(find.text(kFirebaseUnconfiguredMessage), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });

  group('WelcomeScreen layout safety', () {
    for (final size in const [Size(360, 780), Size(412, 915)]) {
      testWidgets('renders Stage 1 & Stage 2 cleanly without overflow at '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await pumpViewport(tester, size);
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                brightness: Brightness.light,
                accent: LiquidAccent.vermilion,
              ),
              home: const WelcomeScreen(),
            ),
          ),
        );
        await pumpFrames(tester, steps: 8);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('SWIPE UP TO ENTER'));
        await pumpFrames(tester, steps: 42);
        expect(tester.takeException(), isNull);
        expect(sketchLogoFinder(), findsOneWidget);
        expect(find.byType(RefractiveGlassLens), findsNothing);
        expect(find.text('Meet Squidkit.', findRichText: true), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Enter Studio Offline'), findsOneWidget);
      });
    }
  });

  group('SettingsScreen account status card & Firebase fallback', () {
    testWidgets(
      'shows Local workspace and frosted snackbar when Firebase unconfigured',
      (tester) async {
        await pumpViewport(tester, const Size(412, 915));
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                brightness: Brightness.dark,
                accent: LiquidAccent.vermilion,
              ),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Local workspace'), findsOneWidget);
        expect(find.text('Stored on this device'), findsOneWidget);
        expect(find.text('Sign in'), findsOneWidget);

        await tester.tap(find.text('Sign in'));
        await tester.pumpAndSettle();

        expect(find.text(kFirebaseUnconfiguredMessage), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    testWidgets(
      'renders signed-in identity and returns to local state on sign out',
      (tester) async {
        await pumpViewport(tester, const Size(412, 915));
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final mockAuth = MockAuthService();
        const fakeUser = AuthUser(
          uid: 'test-uid-1',
          displayName: 'Alex Rivera',
          email: 'alex@example.com',
        );
        when(() => mockAuth.isConfigured).thenReturn(true);
        when(() => mockAuth.currentUser).thenReturn(fakeUser);
        when(() => mockAuth.signOut()).thenAnswer((_) async {});

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authServiceProvider.overrideWithValue(mockAuth),
            ],
            child: MaterialApp(
              theme: buildAppTheme(
                brightness: Brightness.light,
                accent: LiquidAccent.vermilion,
              ),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Account card and Preview profile card both mirror the signed-in display name.
        expect(find.text('Alex Rivera'), findsNWidgets(2));
        expect(find.text('alex@example.com'), findsOneWidget);
        expect(find.text('Sign out'), findsOneWidget);

        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();

        verify(() => mockAuth.signOut()).called(1);
        expect(find.text('Local workspace'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    test(
      'FirebaseAuthService fails gracefully without Firebase config',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final service = FirebaseAuthService();
        final configured = await service.initialize();
        expect(configured, isFalse);
        final result = await service.signInWithGoogle();
        expect(result, isA<AuthFirebaseUnconfigured>());
      },
    );
  });
}
