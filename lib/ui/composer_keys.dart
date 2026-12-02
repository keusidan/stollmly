import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keyboard action for the chat composer.
enum ComposerKeyAction {
  send,
  newline,
  consume,
  passthrough,
}

/// Handles key events for a chat composer text field.
///
/// - Enter sends when [sendOnEnter] is true.
/// - Ctrl/Cmd+Enter always sends.
/// - Shift+Enter always inserts a newline.
/// - IME composing is never intercepted.
KeyEventResult handleComposerKey(
  FocusNode node,
  KeyEvent event, {
  required bool sendOnEnter,
  required TextEditingController controller,
}) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }

  final key = event.logicalKey;
  final isEnter = key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter;
  if (!isEnter) return KeyEventResult.ignored;

  // Never interfere while the IME is composing.
  final composing = controller.value.composing;
  if (composing.isValid && !composing.isCollapsed) {
    return KeyEventResult.ignored;
  }

  final pressed = HardwareKeyboard.instance.logicalKeysPressed;
  final shift = pressed.contains(LogicalKeyboardKey.shiftLeft) ||
      pressed.contains(LogicalKeyboardKey.shiftRight);
  final ctrl = pressed.contains(LogicalKeyboardKey.controlLeft) ||
      pressed.contains(LogicalKeyboardKey.controlRight) ||
      pressed.contains(LogicalKeyboardKey.metaLeft) ||
      pressed.contains(LogicalKeyboardKey.metaRight);

  final ComposerKeyAction action;
  if (ctrl) {
    action = ComposerKeyAction.send;
  } else if (shift) {
    action = ComposerKeyAction.newline;
  } else if (sendOnEnter) {
    action = event is KeyRepeatEvent
        ? ComposerKeyAction.consume
        : ComposerKeyAction.send;
  } else {
    action = ComposerKeyAction.newline;
  }

  switch (action) {
    case ComposerKeyAction.send:
      return KeyEventResult.ignored; // Caller handles send via Shortcuts/Actions or checks.
    case ComposerKeyAction.consume:
      return KeyEventResult.handled;
    case ComposerKeyAction.passthrough:
      return KeyEventResult.ignored;
    case ComposerKeyAction.newline:
      final value = controller.value;
      final selection = value.selection;
      if (!selection.isValid) return KeyEventResult.ignored;
      final text = value.text;
      final start = selection.start;
      final end = selection.end;
      final next = text.replaceRange(start, end, '\n');
      controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: start + 1),
      );
      return KeyEventResult.handled;
  }
}

/// Returns true when the key event should trigger send.
///
/// This is a pure helper so widgets can decide send behavior without
/// duplicating IME/modifier logic.
bool shouldSendComposerKey(
  KeyEvent event, {
  required bool sendOnEnter,
  required TextEditingController controller,
}) {
  if (event is! KeyDownEvent) return false;
  final key = event.logicalKey;
  final isEnter = key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter;
  if (!isEnter) return false;

  final composing = controller.value.composing;
  if (composing.isValid && !composing.isCollapsed) return false;

  final pressed = HardwareKeyboard.instance.logicalKeysPressed;
  final shift = pressed.contains(LogicalKeyboardKey.shiftLeft) ||
      pressed.contains(LogicalKeyboardKey.shiftRight);
  final ctrl = pressed.contains(LogicalKeyboardKey.controlLeft) ||
      pressed.contains(LogicalKeyboardKey.controlRight) ||
      pressed.contains(LogicalKeyboardKey.metaLeft) ||
      pressed.contains(LogicalKeyboardKey.metaRight);
  if (ctrl) return true;
  if (shift) return false;
  return sendOnEnter;
}
