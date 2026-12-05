import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../../l10n/l10n.dart';

class RiderDropdownOption<T> {
  const RiderDropdownOption({
    required this.value,
    required this.label,
    this.selectedLabel,
    this.leading,
  });
  final T value;
  final String label;
  final String? selectedLabel;
  final Widget? leading;
}

class RiderDropdown<T> extends StatefulWidget {
  const RiderDropdown({
    super.key,
    required this.options,
    required this.onChanged,
    this.value,
    this.label,
    this.hint = 'Select an option',
    this.icon,
  });
  final List<RiderDropdownOption<T>> options;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? label;
  final String hint;
  final IconData? icon;

  @override
  State<RiderDropdown<T>> createState() => _RiderDropdownState<T>();
}

class _RiderDropdownState<T> extends State<RiderDropdown<T>> {
  final _controller = MenuController();
  final _focus = FocusNode();
  final _query = ValueNotifier<String>('');

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matching = widget.options.where(
      (option) => option.value == widget.value,
    );
    final selected = matching.isEmpty ? null : matching.first;
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final anchorWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 240.0;
        final maxWidth = (screenWidth - 32).clamp(1.0, double.infinity);
        final minWidth = maxWidth < 240 ? maxWidth : 240.0;
        final menuWidth = anchorWidth.clamp(minWidth, maxWidth).toDouble();
        return MenuAnchor(
          controller: _controller,
          childFocusNode: _focus,
          alignmentOffset: const Offset(0, 4),
          style: MenuStyle(
            backgroundColor: const WidgetStatePropertyAll(Colors.white),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            elevation: const WidgetStatePropertyAll(0),
            minimumSize: WidgetStatePropertyAll(Size(menuWidth, 0)),
            maximumSize: WidgetStatePropertyAll(Size(menuWidth, 320)),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(vertical: 4),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                side: const BorderSide(color: riderBorder),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          menuChildren: [
            if (widget.options.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: context.l10n.dropdownSearchOptions,
                    isDense: true,
                  ),
                  onChanged: (value) =>
                      _query.value = value.trim().toLowerCase(),
                ),
              ),
            ValueListenableBuilder<String>(
              valueListenable: _query,
              builder: (context, query, _) =>
                  widget.options.any(
                    (option) => option.label.toLowerCase().contains(query),
                  )
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(context.l10n.dropdownNoMatchingOptions),
                    ),
            ),
            for (final option in widget.options)
              ValueListenableBuilder<String>(
                valueListenable: _query,
                builder: (context, query, _) {
                  if (!option.label.toLowerCase().contains(query)) {
                    return const SizedBox.shrink();
                  }
                  return MenuItemButton(
                    onPressed: () {
                      _controller.close();
                      widget.onChanged?.call(option.value);
                    },
                    style: ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(Size(menuWidth, 48)),
                      foregroundColor: const WidgetStatePropertyAll(riderInk),
                    ),
                    leadingIcon: option.leading == null
                        ? null
                        : ExcludeSemantics(child: option.leading!),
                    trailingIcon: option.value == widget.value
                        ? const Icon(Icons.check, color: riderAccent, size: 20)
                        : const SizedBox(width: 20),
                    child: Text(option.label, overflow: TextOverflow.ellipsis),
                  );
                },
              ),
          ],
          builder: (context, controller, child) => Semantics(
            button: true,
            label: widget.label ?? widget.hint,
            value: selected?.label ?? widget.hint,
            enabled: widget.onChanged != null,
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: riderBorder),
                borderRadius: BorderRadius.circular(10),
              ),
              child: InkWell(
                focusNode: _focus,
                onTap: widget.onChanged == null
                    ? null
                    : () {
                        if (controller.isOpen) {
                          controller.close();
                        } else {
                          FocusScope.of(context).unfocus();
                          _query.value = '';
                          controller.open();
                        }
                      },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      if (selected?.leading != null) ...[
                        ExcludeSemantics(child: selected!.leading!),
                        const SizedBox(width: 8),
                      ] else if (widget.icon != null) ...[
                        Icon(widget.icon, color: riderInk),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          selected?.selectedLabel ??
                              selected?.label ??
                              widget.hint,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected == null
                                ? const Color(0xFF526581)
                                : riderInk,
                          ),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down, color: riderInk),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
