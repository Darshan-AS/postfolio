import 'dart:async';

import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Displays a subtle one-tap clipboard paste chip directly below a copy-paste-heavy
/// form field (e.g. CIF, Aadhaar, PAN, Account No.) when the field gains focus and
/// the clipboard holds a matching value.
class AppClipboardSuggestion extends StatefulWidget {
  const AppClipboardSuggestion({
    super.key,
    required this.focusNode,
    required this.controller,
    required this.onApply,
    this.predicate,
    this.transform,
  });

  final FocusNode focusNode;
  final TextEditingController controller;
  final ValueChanged<String> onApply;

  /// Optional matcher so only values shaped like this field's format are suggested.
  final bool Function(String text)? predicate;

  /// Optional normalizer applied before displaying and filling the suggestion.
  final String Function(String text)? transform;

  @override
  State<AppClipboardSuggestion> createState() => _AppClipboardSuggestionState();
}

class _AppClipboardSuggestionState extends State<AppClipboardSuggestion> {
  String? _suggestion;
  bool _wasFocused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant AppClipboardSuggestion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      widget.controller.addListener(_handleTextChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    super.dispose();
  }

  void _handleFocusChange() {
    final isFocused = widget.focusNode.hasFocus;
    if (isFocused && !_wasFocused) {
      unawaited(_readClipboard());
    } else if (!isFocused && _suggestion != null) {
      setState(() => _suggestion = null);
    }
    _wasFocused = isFocused;
  }

  void _handleTextChange() {
    if (_suggestion != null && widget.controller.text.trim() == _suggestion) {
      setState(() => _suggestion = null);
    }
  }

  Future<void> _readClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted || !widget.focusNode.hasFocus) return;
      final raw = data?.text?.trim();
      if (raw == null || raw.isEmpty) return;
      if (widget.predicate != null && !widget.predicate!(raw)) return;
      final value = widget.transform != null ? widget.transform!(raw) : raw;
      if (value.isEmpty || value == widget.controller.text.trim()) return;
      setState(() => _suggestion = value);
    } catch (_) {
      // Clipboard may be unavailable on restricted platforms or tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggestion = _suggestion;
    if (suggestion == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.paddingXs),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: ActionChip(
          avatar: AppIcon(
            HugeIcons.strokeRoundedCopy01,
            size: AppDimensions.iconSm,
            color: scheme.primary,
          ),
          label: Text(
            t.common.pasteSuggestion(value: suggestion),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onPressed: () {
            widget.onApply(suggestion);
            setState(() => _suggestion = null);
          },
        ),
      ),
    );
  }
}
