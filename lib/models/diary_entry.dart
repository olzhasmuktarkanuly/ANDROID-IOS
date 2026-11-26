class DiaryEntry {
  final String id;
  final String imagePath;
  final DateTime timestamp;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final String caption;

  const DiaryEntry({
    required this.id,
    required this.imagePath,
    required this.timestamp,
    required this.caption,
    this.latitude,
    this.longitude,
    this.accuracy,
  });

  bool get hasLocation => latitude != null && longitude != null;

  String get timeText => formatTimestamp(timestamp);

  String get coordinatesText => hasLocation
      ? formatCoordinates(latitude!, longitude!)
      : 'Location not available';

  Map<String, dynamic> toJson() => {
        'id': id,
        'imagePath': imagePath,
        'timestamp': timestamp.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'caption': caption,
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    return DiaryEntry(
      id: (json['id'] ?? '').toString(),
      imagePath: json['imagePath'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      caption: json['caption'] as String? ?? '',
    );
  }
}

String formatTimestamp(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

String formatCoordinates(double lat, double lon) {
  final ns = lat >= 0 ? 'N' : 'S';
  final ew = lon >= 0 ? 'E' : 'W';
  return '${lat.abs().toStringAsFixed(4)}° $ns, '
      '${lon.abs().toStringAsFixed(4)}° $ew';
}
