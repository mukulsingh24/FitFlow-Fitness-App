import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'FITFLOW_API',
    defaultValue: 'https://fitflow-api-v2.vercel.app',
  );

  static Future<Map<String, dynamic>> saveBMI({
    required double weight,
    required double heightCm,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Authentication required. Please log in again.');
    }

    final String? token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception(
        'Unable to authenticate your account. Please log in again.',
      );
    }

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/health/bmi'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'weight': weight, 'height_cm': heightCm}),
          )
          .timeout(const Duration(seconds: 15));

      final dynamic decodedBody;

      try {
        decodedBody = jsonDecode(response.body);
      } catch (_) {
        throw Exception('Invalid response received from the server.');
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decodedBody is Map<String, dynamic>) {
          return decodedBody;
        }

        throw Exception('Unexpected response format from the server.');
      }

      String message = 'Unable to save BMI.';

      if (decodedBody is Map<String, dynamic>) {
        final detail = decodedBody['detail'];

        if (detail != null) {
          message = detail.toString();
        }
      }

      switch (response.statusCode) {
        case 401:
          throw Exception('Your session has expired. Please log in again.');

        case 403:
          throw Exception('You are not authorized to perform this action.');

        case 404:
          throw Exception(
            message == 'Unable to save BMI.'
                ? 'User account was not found.'
                : message,
          );

        case 422:
          throw Exception('Please check your height and weight values.');

        case 500:
          throw Exception('Server error. Please try again later.');

        default:
          throw Exception(message);
      }
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. Please try again.',
      );
    } on SocketException {
      throw Exception(
        'Unable to connect to the server. Check your internet connection.',
      );
    } on http.ClientException {
      throw Exception('Unable to communicate with the server.');
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }

      throw Exception('Something went wrong while saving your BMI.');
    }
  }

  static Future<List<dynamic>> getBMIHistory() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/health/bmi'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception(
      'Failed to load BMI history (${response.statusCode}): ${response.body}',
    );
  }

  static Future<Map<String, dynamic>?> getLatestBMI() async {
    final history = await getBMIHistory();

    if (history.isEmpty) {
      return null;
    }

    return Map<String, dynamic>.from(history.first);
  }

  static Future<Map<String, dynamic>> getCurrentUser() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/me'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    throw Exception('API Error ${response.statusCode}: ${response.body}');
  }

  static Future<Map<String, dynamic>> saveCalories({
    required int age,
    required String gender,
    required double heightCm,
    required double weightKg,
    required String activityLevel,
    required String goal,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/health/calories'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'age': age,
        'gender': gender,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'activity_level': activityLevel,
        'goal': goal,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    throw Exception(
      'Failed to save calories (${response.statusCode}): ${response.body}',
    );
  }

  static Future<List<dynamic>> getCalorieHistory() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/health/calories'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception(
      'Failed to load calorie history (${response.statusCode}): ${response.body}',
    );
  }

  static Future<Map<String, dynamic>?> getLatestCalories() async {
    final history = await getCalorieHistory();

    if (history.isEmpty) {
      return null;
    }

    return Map<String, dynamic>.from(history.first);
  }

  static Future<Map<String, dynamic>> saveWorkout({
    required String split,
    required String workoutDay,
    required DateTime workoutDate,
    required List<Map<String, dynamic>> exercises,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/workouts'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'split': split,
          'workout_day': workoutDay,
          'workout_date': DateFormat('yyyy-MM-dd').format(workoutDate),
          'exercises': exercises,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      throw Exception(
        'Failed to save workout '
        '(${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      throw Exception('Unable to save workout: $e');
    }
  }

  static Future<List<dynamic>> getWorkoutHistory() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/workouts'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is List) {
          return decoded;
        }

        throw Exception('Invalid workout history response');
      }

      throw Exception(
        'Failed to load workout history '
        '(${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      throw Exception('Unable to load workout history: $e');
    }
  }

  static Future<Map<String, dynamic>> getProfile() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint('GET PROFILE STATUS: ${response.statusCode}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      throw Exception(
        'Failed to load profile (${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      debugPrint('GET PROFILE ERROR: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String? gender,
    DateTime? dateOfBirth,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': name.trim(),
          'gender': gender,
          'date_of_birth': dateOfBirth == null
              ? null
              : DateFormat('yyyy-MM-dd').format(dateOfBirth),
        }),
      );

      debugPrint('UPDATE PROFILE STATUS: ${response.statusCode}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }

      throw Exception(
        'Failed to update profile '
        '(${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      debugPrint('UPDATE PROFILE ERROR: $e');
      rethrow;
    }
  }

  static Future<void> addWeight({required double weight, String? notes}) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/weight'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'weight': weight, 'notes': notes}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to save weight (${response.statusCode}): ${response.body}',
      );
    }
  }

  static Future<List<dynamic>> getWeightHistory() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in');
    }

    final String? token = await user.getIdToken();

    if (token == null) {
      throw Exception('Unable to get Firebase ID token');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/weight/history'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception(
      'Failed to load weight history (${response.statusCode}): ${response.body}',
    );
  }

  static Future<void> updateWeight({
    required int id,
    required double weight,
    String? notes,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.put(
      Uri.parse("$baseUrl/weight/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"weight": weight, "notes": notes}),
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> deleteWeight(int id) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/weight/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<Map<String, dynamic>?> getLatestWeight() async {
    final history = await getWeightHistory();

    if (history.isEmpty) {
      return null;
    }

    return history.first;
  }

  static Future<void> addWater({required int amountMl, String? notes}) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.post(
      Uri.parse("$baseUrl/water"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"amount_ml": amountMl, "notes": notes}),
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<List<dynamic>> getWaterHistory() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.get(
      Uri.parse("$baseUrl/water/history"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      // V1 stores naive UTC timestamps. Bucket drinks by the phone's day.
      final entries = jsonDecode(response.body) as List<dynamic>;
      for (final entry in entries) {
        final stamp = entry['created_at'] as String?;
        if (stamp == null) continue;
        final dt = DateTime.tryParse(stamp);
        if (dt == null) continue;
        final local = dt.isUtc
            ? dt.toLocal()
            : DateTime.parse('${stamp}Z').toLocal();
        entry['logged_at'] = DateFormat('yyyy-MM-dd').format(local);
        entry['created_at'] = local.toIso8601String();
      }
      return entries;
    }

    throw Exception(response.body);
  }

  static Future<Map<String, dynamic>> getTodayWater() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.get(
      Uri.parse("$baseUrl/water/today"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    throw Exception(response.body);
  }

  static Future<void> updateWater({
    required int id,
    required int amountMl,
    String? notes,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.put(
      Uri.parse("$baseUrl/water/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"amount_ml": amountMl, "notes": notes}),
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> deleteWater(int id) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/water/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> updateBMI({
    required int id,
    required double weight,
    required double heightCm,
  }) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.put(
      Uri.parse('$baseUrl/health/bmi/$id'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'weight': weight, 'height_cm': heightCm}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to update BMI (${response.statusCode}): ${response.body}',
      );
    }
  }

  static Future<void> deleteBMI(int id) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse('$baseUrl/health/bmi/$id'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to delete BMI (${response.statusCode}): ${response.body}',
      );
    }
  }

  static Future<Map<String, dynamic>> updateCalories({
    required int id,
    required int age,
    required String gender,
    required double heightCm,
    required double weightKg,
    required String activityLevel,
    required String goal,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.put(
      Uri.parse("$baseUrl/health/calories/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "age": age,
        "gender": gender,
        "height_cm": heightCm,
        "weight_kg": weightKg,
        "activity_level": activityLevel,
        "goal": goal,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    throw Exception("Failed to update calorie record");
  }

  static Future<void> deleteCalories(int id) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/health/calories/$id"),
      headers: {"Authorization": "Bearer $token"},
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to delete calorie record");
    }
  }

  static Future<void> deleteWorkout(int id) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/workouts/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> updateWorkout({
    required int id,
    required String split,
    required String workoutDay,
    required DateTime workoutDate,
    required List<Map<String, dynamic>> exercises,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.put(
      Uri.parse("$baseUrl/workouts/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "split": split,
        "workout_day": workoutDay,
        "workout_date": DateFormat('yyyy-MM-dd').format(workoutDate),
        "exercises": exercises,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> addNotification({
    required String title,
    required String message,
    required String type,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.post(
      Uri.parse("$baseUrl/notifications"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"title": title, "message": message, "type": type}),
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<List<dynamic>> getNotifications() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.get(
      Uri.parse("$baseUrl/notifications"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    throw Exception(response.body);
  }

  static Future<void> markNotificationRead(int id) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.patch(
      Uri.parse("$baseUrl/notifications/$id/read"),
      headers: {"Authorization": "Bearer $token"},
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> markAllNotificationsRead() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.patch(
      Uri.parse("$baseUrl/notifications/read-all"),
      headers: {"Authorization": "Bearer $token"},
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }

  static Future<void> deleteNotification(int id) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception("User not logged in");
    }

    final token = await user.getIdToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/notifications/$id"),
      headers: {"Authorization": "Bearer $token"},
    );

    if (response.statusCode != 200) {
      throw Exception(response.body);
    }
  }
}
