import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:easy_calculator/core/theme/app_theme.dart';
import 'package:easy_calculator/features/math_notes/domain/models/drawing_stroke.dart';
import 'package:easy_calculator/features/math_notes/domain/models/math_note.dart';
import 'package:easy_calculator/features/math_notes/domain/models/note_block.dart';
import 'package:easy_calculator/features/math_notes/domain/models/note_editing_session.dart';
import 'package:easy_calculator/features/math_notes/domain/repositories/note_repository.dart';
import 'package:easy_calculator/features/math_notes/domain/repositories/note_session_repository.dart';
import 'package:easy_calculator/features/math_notes/presentation/screens/note_editor_screen.dart';
import 'package:easy_calculator/features/math_notes/presentation/widgets/drawing_canvas_view.dart';

class _InMemoryNoteRepository implements NoteRepository {
  final Map<String, MathNote> _store = {};

  @override
  Future<List<MathNote>> getAllNotes({bool newestFirst = true}) async =>
      _store.values.toList();

  @override
  Future<MathNote?> getNoteById(String id) async => _store[id];

  @override
  Future<void> saveNote(MathNote note) async {
    _store[note.id] = note;
  }

  @override
  Future<void> deleteNotes(List<String> ids) async {
    for (final id in ids) {
      _store.remove(id);
    }
  }

  @override
  Future<List<MathNote>> searchNotes(
    String query, {
    bool newestFirst = true,
  }) async => _store.values.toList();
}

class _InMemorySessionRepository implements NoteSessionRepository {
  NoteEditingSession? _session;

  @override
  Future<void> saveSession(NoteEditingSession session) async {
    _session = session;
  }

  @override
  Future<NoteEditingSession?> loadSession() async => _session;

  @override
  Future<void> clearSession() async {
    _session = null;
  }
}

