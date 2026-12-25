/// Shared helpers for converting models to/from Firestore maps.
DateTime parseModelDate(dynamic value, {DateTime? fallback}) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value);
  }
  if (value != null) {
    try {
      // Handles Firestore Timestamp without importing cloud_firestore in models.
      final dynamic converted = (value as dynamic).toDate();
      if (converted is DateTime) return converted;
    } catch (_) {}
  }
  return fallback ?? DateTime.now();
}

double parseModelDouble(dynamic value, {double fallback = 0.0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

int parseModelInt(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

T parseModelEnum<T extends Enum>(
  List<T> values,
  dynamic raw,
  T fallback,
) {
  if (raw is String) {
    for (final item in values) {
      if (item.name == raw) return item;
    }
  }
  return fallback;
}
