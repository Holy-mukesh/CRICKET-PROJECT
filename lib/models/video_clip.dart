class VideoClip {
  final String name;
  final String filename;
  final int duration;
  final DateTime timestamp;

  VideoClip({
    required this.name,
    required this.filename,
    required this.duration,
    required this.timestamp,
  });

  factory VideoClip.fromJson(Map<String, dynamic> json) {
    return VideoClip(
      name: json['name'] ?? 'Unknown',
      filename: json['filename'] ?? '',
      duration: json['duration'] ?? 0,
      timestamp: DateTime.parse(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'filename': filename,
      'duration': duration,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'VideoClip{name: $name, filename: $filename, duration: $duration, timestamp: $timestamp}';
  }
}
