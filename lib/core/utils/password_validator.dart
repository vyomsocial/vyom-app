/// Centralized password validation rules across Sign-Up, Sign-In, and Reset.
abstract class PasswordValidator {
  static const int minSignUpLength = 8;

  static String? validateForSignUp(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < minSignUpLength) {
      return 'At least $minSignUpLength characters required';
    }
    return null;
  }

  /// Preserves compatibility for existing accounts during Sign-In.
  static String? validateForSignIn(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    return null;
  }
}
