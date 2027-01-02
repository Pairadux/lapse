/// End-to-end smoke test that drives the real app (`main()`) on desktop.
///
/// It runs startup for real, which migrates and purges the local database,
/// so run it only through `just smoke`: that points it at a throwaway data
/// folder and leaves out `env.json` (no Supabase, so nothing syncs).
///
/// ```sh
/// just smoke --dart-define=SHOT_DIR=/tmp/lapse-shots
/// ```
///
/// `SHOT_DIR` is optional; when set, screenshots are written there. The
/// study check waits out a real one-minute learning step.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:lapse/features/decks/presentation/screens/deck_detail_screen.dart';
import 'package:lapse/features/import_export/data/backup_service.dart';
import 'package:lapse/features/import_export/presentation/screens/import_screen.dart';
import 'package:lapse/features/import_export/presentation/widgets/copy_decks_dialog.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:lapse/features/study/presentation/screens/study_session_screen.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:lapse/features/study/presentation/widgets/flip_card.dart';
import 'package:lapse/features/study/presentation/widgets/session_summary.dart';
import 'package:lapse/features/tutorial/domain/tutorial_step.dart';
import 'package:lapse/features/tutorial/presentation/screens/starter_decks_screen.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tutorial_session.dart';
import 'package:lapse/main.dart' as app;

const shotDir = String.fromEnvironment('SHOT_DIR');

/// What the app is laid out at, whatever size a tiling window manager gives
/// its window: a full tile on the owner's monitor. In a smaller window, some of
/// it is cut off on screen, but not for the test or in the screenshots. Some
/// steps tap things that a lower one would have to scroll to.
const appSize = Size(1780, 1062);

/// Fronts of the mock data's cards under the "Spanish" deck.
const spanishFronts = [
  'Hola',
  'Adiós',
  'Gracias',
  'Por favor',
  'Buenos días',
  'Ser vs Estar',
  'Preterite vs Imperfect',
];

/// Stands in for the system's file dialog, as if the user chose [path].
class _FilePickerWith extends FilePicker {
  _FilePickerWith(this.path);

