import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/video_clip.dart';

class ApiService {
  static const String baseUrl = 'http://172.16.127.31:3000/api';
  static const Duration timeout = Duration(seconds: 30);

  Future<void> startRecording({int? overs}) async {
    print(
        'DEBUG: Starting recording at $baseUrl/recording/start'); // Debug line
    try {
      final body = overs != null ? json.encode({'overs': overs}) : null;
      final response = await http
          .post(
            Uri.parse('$baseUrl/recording/start'),
            headers: body != null ? {'Content-Type': 'application/json'} : null,
            body: body,
          )
          .timeout(timeout);

      if (response.statusCode != 200) {
        final error = json.decode(response.body)['error'] ?? 'Unknown error';
        throw Exception(error);
      }
    } catch (e) {
      throw Exception('Failed to start recording: $e');
    }
  }

  Future<void> stopRecording() async {
    print('DEBUG: Stopping recording at $baseUrl/recording/stop'); // Debug line
    try {
      final response = await http
          .post(Uri.parse('$baseUrl/recording/stop'))
          .timeout(timeout);

      if (response.statusCode != 200) {
        final error = json.decode(response.body)['error'] ?? 'Unknown error';
        throw Exception(error);
      }
    } catch (e) {
      throw Exception('Failed to stop recording: $e');
    }
  }

  Future<List<VideoClip>> getClips() async {
    print('DEBUG: Getting clips from $baseUrl/clips'); // Debug line
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/clips')).timeout(timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        print('DEBUG: Successfully loaded ${data.length} clips'); // Debug line
        return data.map((clip) => VideoClip.fromJson(clip)).toList();
      } else {
        final error = json.decode(response.body)['error'] ?? 'Unknown error';
        throw Exception(error);
      }
    } catch (e) {
      print('DEBUG: Error loading clips: $e'); // Debug line
      throw Exception('Failed to load clips: $e');
    }
  }

  Future<void> saveClip(String filename) async {
    print('DEBUG: Saving clip $filename at $baseUrl/clips/save'); // Debug line
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/clips/save'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'filename': filename}),
          )
          .timeout(timeout);

      if (response.statusCode != 200) {
        final error = json.decode(response.body)['error'] ?? 'Unknown error';
        throw Exception(error);
      }
    } catch (e) {
      throw Exception('Failed to save clip: $e');
    }
  }

  Future<Map<String, dynamic>> getStatus() async {
    print('DEBUG: Getting status from $baseUrl/status'); // Debug line
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/status')).timeout(timeout);

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to get status');
      }
    } catch (e) {
      throw Exception('Failed to get status: $e');
    }
  }
}
