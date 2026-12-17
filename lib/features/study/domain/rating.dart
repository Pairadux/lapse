enum Rating {
  again(1), // Forgot completely
  hard(2), // Remembered with difficulty
  good(3), // Remembered after hesitation
  easy(4); // Remembered instantly

  /// Stored form, in SQLite and on the server (`CHECK rating BETWEEN 1 AND 4`).
  final int value;

  const Rating(this.value);

  /// Looks up a rating by its stored 1–4 [value].
  static Rating fromValue(int value) => values.firstWhere(
    (r) => r.value == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'expected 1–4'),
  );
}
