/// [count] followed by [noun], plural unless [count] is 1: `1 card`,
/// `0 cards`, `2 cards`. Pass [plural] when adding an "s" is wrong, as in
/// `countLabel(n, 'entry', 'entries')`.
String countLabel(int count, String noun, [String? plural]) =>
    '$count ${count == 1 ? noun : plural ?? '${noun}s'}';

/// [count] with commas between the thousands: `4,048`.
String groupDigits(int count) =>
    '$count'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