  final String path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(name: path.split('/').last, path: path, size: 0),
  ]);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int frames = 20]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pumps frames until [finder] matches, or with [gone] until it matches
  /// nothing, then half a second more so page transitions and the drawer
  /// finish (taps are ignored mid-transition). `pumpAndSettle` can't be used:
  /// loading indicators animate forever.
  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    bool gone = false,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isEmpty == gone) return settle(tester, 10);
    }
    throw TestFailure('Timed out waiting for $finder${gone ? ' to go' : ''}');
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shotDir.isEmpty) return;
    await settle(tester);
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(view.paintBounds);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(shotDir).createSync(recursive: true);
    File('$shotDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  }

  String visibleFront() {
    final shown = spanishFronts
        .where((f) => find.text(f, findRichText: true).evaluate().isNotEmpty)
        .toList();
    expect(shown, hasLength(1), reason: 'visible fronts: $shown');
    return shown.single;
  }

  Future<void> openDrawer(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await settle(tester);
  }

  /// Flips the current card and rates it with the on-screen buttons. Taps,
  /// unlike key presses, work while the window doesn't have OS focus.
  Future<void> rate(WidgetTester tester, String button) async {
    await tester.tap(find.text('Tap to reveal'));
    await settle(tester);
    await tester.tap(find.text(button));
    await settle(tester, 30);
  }

  testWidgets('drawer, stats, settings, and learning steps', (tester) async {
    tester.view.physicalSize = appSize * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    app.main();
    await pumpUntil(tester, find.text('Decks'));
    await shot(tester, '01_home_empty');

    // The tour that's offered on an empty home, up to a starter deck, which is
    // deleted again.
    await pumpUntil(tester, find.text('Take the tour'));
    await tester.tap(find.text('Take the tour'));
    await pumpUntil(tester, find.byType(TutorialSession));
    await shot(tester, '01d_tutorial');
    for (final step in TutorialStep.all) {
      await tester.tap(find.byType(FlipCard));
      await settle(tester);
      await tester.tap(find.text((step.rating ?? Rating.good).label));
      await settle(tester);
    }
    await pumpUntil(tester, find.text('What do you want to remember?'));
    await pumpUntil(tester, find.byType(TutorialSession), gone: true);
    await shot(tester, '01e_getting_started');
    await tester.tap(find.text('Pick a starter deck'));
    await pumpUntil(tester, find.text('Japanese basics'));
    await tester.tap(find.text('Japanese basics'));
    await settle(tester);
    await shot(tester, '01f_starter_decks');
    await tester.tap(find.text('Add 1 deck'));
    await pumpUntil(tester, find.byType(StarterDecksScreen), gone: true);
    await pumpUntil(tester, find.text('10 new cards to learn'));
    await shot(tester, '01g_home_starter_deck');
    await tester.tap(find.text('Japanese basics'));
    await pumpUntil(tester, find.byIcon(Icons.delete_outline));
    await shot(tester, '01h_starter_deck');
    await tester.tap(find.byIcon(Icons.delete_outline));
    await pumpUntil(tester, find.text('Delete deck?'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUntil(tester, find.text('Create Deck'));
    expect(find.text('Take the tour'), findsNothing);

    // Create a deck, rename it on its page, then delete it. The dialog focuses
    // its field as it opens, so the test text input has to be there before that.
    tester.testTextInput.register();
    await tester.tap(find.text('Create Deck'));
    await pumpUntil(tester, find.text('New deck'));
    await tester.enterText(find.byType(TextField), 'French');
    await shot(tester, '01b_new_deck');
    await tester.tap(find.text('Create'));
    await pumpUntil(tester, find.text('French'));
    await tester.tap(find.text('French'));
    await pumpUntil(tester, find.text('No cards yet'));
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await pumpUntil(tester, find.text('Rename deck'));
    await tester.enterText(find.byType(TextField), 'Français');
    await tester.tap(find.text('Save'));
    tester.testTextInput.unregister();
    await pumpUntil(tester, find.widgetWithText(AppBar, 'Français'));
    await shot(tester, '01c_renamed_deck');
    await tester.tap(find.byIcon(Icons.delete_outline));
    await pumpUntil(tester, find.text('Delete deck?'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUntil(tester, find.text('Create Deck'));

    // Drawer (a debug build also shows the developer section).
    await openDrawer(tester);
    for (final label in [
      'All cards',
      'Stats',
      'Import',
      'Export',
      'Settings',
      'Developer',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await shot(tester, '02_drawer');

    await tester.tap(find.text('Load Mock Data'));
    await pumpUntil(tester, find.text('Load'));
    await tester.tap(find.text('Load'));
    await pumpUntil(tester, find.text('Spanish'));
    await shot(tester, '03_home_mock_data');

    // Stats from the drawer.
    await openDrawer(tester);
    await tester.tap(find.text('Stats'));
    await pumpUntil(tester, find.text('Review Stats'));
    await shot(tester, '04_stats');
    await tester.pageBack();
    await pumpUntil(tester, find.text('Spanish'));

    // All cards from the drawer, as a table.
    await openDrawer(tester);
    await tester.tap(find.text('All cards'));
    await pumpUntil(tester, find.text('Front'));
    for (final column in ['Back', 'Deck', 'Tags', 'Due']) {
      expect(find.text(column), findsWidgets, reason: column);
    }
    await shot(tester, '04b_all_cards');
    await tester.pageBack();
    await pumpUntil(tester, find.text('Spanish'));

    // Settings from the drawer: only sections with working controls.
    await openDrawer(tester);
    await tester.tap(find.text('Settings'));
    await pumpUntil(tester, find.text('Account'));
    await shot(tester, '05_settings');
    for (final section in [
      'Account',
      'Sync',
      'Cards',
      'Notifications',
      'Data',
      'About',
    ]) {
      expect(find.text(section), findsWidgets, reason: section);
    }
    for (final removed in [
      'FSRS parameters',
      'Tooltips',
      'Reduced motion',
      'Continue with Google',
      'Delete account',
      '1 week before',
    ]) {
      expect(find.text(removed), findsNothing, reason: removed);
    }
    // For the study session at the end.
    final hideFurigana = find.descendant(
      of: find
          .ancestor(
            of: find.text('Hide furigana until you flip'),
            matching: find.byType(Row),
          )
          .first,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(hideFurigana);
    await tester.tap(hideFurigana);
    await settle(tester);
    expect(tester.widget<Switch>(hideFurigana).value, isTrue);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(tester, find.text('Spanish'));

    // Import from the drawer: pasted CSV, previewed, then written. The paste
    // box is typed into through a test text input (integration tests don't
    // register one), so the system clipboard is left alone.
    await openDrawer(tester);
    await tester.tap(find.text('Import'));
    await pumpUntil(tester, find.text('Copy AI instructions'));

    // The decks as text for an AI. Cancelled, since Copy would replace what's
    // on the system clipboard.
    await tester.tap(find.text('Copy my decks'));
    await pumpUntil(tester, find.byType(CopyDecksDialog));
    expect(find.textContaining('215 cards, front and back.'), findsOneWidget);
    await shot(tester, '05b_copy_decks');
    await tester.tap(find.text('Cancel'));
    await pumpUntil(tester, find.byType(CopyDecksDialog), gone: true);

    tester.testTextInput.register();
    await tester.enterText(
      find.byType(TextField),
      'deck,front,back\n'
      'Smoke::Imported,uno,one\n'
      'Smoke::Imported,dos,two\n'
      ',tres,three',
    );
    tester.testTextInput.unregister();
    await pumpUntil(tester, find.text('2 cards into 1 deck'));
    expect(find.text('New decks: Smoke, Smoke::Imported'), findsOneWidget);
    expect(find.text('Row 4: deck path is empty'), findsOneWidget);
    await shot(tester, '06_import_preview');
    await tester.tap(find.text('Import 2 cards'));
    await pumpUntil(tester, find.byType(ImportScreen), gone: true);
    await pumpUntil(tester, find.text('Smoke'));
    await shot(tester, '07_home_after_import');

    // Study: an Again card comes back once its one-minute step has passed,
    // ahead of cards that haven't been shown yet.
    await tester.tap(find.text('Spanish'));
    await pumpUntil(tester, find.byType(DeckDetailScreen));
    await tester.tap(find.text('Study'));
    await pumpUntil(tester, find.text('Tap to reveal'));
    final first = visibleFront();
    await shot(tester, '08_study_first_card');

    await rate(tester, 'Again');
    expect(visibleFront(), isNot(first));

    final stepPassed = DateTime.now().add(const Duration(seconds: 65));
    while (DateTime.now().isBefore(stepPassed)) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    await rate(tester, 'Good');
    await shot(tester, '09_study_again_card_back');
    expect(visibleFront(), first);
    await rate(tester, 'Easy');
    await shot(tester, '20_study_progress');

    // Leave the session normally, so teardown doesn't dispose the app with
    // the study screen still open. Its app bar also shows "Spanish", so wait
    // for the screen itself to go; one more frame then runs the sync resume
    // it schedules on dispose, while the app is still alive.
    await tester.tap(find.byIcon(Icons.close));
    await pumpUntil(tester, find.text('End'));
    await tester.tap(find.text('End'));
    await pumpUntil(tester, find.byType(StudySessionScreen), gone: true);
    await tester.pump();

    await tester.pageBack();
    await pumpUntil(tester, find.byType(DeckDetailScreen), gone: true);
    await shot(tester, '10_home_after_study');

    // Home and stats count what was just studied.
    expect(find.text('1 day'), findsOneWidget);
    await openDrawer(tester);
    await tester.tap(find.text('Stats'));
    await pumpUntil(tester, find.text('Review Stats'));
    expect(find.text('Reviews today'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    await shot(tester, '22_stats_after_study');
    await tester.pageBack();
    await pumpUntil(tester, find.text('Bulk Cards (200)'));

    // Finish a session: the deck has a single card.
    await tester.tap(find.text('X'));
    await pumpUntil(tester, find.byType(DeckDetailScreen));
    await tester.tap(find.text('Study'));
    await pumpUntil(tester, find.text('Tap to reveal'));
    await rate(tester, 'Easy');
    await pumpUntil(tester, find.byType(SessionSummary));
    await shot(tester, '25_session_summary');
    await tester.tap(find.text('Done'));
    await pumpUntil(tester, find.byType(StudySessionScreen), gone: true);
    await tester.pageBack();
    await pumpUntil(tester, find.byType(DeckDetailScreen), gone: true);

    // Search a deck for a card that its page hasn't loaded yet.
    await tester.tap(find.text('Bulk Cards (200)'));
    await pumpUntil(tester, find.byType(DeckDetailScreen));
    tester.testTextInput.register();
    await tester.tap(find.byTooltip('Search cards'));
    await pumpUntil(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'card 187');
    await pumpUntil(tester, find.textContaining('Card 187 front'));
    tester.testTextInput.unregister();
    expect(find.textContaining('Card 1 front'), findsNothing);
    await shot(tester, '13_deck_search');

    // Tick the card found, then the whole deck, and move it all: 200 cards,
    // of which the page has loaded 50.
    await tester.longPress(find.textContaining('Card 187 front'));
    await pumpUntil(tester, find.text('Select'));
    await tester.tap(find.text('Select'));
    await pumpUntil(tester, find.text('1 selected'));
    await tester.tap(find.byIcon(Icons.clear));
    await pumpUntil(tester, find.textContaining('Card 1 front'));
    await tester.tap(find.textContaining('Card 1 front'));
    await pumpUntil(tester, find.text('2 selected'));
    await shot(tester, '14_select_cards');
    await tester.tap(find.byTooltip('Select all'));
    await pumpUntil(tester, find.text('200 selected'));
    await tester.tap(find.byTooltip('Move'));
    await pumpUntil(tester, find.text('Smoke'));
    await tester.tap(find.text('Smoke'));
    await settle(tester);
    await shot(tester, '15_move_cards');
    await tester.tap(find.widgetWithText(FilledButton, 'Move'));
    await pumpUntil(tester, find.text('Moved 200 cards'));
    await pumpUntil(tester, find.text('No cards yet'));
    await shot(tester, '16_cards_moved');
    await pumpUntil(tester, find.text('Moved 200 cards'), gone: true);
    await tester.pageBack();
    await pumpUntil(tester, find.byType(DeckDetailScreen), gone: true);

    // Delete a deck, then bring it back from a backup made before. The file
    // dialog is a native window, so a fake one answers with the file.
    final backup = await BackupService().create();
    final file = File('${Directory.systemTemp.createTempSync().path}/b.json')
      ..writeAsStringSync(backup.encode());
    FilePicker.platform = _FilePickerWith(file.path);
    await tester.longPress(find.text('Spanish'));
    await pumpUntil(tester, find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await pumpUntil(tester, find.text('Delete deck?'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpUntil(tester, find.text('Spanish'), gone: true);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await pumpUntil(tester, find.text('Account'));
    final restore = find.widgetWithText(OutlinedButton, 'Restore');
    await tester.ensureVisible(restore);
    await settle(tester);
    await shot(tester, '17_settings_data');
    await tester.tap(restore);
    await pumpUntil(tester, find.text('Restore this backup?'));
    await shot(tester, '18_restore_backup');
    await tester.tap(find.widgetWithText(TextButton, 'Restore'));
    await pumpUntil(tester, find.text('Backup restored'));
    await pumpUntil(tester, find.text('Backup restored'), gone: true);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(tester, find.text('Spanish'));
    await shot(tester, '19_home_after_restore');
    final restored = await BackupService().create();
    expect(restored.cards.length, backup.cards.length);
    expect(restored.reviews.length, backup.reviews.length);
    file.parent.deleteSync(recursive: true);

    // Study everything from the home screen.
    await tester.tap(find.text('Study'));
    await pumpUntil(tester, find.text('Tap to reveal'));
    expect(find.text('All decks'), findsOneWidget);
    await shot(tester, '11_study_all_decks');

    // Fix a card while studying it: the session goes on with the new text.
    // The editor focuses its first field as it opens, so the test text input
    // has to be there before that.
    tester.testTextInput.register();
    await tester.tap(find.byTooltip('Edit card'));
    await pumpUntil(tester, find.byType(CardFormScreen));
    await tester.enterText(find.byType(TextFormField).first, 'Fixed 妹[いもうと]');
    await settle(tester);
    expect(find.text('Fixed 妹[いもうと]'), findsOneWidget, reason: 'typed');
    tester.testTextInput.unregister();
    await tester.tap(find.text('Save'));
    await pumpUntil(tester, find.byType(CardFormScreen), gone: true);
    expect(find.text('Fixed 妹', findRichText: true), findsOneWidget);
    expect(find.text('Card updated'), findsNothing);
    await shot(tester, '12_study_edited_card');

    // Its furigana is hidden, and shows when the card is held.
    final reading = find.text('いもうと');
    expect(reading, findsNothing);
    await tester.longPress(find.byType(CardSide));
    await settle(tester);
    expect(reading, findsOneWidget);
    await shot(tester, '23_study_furigana_peek');

    // Look at the answer, turn the card back, and rate it from the question.
    await tester.tap(find.text('Tap to reveal'));
    await settle(tester);
    expect(find.text('Tap to reveal'), findsNothing);
    expect(reading, findsOneWidget, reason: 'above the answer');
    await shot(tester, '24_study_furigana_answer');
    await tester.tap(find.byType(CardSide));
    await settle(tester);
    expect(find.text('Tap to reveal'), findsOneWidget);
    expect(reading, findsOneWidget);
    await shot(tester, '21_study_turned_back');
    await tester.tap(find.text('Easy'));
    await settle(tester, 30);
    expect(reading, findsNothing);
    await tester.tap(find.byIcon(Icons.close));
    await pumpUntil(tester, find.text('End'));
    await tester.tap(find.text('End'));
    await pumpUntil(tester, find.byType(StudySessionScreen), gone: true);
    await tester.pump();

    // Write a new card, with a button for its furigana. The side you leave is
    // formatted, and the card flies off to be counted. Not in "Spanish": its
    // row was pressed and held above, and in tests it ignores taps after that.
    await tester.tap(find.text('Programming'));
    await pumpUntil(tester, find.byType(DeckDetailScreen));
    tester.testTextInput.register();
    await tester.tap(find.byType(FloatingActionButton).last);
    await settle(tester);
    await tester.tap(find.byIcon(Icons.style_outlined));
    await pumpUntil(tester, find.byType(CardFormScreen));
    final sides = find.byType(TextFormField);
    await tester.enterText(sides.first, '姉');
    await tester.tap(find.byTooltip('Furigana'));
    await settle(tester);
    expect(find.text('姉（）'), findsOneWidget);
    await tester.enterText(sides.first, '姉（あね）');
    await tester.enterText(sides.at(1), 'older sister');
    await settle(tester);
    expect(find.text('あね'), findsOneWidget);
    await shot(tester, '25_new_card');
    await tester.tap(find.text('Save & Add Another'));
    await pumpUntil(tester, find.text('1 card added'));
    await shot(tester, '26_card_added');
    tester.testTextInput.unregister();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await pumpUntil(tester, find.byType(CardFormScreen), gone: true);
    await tester.pump();
  });
}
