import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:squidkit/app/app.dart';
import 'package:squidkit/core/database/app_database.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renders Liquid Glass dock tabs and Day-1 empty states', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.setOnboardingCompleted(true);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const SquidkitApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Lands on Studio with Day-1 empty state.
    expect(find.text('Your writing studio is empty'), findsOneWidget);
    expect(find.text('Studio'), findsWidgets);
    expect(find.text('Visuals'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Pulse'), findsOneWidget);

    // Switch through remaining tabs.
    await tester.tap(find.text('Visuals'));
    await tester.pumpAndSettle();
    expect(find.text('No visual decks yet'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your calendar is clear'), findsOneWidget);

    await tester.tap(find.text('Pulse'));
    await tester.pumpAndSettle();
    expect(find.text('No metrics imported yet'), findsOneWidget);

    // Open detached circular accent "+" orb quick-create sheet.
    await tester.tap(find.bySemanticsLabel('Create'));
    await tester.pumpAndSettle();
    expect(find.text('New draft'), findsOneWidget);
    expect(find.text('Carousel deck'), findsOneWidget);
    expect(find.text('Schedule item'), findsOneWidget);
  });
}
