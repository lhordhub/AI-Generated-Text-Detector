import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // ============================================================
  // FLASK SERVER
  // ============================================================

  static const String baseUrl = 'http://10.93.182.19:5000';

  // ============================================================
  // PREDICT
  // ============================================================
  //
  // type:
  //   "text" -> final_ai_detector.pkl
  //   "code" -> code_linear_svm_100k.pkl
  //             + code_tfidf_100k.pkl
  //
  // ============================================================

  static Future<Map<String, dynamic>> predict(String input, String type) async {
    final url = Uri.parse('$baseUrl/predict');

    try {
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'input': input, 'type': type}),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is! Map<String, dynamic>) {
          throw Exception('Invalid response from server.');
        }

        return decoded;
      }

      // ========================================================
      // SERVER ERROR
      // ========================================================

      try {
        final errorData = jsonDecode(response.body);

        if (errorData is Map<String, dynamic>) {
          final message = errorData['error']?.toString();

          if (message != null && message.isNotEmpty) {
            throw Exception(message);
          }
        }
      } catch (e) {
        if (e is Exception && !e.toString().contains('FormatException')) {
          rethrow;
        }
      }

      throw Exception('Server returned HTTP ${response.statusCode}.');
    } catch (e) {
      throw Exception('Could not connect to AI detector: $e');
    }
  }

  // ============================================================
  // TEXT DETECTOR
  // ============================================================

  static Future<Map<String, dynamic>> predictText(String text) async {
    return predict(text, 'text');
  }

  // ============================================================
  // CODE DETECTOR
  // ============================================================

  static Future<Map<String, dynamic>> predictCode(String code) async {
    return predict(code, 'code');
  }

  // ============================================================
  // CHECK SERVER
  // ============================================================

  static Future<bool> checkServer() async {
    final url = Uri.parse('$baseUrl/');

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
