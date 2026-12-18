import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:easy_calculator/features/math_notes/data/repositories/local_note_repository.dart';
import 'package:easy_calculator/features/math_notes/data/repositories/local_note_session_repository.dart';
import 'package:easy_calculator/features/math_notes/domain/models/drawing_stroke.dart';
import 'package:easy_calculator/features/math_notes/domain/models/math_note.dart';
import 'package:easy_calculator/features/math_notes/domain/models/note_block.dart';
import 'package:easy_calculator/features/math_notes/presentation/cubit/note_editor_cubit.dart';

void main() {
  late Directory tempDir;
  late LocalNoteRepository noteRepo;
  late LocalNoteSessionRepository sessionRepo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('note_editor_test_');
    noteRepo = LocalNoteRepository(directoryProvider: () async => tempDir);
    sessionRepo = LocalNoteSessionRepository(
      directoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('NoteEditorCubit - Rich Text Formatting & Operations', () {
    test(
      'Sets title and applies block styling (Heading, Subheading, Title, Body)',
      () {
        final initialNote = MathNote.empty(id: 'test_1');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setTitle('My Geometry Notes');
        expect(cubit.state.note.title, 'My Geometry Notes');

        // Change block type to heading
        cubit.setBlockType(NoteBlockType.heading);
        expect(cubit.state.activeBlockType, NoteBlockType.heading);
        expect(cubit.state.note.blocks.first.type, NoteBlockType.heading);

        // Change block type to subheading
        cubit.setBlockType(NoteBlockType.subheading);
        expect(cubit.state.activeBlockType, NoteBlockType.subheading);
        expect(cubit.state.note.blocks.first.type, NoteBlockType.subheading);

        cubit.close();
      },
    );

    test('Applies inline formatting: bold, italic, underline, and custom text color', () {
      final initialNote = MathNote.empty(id: 'test_2');
      final cubit = NoteEditorCubit(
        initialNote: initialNote,
        noteRepository: noteRepo,
        sessionRepository: sessionRepo,
      );

      cubit.toggleBold();
      cubit.toggleItalic();
      cubit.toggleUnderline();
      cubit.setTextColor('#64AFFA');

      expect(cubit.state.isBold, isTrue);
      expect(cubit.state.isItalic, isTrue);
      expect(cubit.state.isUnderline, isTrue);
      expect(cubit.state.textColorHex, '#64AFFA');

      cubit.updateBlockText(0, 'Hypotenuse formula');
      final span = cubit.state.note.blocks.first.spans.first;
      expect(span.text, 'Hypotenuse formula');
      expect(span.isBold, isTrue);
      expect(span.isItalic, isTrue);
      expect(span.isUnderline, isTrue);
      expect(span.colorHex, '#64AFFA');

      cubit.close();
    });

    test(
      'Bullet list: Populated bullet on Enter creates next bullet block',
      () {
        final initialNote = MathNote.empty(id: 'test_bullet_1');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        // Toggle bullet list
        cubit.toggleBulletList();
        expect(cubit.state.activeBlockType, NoteBlockType.bullet);

        // Populate bullet text
        cubit.updateBlockText(0, 'First list item');

        // Press Enter on populated bullet
        cubit.handleEnter(0);

        expect(cubit.state.note.blocks.length, 2);
        expect(cubit.state.note.blocks[0].type, NoteBlockType.bullet);
        expect(cubit.state.note.blocks[0].plainText, 'First list item');
        expect(cubit.state.note.blocks[1].type, NoteBlockType.bullet);
        expect(cubit.state.note.blocks[1].plainText, '');
        expect(cubit.state.activeBlockIndex, 1);
        expect(cubit.state.activeBlockType, NoteBlockType.bullet);

        cubit.close();
      },
    );

    test(
      'Bullet list: Empty bullet on Enter exits bullet list mode to body',
      () {
        final initialNote = MathNote.empty(id: 'test_bullet_2');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.toggleBulletList();
        expect(cubit.state.activeBlockType, NoteBlockType.bullet);

        // Current bullet is empty -> press Enter
        cubit.handleEnter(0);

        expect(cubit.state.note.blocks.length, 1);
        expect(cubit.state.note.blocks.first.type, NoteBlockType.body);
        expect(cubit.state.activeBlockType, NoteBlockType.body);

        cubit.close();
      },
    );
  });

  group('NoteEditorCubit - Freehand Drawing & Vector Preservation', () {
    test(
      'Draws freehand strokes, preserves vector geometry, color, and width',
      () {
        final initialNote = MathNote.empty(id: 'test_draw');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setDrawingMode(true);
        cubit.setDrawingColor('#EF4444');
        cubit.setDrawingStrokeWidth(4.5);

        cubit.startStroke(10.0, 20.0);
        cubit.addStrokePoint(15.0, 25.0);
        cubit.addStrokePoint(30.0, 40.0);
        cubit.endStroke();

        expect(cubit.state.note.drawings.length, 1);
        final stroke = cubit.state.note.drawings.first;
        expect(stroke.colorHex, '#EF4444');
        expect(stroke.strokeWidth, 4.5);
        expect(stroke.points.length, 3);
        expect(stroke.points[0].x, 10.0);
        expect(stroke.points[0].y, 20.0);
        expect(stroke.points[2].x, 30.0);
        expect(stroke.points[2].y, 40.0);

        // Drawing does not corrupt or erase typed blocks
        expect(cubit.state.note.blocks.isNotEmpty, isTrue);

        cubit.close();
      },
    );

    test('Clears drawings properly', () {
      final initialNote = MathNote.empty(id: 'test_draw_clear');
      final cubit = NoteEditorCubit(
        initialNote: initialNote,
        noteRepository: noteRepo,
        sessionRepository: sessionRepo,
      );

      cubit.startStroke(5, 5);
      cubit.endStroke();
      expect(cubit.state.note.drawings.length, 1);

      cubit.clearDrawings();
      expect(cubit.state.note.drawings, isEmpty);

      cubit.close();
    });
  });

  group('NoteEditorCubit - Undo & Redo', () {
    test('Undo reverses typing and formatting edits, redo reapplies them', () {
      final initialNote = MathNote.empty(id: 'test_undo');
      final cubit = NoteEditorCubit(
        initialNote: initialNote,
        noteRepository: noteRepo,
        sessionRepository: sessionRepo,
      );

      expect(cubit.state.canUndo, isFalse);

      cubit.setTitle('Original Title');
      expect(cubit.state.canUndo, isTrue);

      cubit.setTitle('Updated Title');
      expect(cubit.state.note.title, 'Updated Title');

      cubit.undo();
      expect(cubit.state.note.title, 'Original Title');
      expect(cubit.state.canRedo, isTrue);

      cubit.redo();
      expect(cubit.state.note.title, 'Updated Title');

      cubit.close();
    });
  });

  group('NoteEditorCubit - Autosave & Session Draft Persistence', () {
    test('Autosaves note to repository and saves session draft', () async {
      final initialNote = MathNote.empty(id: 'test_autosave');
      final cubit = NoteEditorCubit(
        initialNote: initialNote,
        noteRepository: noteRepo,
        sessionRepository: sessionRepo,
        isNewNote: true,
      );

      cubit.setTitle('Autosave Note');
      cubit.updateBlockText(0, 'Important mathematical thoughts');

      // Force immediate flush
      await cubit.saveNow();

      final saved = await noteRepo.getNoteById('test_autosave');
      expect(saved, isNotNull);
      expect(saved!.title, 'Autosave Note');
      expect(saved.plainTextPreview, 'Important mathematical thoughts');

      // Session draft was also persisted
      final session = await sessionRepo.loadSession();
      expect(session, isNotNull);
      expect(session!.draftNote.id, 'test_autosave');
      expect(session.isNewNote, isTrue);

      // Exiting editor via closeAndFlush clears the temporary draft session
      await cubit.closeAndFlush();
      final sessionAfterClose = await sessionRepo.loadSession();
      expect(sessionAfterClose, isNull);

      await cubit.close();
    });
  });

  group(
    'Freeform Inline Drawing - Positioning, Eraser, Tools & Persistence',
    () {
      test('Persists multiple drawings at distinct document positions with referenceWidth', () async {
        final initialNote = MathNote.empty(id: 'test_freeform_persist');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setTitle('Geometry Proofs');
        cubit.updateBlockText(0, 'Triangle ABC');

        cubit.setDrawingMode(true);
        cubit.setDrawingColor('#64AFFA');
        cubit.setDrawingStrokeWidth(4.0);
        // Stroke 1: near top (above/near title)
        cubit.commitStroke(const [
          StrokePoint(x: 20, y: 15),
          StrokePoint(x: 120, y: 40),
        ], referenceWidth: 360.0);
        // Stroke 2: further down the scrolled note page
        cubit.setDrawingColor('#EF4444');
        cubit.setDrawingStrokeWidth(7.0);
        cubit.commitStroke(const [
          StrokePoint(x: 50, y: 680),
          StrokePoint(x: 240, y: 760),
        ], referenceWidth: 360.0);

        await cubit.saveNow();
        await cubit.close();

        // Reload note from repository (simulates reopening saved Math Note)
        final reloaded = await noteRepo.getNoteById('test_freeform_persist');
        expect(reloaded, isNotNull);
        expect(reloaded!.drawings.length, 2);
        expect(
          reloaded.drawings[0].points.first,
          const StrokePoint(x: 20, y: 15),
        );
        expect(reloaded.drawings[0].referenceWidth, 360.0);
        expect(reloaded.drawings[0].colorHex, '#64AFFA');
        expect(
          reloaded.drawings[1].points.first,
          const StrokePoint(x: 50, y: 680),
        );
        expect(
          reloaded.drawings[1].points.last,
          const StrokePoint(x: 240, y: 760),
        );
        expect(reloaded.drawings[1].colorHex, '#EF4444');
        expect(reloaded.drawings[1].strokeWidth, 7.0);
      });

      test('Responsive coordinate mapping keeps 1:1 alignment when fitting and scales down only on narrower viewports', () {
        const stroke = DrawingStroke(
          points: [StrokePoint(x: 100, y: 200), StrokePoint(x: 600, y: 260)],
          colorHex: '#64AFFA',
          strokeWidth: 3.0,
          referenceWidth: 800.0,
        );

        // Same width (800) or wider (1000): exact 1:1 coordinates
        expect(stroke.horizontalScaleForWidth(800.0), 1.0);
        expect(stroke.horizontalScaleForWidth(1000.0), 1.0);
        expect(
          stroke.resolvePoint(stroke.points.last, currentWidth: 800.0),
          const StrokePoint(x: 600, y: 260),
        );

        // Narrower portrait viewport (400): scales X proportionally by 400/800 = 0.5
        // while preserving vertical Y document position
        expect(stroke.horizontalScaleForWidth(400.0), closeTo(0.5, 0.001));
        final mapped = stroke.resolvePoint(
          stroke.points.last,
          currentWidth: 400.0,
        );
        expect(mapped.x, closeTo(300.0, 0.01));
        expect(mapped.y, 260.0);

        // Stroke on left side (maxX = 180) stays 1:1 on portrait (400) and landscape (800)
        const leftStroke = DrawingStroke(
          points: [StrokePoint(x: 20, y: 80), StrokePoint(x: 180, y: 80)],
          colorHex: '#000000',
          referenceWidth: 800.0,
        );
        expect(leftStroke.horizontalScaleForWidth(400.0), 1.0);
        expect(leftStroke.horizontalScaleForWidth(800.0), 1.0);
      });

      test('Eraser removes touched strokes via segment hit-testing and groups one swipe into a single Undo step', () {
        final initialNote = MathNote.empty(id: 'test_eraser_undo');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setDrawingMode(true);
        // Stroke 1: horizontal line at y = 100
        cubit.commitStroke(const [
          StrokePoint(x: 20, y: 100),
          StrokePoint(x: 220, y: 100),
        ], referenceWidth: 360.0);
        // Stroke 2: horizontal line at y = 200
        cubit.commitStroke(const [
          StrokePoint(x: 20, y: 200),
          StrokePoint(x: 220, y: 200),
        ], referenceWidth: 360.0);
        // Stroke 3: untouched line far below at y = 500
        cubit.commitStroke(const [
          StrokePoint(x: 20, y: 500),
          StrokePoint(x: 220, y: 500),
        ], referenceWidth: 360.0);
        expect(cubit.state.note.drawings.length, 3);

        // Switch to eraser and drag vertically from y=80 to y=220 at x=120 (crossing strokes 1 & 2)
        cubit.setDrawingTool(DrawingTool.eraser);
        expect(cubit.state.activeDrawingTool, DrawingTool.eraser);

        cubit.beginErasing();
        cubit.eraseAt(120, 80, currentWidth: 360.0);
        cubit.eraseAt(120, 220, currentWidth: 360.0); // fast swipe interpolated
        cubit.endErasing();

        // Strokes 1 and 2 erased; Stroke 3 remains intact
        expect(cubit.state.note.drawings.length, 1);
        expect(cubit.state.note.drawings.first.points.first.y, 500.0);

        // Single Undo restores BOTH erased strokes from that swipe
        cubit.undo();
        expect(cubit.state.note.drawings.length, 3);

        // Single Redo re-applies the erase swipe
        cubit.redo();
        expect(cubit.state.note.drawings.length, 1);

        cubit.close();
      });

      test('Cancelling an erase swipe (e.g. on two-finger scroll) restores touched strokes without polluting undo stack', () {
        final initialNote = MathNote.empty(id: 'test_eraser_cancel');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setDrawingMode(true);
        cubit.commitStroke(const [
          StrokePoint(x: 50, y: 50),
          StrokePoint(x: 150, y: 50),
        ], referenceWidth: 360.0);
        expect(cubit.state.note.drawings.length, 1);

        cubit.setDrawingTool(DrawingTool.eraser);
        cubit.beginErasing();
        cubit.eraseAt(100, 50, currentWidth: 360.0);
        expect(cubit.state.note.drawings, isEmpty);

        // Two-finger scroll cancels the accidental erase
        cubit.cancelErasing();
        expect(cubit.state.note.drawings.length, 1);

        cubit.close();
      });

      test('Interleaved text editing and drawing undo/redo preserves both text and drawings cleanly', () {
        final initialNote = MathNote.empty(id: 'test_interleaved');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        // 1. Type text
        cubit.updateBlockText(0, 'Step 1: x + 2 = 5');

        // 2. Switch to drawing and add stroke
        cubit.setDrawingMode(true);
        cubit.commitStroke(const [
          StrokePoint(x: 10, y: 120),
          StrokePoint(x: 90, y: 160),
        ], referenceWidth: 360.0);

        // 3. Switch back to typing and edit text
        cubit.setDrawingMode(false);
        cubit.updateBlockText(0, 'Step 1: x + 2 = 5 => x = 3');

        expect(
          cubit.state.note.blocks.first.plainText,
          'Step 1: x + 2 = 5 => x = 3',
        );
        expect(cubit.state.note.drawings.length, 1);

        // Undo text edit -> drawing remains!
        cubit.undo();
        expect(cubit.state.note.blocks.first.plainText, 'Step 1: x + 2 = 5');
        expect(cubit.state.note.drawings.length, 1);

        // Undo drawing -> first text remains!
        cubit.undo();
        expect(cubit.state.note.blocks.first.plainText, 'Step 1: x + 2 = 5');
        expect(cubit.state.note.drawings, isEmpty);

        // Redo drawing -> drawing returns!
        cubit.redo();
        expect(cubit.state.note.drawings.length, 1);
        expect(cubit.state.note.blocks.first.plainText, 'Step 1: x + 2 = 5');

        // Redo text edit -> both restored!
        cubit.redo();
        expect(
          cubit.state.note.blocks.first.plainText,
          'Step 1: x + 2 = 5 => x = 3',
        );
        expect(cubit.state.note.drawings.length, 1);

        cubit.close();
      });

      test('Selecting drawing color or stroke width automatically switches active tool back to Pen', () {
        final initialNote = MathNote.empty(id: 'test_tool_switch');
        final cubit = NoteEditorCubit(
          initialNote: initialNote,
          noteRepository: noteRepo,
          sessionRepository: sessionRepo,
        );

        cubit.setDrawingMode(true);
        expect(cubit.state.activeDrawingTool, DrawingTool.pen);

        cubit.setDrawingTool(DrawingTool.eraser);
        expect(cubit.state.activeDrawingTool, DrawingTool.eraser);

        cubit.setDrawingColor('#10B981');
        expect(cubit.state.activeDrawingTool, DrawingTool.pen);

        cubit.setDrawingTool(DrawingTool.scroll);
        expect(cubit.state.activeDrawingTool, DrawingTool.scroll);

        cubit.setDrawingStrokeWidth(7.0);
        expect(cubit.state.activeDrawingTool, DrawingTool.pen);

        cubit.close();
      });
    },
  );
}
