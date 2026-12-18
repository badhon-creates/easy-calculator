import 'package:flutter/material.dart';
import 'package:easy_calculator/core/theme/app_theme.dart';
import 'package:easy_calculator/features/math_notes/domain/models/drawing_stroke.dart';
import 'package:easy_calculator/features/math_notes/presentation/cubit/note_editor_cubit.dart';
import 'package:easy_calculator/features/math_notes/presentation/cubit/note_editor_state.dart';
import 'package:easy_calculator/features/math_notes/presentation/widgets/drawing_canvas_view.dart';
import 'package:easy_calculator/features/math_notes/presentation/widgets/drawing_color_picker_dialog.dart';

/// Toolbar presented when freehand drawing mode is active.
/// Lets the user switch between Pen, Eraser, and Scroll tools, select stroke
/// color (via quick presets or full color wheel dialog), choose stroke width,
/// clear drawings, or return to typing mode.
class DrawingColorPickerToolbar extends StatelessWidget {
  const DrawingColorPickerToolbar({
    super.key,
    required this.cubit,
    required this.state,
  });

  final NoteEditorCubit cubit;
  final NoteEditorState state;

  static const List<String> _colors = [
    '#64AFFA', // Approved brand blue
    '#000000', // Black
    '#FFFFFF', // White
    '#EF4444', // Red
    '#10B981', // Green
    '#F59E0B', // Amber
    '#8B5CF6', // Purple
  ];

  static const List<double> _widths = [2.0, 4.0, 7.0];

  Future<void> _openFullColorPicker(BuildContext context) async {
    final chosenHex = await DrawingColorPickerDialog.show(
      context,
      initialColorHex: state.drawingColorHex,
    );
    if (chosenHex != null) {
      cubit.setDrawingColor(chosenHex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.calcColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCustomColorActive = !_colors.contains(state.drawingColorHex);
    final isPenActive = state.activeDrawingTool == DrawingTool.pen;
    final isEraserActive = state.activeDrawingTool == DrawingTool.eraser;
    final isScrollActive = state.activeDrawingTool == DrawingTool.scroll;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: colors.backgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white12 : colors.numberButtonBorder,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Horizontally scrollable drawing controls to prevent overflow on any screen width
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pen Tool
                    _buildToolIconButton(
                      context,
                      icon: Icons.edit_rounded,
                      tooltip: 'Pen',
                      isSelected: isPenActive,
                      onTap: () => cubit.setDrawingTool(DrawingTool.pen),
                    ),
                    const SizedBox(width: 4),

                    // Eraser Tool
                    _buildToolIconButton(
                      context,
                      icon: Icons.auto_fix_normal_rounded,
                      tooltip: 'Eraser',
                      isSelected: isEraserActive,
                      onTap: () => cubit.setDrawingTool(DrawingTool.eraser),
                    ),
                    const SizedBox(width: 4),

                    // Scroll / Pan Page Tool (1-finger scroll while in drawing mode)
                    _buildToolIconButton(
                      context,
                      icon: Icons.pan_tool_outlined,
                      tooltip: 'Scroll page',
                      isSelected: isScrollActive,
                      onTap: () => cubit.setDrawingTool(DrawingTool.scroll),
                    ),

                    _buildDivider(isDark, colors),

                    // Full Color Wheel button
                    Tooltip(
                      message: 'Full color wheel & opacity',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openFullColorPicker(context),
                        child: Container(
                          width: 30,
                          height: 30,
                          margin: const EdgeInsets.only(right: 6.0),
                          decoration: BoxDecoration(
                            gradient: const SweepGradient(
                              colors: [
                                Colors.red,
                                Colors.yellow,
                                Colors.green,
                                Colors.cyan,
                                Colors.blue,
                                Colors.purple,
                                Colors.red,
                              ],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (isCustomColorActive && isPenActive)
                                  ? colors.operatorButton
                                  : (isDark
                                        ? Colors.white24
                                        : colors.numberButtonBorder),
                              width: (isCustomColorActive && isPenActive)
                                  ? 2.5
                                  : 1.2,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: isCustomColorActive
                                    ? parseHexColor(state.drawingColorHex)
                                    : (isDark
                                          ? const Color(0xFF1F1C1C)
                                          : Colors.white),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.palette_outlined,
                                size: 12,
                                color: isCustomColorActive
                                    ? (parseHexColor(state.drawingColorHex)
                                                  .computeLuminance() >
                                              0.5
                                          ? Colors.black
                                          : Colors.white)
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Quick color presets
                    ..._colors.map((hex) {
                      final isSelected =
                          state.drawingColorHex == hex && isPenActive;
                      final color = parseHexColor(hex);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: GestureDetector(
                          onTap: () => cubit.setDrawingColor(hex),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? colors.operatorButton
                                    : (isDark
                                          ? Colors.white24
                                          : colors.numberButtonBorder),
                                width: isSelected ? 2.5 : 1.0,
                              ),
                            ),
                            child: isSelected
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: color.computeLuminance() > 0.5
                                        ? Colors.black
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      );
                    }),

                    _buildDivider(isDark, colors),

                    // Stroke widths
                    ..._widths.map((w) {
                      final isSelected =
                          state.drawingStrokeWidth == w && isPenActive;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3.0),
                        child: Tooltip(
                          message: w == 2.0
                              ? 'Thin stroke'
                              : (w == 4.0 ? 'Medium stroke' : 'Thick stroke'),
                          child: GestureDetector(
                            onTap: () => cubit.setDrawingStrokeWidth(w),
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colors.operatorButton.withValues(
                                        alpha: 0.2,
                                      )
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                              ),
                              child: Container(
                                width: w * 2.2,
                                height: w * 2.2,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? colors.operatorButton
                                      : colors.textSecondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),

                    _buildDivider(isDark, colors),

                    // Clear all drawings button
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: state.note.hasDrawings
                            ? colors.textSecondary
                            : colors.disabledColor,
                        size: 20,
                      ),
                      tooltip: 'Clear drawings',
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: state.note.hasDrawings
                          ? cubit.clearDrawings
                          : null,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Done drawing button (pinned on right for instant mode exit)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.operatorButton,
                foregroundColor: colors.operatorText,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: const Size(56, 32),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.0),
                ),
              ),
              onPressed: () => cubit.setDrawingMode(false),
              child: const Text(
                'Done',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolIconButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final colors = context.calcColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10.0),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? colors.operatorButton : Colors.transparent,
              borderRadius: BorderRadius.circular(10.0),
            ),
            child: Icon(
              icon,
              size: 19,
              color: isSelected ? colors.operatorText : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(bool isDark, CalculatorColors colors) {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 8.0),
      color: isDark ? Colors.white12 : colors.numberButtonBorder,
    );
  }
}