void main() {
  late _InMemoryNoteRepository noteRepo;
  late _InMemorySessionRepository sessionRepo;

  setUp(() {
    noteRepo = _InMemoryNoteRepository();
    sessionRepo = _InMemorySessionRepository();
  });

  Widget buildApp(Widget home, {ThemeMode themeMode = ThemeMode.light}) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: home,
    );
  }

  group('Freeform Inline Drawing Widget Tests', () {
    testWidgets(
      'Draws directly on note page in multiple areas without separate Drawing Canvas box, persists and restores on reopen',
      (tester) async {
        final note = MathNote(
          id: 'freeform_1',
          title: 'Inline Sketch Note',
          blocks: const [
            NoteBlock(
              id: 'b0',
              type: NoteBlockType.body,
              spans: [TextSpanData(text: 'Formula: E = mc^2')],
            ),
          ],
          createdAt: DateTime(2026, 12, 18),
          updatedAt: DateTime(2026, 12, 18),
        );

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Separate Drawing Canvas box must not exist
        expect(find.text('Drawing Canvas'), findsNothing);
        expect(find.text('Edit Drawing'), findsNothing);

        // Activate drawing mode
        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();

        expect(find.text('Drawing'), findsOneWidget);
        expect(find.text('Drawing Canvas'), findsNothing);

        final overlayFinder = find.byKey(
          const ValueKey('freeform_drawing_overlay'),
        );
        expect(overlayFinder, findsOneWidget);
        final overlayTopLeft = tester.getTopLeft(overlayFinder);

        // Stroke 1: draw near top of page (over/around text)
        await tester.dragFrom(
          overlayTopLeft + const Offset(30, 60),
          const Offset(110, 30),
        );
        await tester.pumpAndSettle();

        // Stroke 2: draw further below typed text
        await tester.dragFrom(
          overlayTopLeft + const Offset(40, 260),
          const Offset(140, 50),
        );
        await tester.pumpAndSettle();

        // Verify both strokes are rendered on the overlay
        var overlayWidget = tester.widget<FreeformDrawingOverlay>(
          overlayFinder,
        );
        expect(overlayWidget.strokes.length, 2);
        expect(overlayWidget.strokes[0].points.first.y, closeTo(60, 5));
        expect(overlayWidget.strokes[1].points.first.y, closeTo(260, 5));

        // Wait for debounced autosave (300ms)
        await tester.pump(const Duration(milliseconds: 400));

        // Verify saved in repository
        final saved = await noteRepo.getNoteById('freeform_1');
        expect(saved, isNotNull);
        expect(saved!.drawings.length, 2);
        expect(saved.blocks.first.plainText, 'Formula: E = mc^2');

        // Reopen the saved note in a brand new NoteEditorScreen
        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              key: const ValueKey('reopened_editor'),
              note: saved,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Both drawings are immediately visible in their original positions (even in typing mode!)
        final reopenedOverlay = tester.widget<FreeformDrawingOverlay>(
          overlayFinder,
        );
        expect(reopenedOverlay.isDrawingMode, isFalse);
        expect(reopenedOverlay.strokes.length, 2);
        expect(reopenedOverlay.strokes[0].points.first.y, closeTo(60, 5));
        expect(reopenedOverlay.strokes[1].points.first.y, closeTo(260, 5));
      },
    );

    testWidgets(
      'Mode isolation: drawing gestures do not focus text fields, and typing mode drags do not create strokes',
      (tester) async {
        final note = MathNote.empty(id: 'mode_isolation');

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final overlayFinder = find.byKey(
          const ValueKey('freeform_drawing_overlay'),
        );

        // In Typing Mode: dragging across the page must NOT create strokes
        final topLeft = tester.getTopLeft(overlayFinder);
        await tester.dragFrom(
          topLeft + const Offset(50, 120),
          const Offset(100, 40),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes,
          isEmpty,
        );

        // Type into the first block
        await tester.enterText(
          find.widgetWithText(TextField, 'Start typing...'),
          'Typed before drawing',
        );
        await tester.pumpAndSettle();
        expect(find.text('Typed before drawing'), findsOneWidget);

        // Switch to Drawing Mode -> keyboard/focus dismissed, TextFields disabled
        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();

        final textFieldsInDrawMode = tester.widgetList<TextField>(
          find.byType(TextField),
        );
        for (final tf in textFieldsInDrawMode) {
          expect(tf.enabled, isFalse);
        }

        // Draw a stroke directly across the text area
        await tester.dragFrom(
          topLeft + const Offset(30, 80),
          const Offset(120, 10),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );

        // Switch back to Typing Mode via Done and continue editing text without losing drawings
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Typed before drawing'),
          'Typed before and after drawing',
        );
        await tester.pumpAndSettle();

        expect(find.text('Typed before and after drawing'), findsOneWidget);
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );
      },
    );

    testWidgets(
      'Eraser tool erases touched strokes and Undo/Redo restores and reapplies drawing & erase actions',
      (tester) async {
        final note = MathNote.empty(id: 'eraser_ui_test');

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();

        final overlayFinder = find.byKey(
          const ValueKey('freeform_drawing_overlay'),
        );
        final topLeft = tester.getTopLeft(overlayFinder);

        // Draw Stroke 1 at y = 100
        await tester.dragFrom(
          topLeft + const Offset(40, 100),
          const Offset(140, 0),
        );
        await tester.pumpAndSettle();

        // Draw Stroke 2 at y = 260
        await tester.dragFrom(
          topLeft + const Offset(40, 260),
          const Offset(140, 0),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          2,
        );

        // Select Eraser tool
        await tester.tap(find.byTooltip('Eraser'));
        await tester.pumpAndSettle();
        expect(find.text('Erasing'), findsOneWidget);

        // Drag eraser across Stroke 1 at y = 100 (leaving Stroke 2 at y = 260 intact)
        await tester.dragFrom(
          topLeft + const Offset(100, 80),
          const Offset(0, 40),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );
        expect(
          tester
              .widget<FreeformDrawingOverlay>(overlayFinder)
              .strokes
              .first
              .points
              .first
              .y,
          closeTo(260, 5),
        );

        // Tap Undo -> restores Stroke 1
        await tester.tap(find.byTooltip('Undo'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          2,
        );

        // Tap Redo -> re-erases Stroke 1
        await tester.tap(find.byTooltip('Redo'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );
      },
    );

    testWidgets(
      'Scroll tool in drawing mode allows scrolling down a long note and continuing to draw',
      (tester) async {
        // Create a long note that requires scrolling
        final longBlocks = List.generate(
          24,
          (i) => NoteBlock(
            id: 'b_$i',
            type: NoteBlockType.body,
            spans: [
              TextSpanData(text: 'Line $i: Mathematical derivation step'),
            ],
          ),
        );
        final note = MathNote(
          id: 'scroll_draw_test',
          title: 'Long Derivation',
          blocks: longBlocks,
          createdAt: DateTime(2026, 12, 18),
          updatedAt: DateTime(2026, 12, 18),
        );

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter drawing mode
        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();

        final overlayFinder = find.byKey(
          const ValueKey('freeform_drawing_overlay'),
        );

        // Draw Stroke 1 near top
        await tester.dragFrom(const Offset(80, 180), const Offset(100, 20));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );
        final firstStrokeY = tester
            .widget<FreeformDrawingOverlay>(overlayFinder)
            .strokes
            .first
            .points
            .first
            .y;

        // Switch to Scroll tool and scroll down
        await tester.tap(find.byTooltip('Scroll page'));
        await tester.pumpAndSettle();
        expect(find.text('Scroll Mode'), findsOneWidget);

        await tester.drag(
          find.byKey(const ValueKey('note_editor_scroll_view')),
          const Offset(0, -350),
        );
        await tester.pumpAndSettle();

        // Scrolling must NOT have added any stroke
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes.length,
          1,
        );

        // Switch back to Pen and draw at the scrolled position
        await tester.tap(find.byTooltip('Pen'));
        await tester.pumpAndSettle();
        expect(find.text('Drawing'), findsOneWidget);

        await tester.dragFrom(const Offset(80, 250), const Offset(100, 20));
        await tester.pumpAndSettle();

        final strokes = tester
            .widget<FreeformDrawingOverlay>(overlayFinder)
            .strokes;
        expect(strokes.length, 2);
        // Second stroke should be significantly lower in document coordinates than first
        expect(strokes[1].points.first.y, greaterThan(firstStrokeY + 200));
      },
    );

    testWidgets(
      'Two-finger drag scrolls the note in Pen mode without creating accidental strokes',
      (tester) async {
        final longBlocks = List.generate(
          24,
          (i) => NoteBlock(
            id: 'b2_$i',
            type: NoteBlockType.body,
            spans: [TextSpanData(text: 'Paragraph $i: Freeform canvas test')],
          ),
        );
        final note = MathNote(
          id: 'two_finger_scroll_test',
          title: 'Two Finger Scroll',
          blocks: longBlocks,
          createdAt: DateTime(2026, 12, 18),
          updatedAt: DateTime(2026, 12, 18),
        );

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();

        final overlayFinder = find.byKey(
          const ValueKey('freeform_drawing_overlay'),
        );

        // Two-finger vertical drag upward (scroll down)
        final g1 = await tester.startGesture(
          const Offset(120, 420),
          pointer: 1,
        );
        final g2 = await tester.startGesture(
          const Offset(200, 420),
          pointer: 2,
        );
        await tester.pump();
        await g1.moveBy(const Offset(0, -180));
        await g2.moveBy(const Offset(0, -180));
        await tester.pump();
        await g1.up();
        await g2.up();
        await tester.pumpAndSettle();

        // Must have created zero strokes while scrolling with two fingers
        expect(
          tester.widget<FreeformDrawingOverlay>(overlayFinder).strokes,
          isEmpty,
        );

        // Confirm scroll offset moved down
        final scrollView = tester.widget<SingleChildScrollView>(
          find.byKey(const ValueKey('note_editor_scroll_view')),
        );
        expect(scrollView.controller!.offset, greaterThan(100));
      },
    );

    testWidgets(
      'Renders cleanly in both portrait and landscape orientations and dark theme without overflow',
      (tester) async {
        final note = MathNote(
          id: 'orientation_test',
          title: 'Responsive Sketch',
          blocks: const [
            NoteBlock(
              id: 'b0',
              type: NoteBlockType.body,
              spans: [TextSpanData(text: 'y = mx + b')],
            ),
          ],
          drawings: const [
            DrawingStroke(
              points: [StrokePoint(x: 40, y: 120), StrokePoint(x: 240, y: 180)],
              colorHex: '#64AFFA',
              strokeWidth: 4.0,
              referenceWidth: 360.0,
            ),
          ],
          createdAt: DateTime(2026, 12, 18),
          updatedAt: DateTime(2026, 12, 18),
        );

        // Portrait (compact phone: 360x740 logical px)
        tester.view.physicalSize = const Size(1080, 2220);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          buildApp(
            NoteEditorScreen(
              note: note,
              noteRepository: noteRepo,
              sessionRepository: sessionRepo,
            ),
            themeMode: ThemeMode.dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Freehand drawing'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Rotate to Landscape (800x360 logical px)
        tester.view.physicalSize = const Size(2400, 1080);
        tester.view.devicePixelRatio = 3.0;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Existing drawing and active drawing mode preserved across orientation change
        final overlay = tester.widget<FreeformDrawingOverlay>(
          find.byKey(const ValueKey('freeform_drawing_overlay')),
        );
        expect(overlay.isDrawingMode, isTrue);
        expect(overlay.strokes.length, 1);
      },
    );
  });
}
