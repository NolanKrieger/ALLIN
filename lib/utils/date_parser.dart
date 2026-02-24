/// Parse a DateTime from various Firestore formats.
/// Handles String (ISO 8601), Firestore REST API maps with _seconds,
/// and Firestore SDK Timestamp objects.
DateTime parseFirestoreDateTime(dynamic value) {
  if (value is String) return DateTime.parse(value);
  if (value is Map && value['_seconds'] != null) {
    return DateTime.fromMillisecondsSinceEpoch(value['_seconds'] * 1000);
  }
  if (value != null && value.runtimeType.toString().contains('Timestamp')) {
    return (value as dynamic).toDate();
  }
  return DateTime.now();
}
