/// Form validators shared by auth and profile forms.
class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  static String? email(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Email is required';
    if (!_emailRegex.hasMatch(email)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Password is required';
    if (password.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  static String? required(String? value, String label, {int min = 2}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label is required';
    if (text.length < min) return '$label is too short';
    return null;
  }

  static String? age(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Age is required';
    final parsed = int.tryParse(text);
    if (parsed == null) return 'Enter age as a number';
    if (parsed < 18) return 'Alongside is strictly for adults aged 18+';
    if (parsed > 99) return 'Enter a valid age';
    return null;
  }

  static String? optionalBio(String? value) {
    if ((value ?? '').length > 160) return 'Keep your bio under 160 characters';
    return null;
  }
}
