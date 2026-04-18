import 'package:flutter/foundation.dart';

import '../constants/api_endpoints.dart';
import '../network/dio_client.dart';

class SubscriptionService {
  final DioClient _dioClient;

  SubscriptionService(this._dioClient);

  Future<Map<String, dynamic>> startTrial() async {
    try {
      debugPrint('Starting trial subscription...');
      final response = await _dioClient.post(ApiEndpoints.subscriptionTrial);
      debugPrint('Trial subscription response: ${response.data}');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Error starting trial: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createSubscription() async {
    try {
      debugPrint('Creating full subscription...');
      final response = await _dioClient.post(ApiEndpoints.subscriptionSubscribe);
      debugPrint('Subscription response: ${response.data}');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Error creating subscription: $e');
      rethrow;
    }
  }

  Future<String> generatePayUHash({
    required String hashName,
    required String hashString,
  }) async {
    try {
      debugPrint('Generating PayU hash for checkout callback (hashName: $hashName)...');
      final response = await _dioClient.post(
        ApiEndpoints.subscriptionGenerateHash,
        data: {
          'hashName': hashName,
          'hashString': hashString,
        },
      );
      final data = response.data as Map<String, dynamic>;
      debugPrint('🟢 [Backend Hash Response] Raw Data: $data');

      final hashData = data['hash'];
      String? hash;
      if (hashData is Map) {
        hash = hashData[hashName]?.toString();
        debugPrint('🟢 [Backend Hash Response] Extracted from Map under key $hashName: $hash');
      } else {
        hash = hashData?.toString();
        debugPrint('🟢 [Backend Hash Response] Extracted as String: $hash');
      }

      if (hash == null || hash.isEmpty) {
        debugPrint('❌ [Backend Hash Error] Hash $hashName is null or empty in response');
        throw Exception('Hash $hashName missing from generate-hash response');
      }
      return hash;
    } catch (e) {
      debugPrint('Error generating PayU hash: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getStatus() async {
    try {
      debugPrint('Fetching subscription status...');
      final response = await _dioClient.get(ApiEndpoints.subscriptionStatus);
      debugPrint('Subscription status: ${response.data}');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Error fetching subscription status: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> cancelSubscription() async {
    try {
      debugPrint('Cancelling subscription...');
      final response = await _dioClient.post(ApiEndpoints.subscriptionCancel);
      debugPrint('Cancel response: ${response.data}');
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Error cancelling subscription: $e');
      rethrow;
    }
  }
}
