import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class RiderDropdownOption<T> {
  const RiderDropdownOption({required this.value, required this.label});
  final T value;
  final String label;
}

class RiderDropdown<T> extends StatelessWidget {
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

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    var query = '';
    final selected = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) => StatefulBuilder(
        builder: (context, updateSheet) {
          final visible = options
              .where((option) => option.label.toLowerCase().contains(query))
              .toList();
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.7,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      label ?? hint,
                      style: const TextStyle(
                        fontFamily: 'Boing',
                        fontSize: 20,
                        color: riderInk,
                      ),
                    ),
                  ),
                  if (options.length > 8)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search options',
                        ),
                        onChanged: (value) => updateSheet(
                          () => query = value.trim().toLowerCase(),
                        ),
                      ),
                    ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final option = visible[index];
                        return ListTile(
                          title: Text(option.label),
                          selected: option.value == value,
                          selectedColor: riderAccent,
                          trailing: option.value == value
                              ? const Icon(Icons.check, color: riderAccent)
                              : null,
                          onTap: () => Navigator.pop(context, option.value),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (context.mounted && selected != null) onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final matching = options.where((option) => option.value == value);
    final selected = matching.isEmpty ? null : matching.first.label;
    return Semantics(
      button: true,
      label: label ?? hint,
      value: selected ?? hint,
      enabled: onChanged != null,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: riderBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: InkWell(
          onTap: onChanged == null ? null : () => _open(context),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: riderInk),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    selected ?? hint,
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
    );
  }
}
