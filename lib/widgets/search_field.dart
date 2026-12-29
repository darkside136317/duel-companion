import 'package:flutter/material.dart';

import 'common.dart';

/// The rounded search box at the top of a list.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onCleared,
    this.focusNode,
    this.trailing,
  });
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onCleared;

  /// A button that stays at the end of the box.
  final Widget? trailing;

  static const toolbarHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: side,
        );
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      // Stops Vietnamese keyboards from turning "decode" into "đecoe".
      enableSuggestions: false,
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 1,
        filled: true,
        fillColor: context.colors.surfaceContainerHigh,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(
          BorderSide(color: context.colors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIcon: const Icon(Icons.search),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: context.l10n.clear,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        onCleared();
                      },
                    ),
            ),
            ?trailing,
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// Chips in one line that scrolls sideways when they do not fit.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(spacing: 8, children: children),
    ),
  );
}
