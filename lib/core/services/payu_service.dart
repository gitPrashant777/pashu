import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:payu_checkoutpro_flutter/payu_checkoutpro_flutter.dart';
import 'package:payu_checkoutpro_flutter/PayUConstantKeys.dart';

import 'subscription_service.dart';

class PayUService extends PayUCheckoutProProtocol {
  late PayUCheckoutProFlutter _checkout;
  final SubscriptionService _subscriptionService;

  // Callbacks for the UI
  Function(Map<dynamic, dynamic>)? successCallback;
  Function(Map<dynamic, dynamic>)? failureCallback;
  Function(String)? errorCallback;
  Function(dynamic)? cancelCallback;

  PayUService(this._subscriptionService) {
    // 1. Initialize SDK with this class as the protocol handler
    _checkout = PayUCheckoutProFlutter(this);
  }

  /// Launches the PayU Payment Sheet with SI (Subscription) configuration
  Future<void> openCheckout({
    required Map<String, dynamic> payuConfig,
    bool isProduction = false,
  }) async {
    try {
      debugPrint('💳 [PayU] Preparing Checkout Params...');
      debugPrint('📦 [PayU] Backend Config Snapshot: $payuConfig');

      // 1. Parse amount strictly (PayU expects strings with 2 decimal places)
      final amountRaw = payuConfig['amount'];
      final amountNum = amountRaw is num ? amountRaw : double.tryParse(amountRaw?.toString() ?? '0') ?? 0.0;
      final amountStr = amountNum.toStringAsFixed(2);

      // 2. Extract key and txnId
      final key = payuConfig['key']?.toString() ?? '';
      final txnId = payuConfig['txnid']?.toString() ?? '';
      
      // 3. Extract User Credential from config - REQUIRED for recurring payments
      final userCredential = payuConfig['user_credentials']?.toString() ?? '';

      // 4. Map parameters exactly as requested for correct SDK integration
      final paymentParams = {
        PayUPaymentParamKey.key: key,
        PayUPaymentParamKey.transactionId: txnId,
        PayUPaymentParamKey.amount: amountStr,
        PayUPaymentParamKey.productInfo: payuConfig['productinfo'],
        PayUPaymentParamKey.firstName: payuConfig['firstname'],
        PayUPaymentParamKey.email: payuConfig['email'],
        PayUPaymentParamKey.phone: payuConfig['phone'],

        "android_surl": "https://www.payu.in/txnstatus",
        "android_furl": "https://www.payu.in/txnstatus",

        PayUPaymentParamKey.environment: "1",
        PayUPaymentParamKey.userCredential: payuConfig['user_credentials'],

        "hash": payuConfig['hash'],

        "isSI": true,
        "si": 1,
        "payUSIParams": jsonDecode(payuConfig['si_details']),
      };

      final checkoutConfig = {
        PayUCheckoutProConfigKeys.showExitConfirmationOnCheckoutScreen: true,
        PayUCheckoutProConfigKeys.showExitConfirmationOnPaymentScreen: true,
        PayUCheckoutProConfigKeys.merchantName: 'Pashu Mitra',
      };

      debugPrint('🚀 [PayU] Launching Checkout Screen...');
      debugPrint('🔑 [PayU] UserCredential: $userCredential');
      debugPrint('📊 [PayU] Amount: $amountStr, TxnId: $txnId');

      // Slight delay for native bridge stability (especially on Xiaomi)
      await Future.delayed(const Duration(milliseconds: 500));

      _checkout.openCheckoutScreen(
        payUPaymentParams: paymentParams,
        payUCheckoutProConfig: checkoutConfig,
      );
      
    } catch (e, stackTrace) {
      debugPrint('❌ [PayU] Exception in openCheckout: $e');
      debugPrint('❌ [PayU] StackTrace: $stackTrace');
      errorCallback?.call('Payment setup failed: $e');
    }
  }

  /// SDK Callback: Triggered whenever a new hash is needed (e.g., config, details, etc.)
  /// This fixes errors 5016 and 5019 by providing dynamic hashes from the backend.
  @override
  Future<void> generateHash(Map<dynamic, dynamic> response) async {
    final String? hashName = response['hashName']?.toString();
    final String? hashString = response['hashString']?.toString();

    debugPrint('🔔 [PayU Hash Request] SDK needs hash for: $hashName');
    debugPrint('🔔 [PayU Hash Request] String to sign: $hashString');
    
    if (hashName == null || hashString == null) {
      debugPrint('⚠️ [PayU Hash Request] Missing hash details from SDK');
      return;
    }

    try {
      // 1. Call backend to get the SHA-512 hash
      final generatedHash = await _subscriptionService.generatePayUHash(
        hashName: hashName,
        hashString: hashString,
      );

      debugPrint('✅ [PayU Hash Success] for $hashName: ${generatedHash.substring(0, 10)}...');
      
      // 2. Return the hash to SDK in required format: { hashName: hash }
      _checkout.hashGenerated(hash: {hashName: generatedHash});
      
    } catch (e) {
      debugPrint('❌ [PayU Hash Error] for $hashName: $e');
      // No call to hashGenerated on error - SDK will handle timeout/fail
    }
  }

  @override
  void onPaymentSuccess(dynamic response) {
    debugPrint('✅ [PayU] Payment Success: $response');
    if (response is Map) {
      successCallback?.call(response as Map<dynamic, dynamic>);
    }
  }

  @override
  void onPaymentFailure(dynamic response) {
    debugPrint('❌ [PayU] Payment Failure: $response');
    if (response is Map) {
      failureCallback?.call(response as Map<dynamic, dynamic>);
    }
  }

  @override
  void onPaymentCancel(dynamic isCancelled) {
    debugPrint('⚠️ [PayU] Payment Cancelled by User');
    cancelCallback?.call(isCancelled);
  }

  @override
  void onError(dynamic response) {
    debugPrint('❌ [PayU] SDK Error: $response');
    final Map? resMap = response is Map ? response : null;
    final errorMsg = resMap?['errorMessage']?.toString() ?? response.toString();
    errorCallback?.call(errorMsg);
  }
}
