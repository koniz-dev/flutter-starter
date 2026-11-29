- **Login accepts any non-empty password.** The password is sent unchanged,
  including leading and trailing whitespace, and your backend decides whether
  it is valid for the existing account. Registration requires at least
  8 characters (`Validators.isValidPassword` in
  `lib/core/utils/validators.dart`); adapt that new-password policy to match
  your backend.
