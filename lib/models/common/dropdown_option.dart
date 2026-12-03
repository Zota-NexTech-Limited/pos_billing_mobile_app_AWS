/// value = what is sent to the API, label = what the user sees.
class DropdownOption<T> {
  final T value;
  final String label;

  const DropdownOption({required this.value, required this.label});

  @override
  bool operator ==(Object other) =>
      other is DropdownOption<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
