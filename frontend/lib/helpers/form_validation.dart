class FormValidation {
  static String? email(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return 'Email is required';
    final gmailRegex = RegExp(
        r"^[a-zA-Z0-9]+(?:\.[a-zA-Z0-9]+)*(?:\+[a-zA-Z0-9]+)?@gmail\.com$",
        caseSensitive: false);
    if (!gmailRegex.hasMatch(value)) {
      return 'Please enter a valid Gmail address';
    }
    return null;
  }
}
