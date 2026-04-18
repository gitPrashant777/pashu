import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:payu_checkoutpro_flutter/payu_checkoutpro_flutter.dart';
import 'package:payu_checkoutpro_flutter/PayUConstantKeys.dart';

import 'subscription_service.dart';

class PayUService extends PayUCheckoutProProtocol {
  late PayUCheckoutProFlutter _checkout;
  final SubscriptionService _subscriptionService;

  // Renamed to avoid conflicts with inherited protocol methods
  Function(Map<dynamic, dynamic>)? successCallback;
  Function(Map<dynamic, dynamic>)? failureCallback;
  Function(String)? errorCallback;
  Function(dynamic)? cancelCallback;

  PayUService(this._subscriptionService) {
    _checkout = PayUCheckoutProFlutter(this);
  }

  Future<void> openCheckout({
    required Map<String, dynamic> payuConfig,
    bool isProduction = false,
  }) async {
    try {
      // 1. Parse amount strictly
      final amountRaw = payuConfig['amount'];
      final amountNum = amountRaw is num ? amountRaw : double.tryParse(amountRaw?.toString() ?? '0') ?? 0.0;
      final amountStr = amountNum.toStringAsFixed(2);

      // 2. Sanitize Transaction ID
      final txnId = payuConfig['txnid']?.toString() ?? '';

      // 3. Map backend response fields → SDK param keys
      final paymentParams = <String, dynamic>{
        PayUPaymentParamKey.key: payuConfig['key']?.toString(),
        PayUPaymentParamKey.transactionId: txnId,
        PayUPaymentParamKey.amount: amountStr,
        PayUPaymentParamKey.productInfo: payuConfig['productinfo']?.toString(),
        PayUPaymentParamKey.firstName: payuConfig['firstname']?.toString(),
        PayUPaymentParamKey.email: payuConfig['email']?.toString(),
        PayUPaymentParamKey.phone: payuConfig['phone']?.toString(),
        'surl': payuConfig['surl']?.toString() ?? 'https://www.payu.in/txnstatus',
        'furl': payuConfig['furl']?.toString() ?? 'https://www.payu.in/txnstatus',
        'android_surl': payuConfig['android_surl']?.toString() ?? 'https://www.payu.in/txnstatus',
        'android_furl': payuConfig['android_furl']?.toString() ?? 'https://www.payu.in/txnstatus',
        'ios_surl': payuConfig['ios_surl']?.toString() ?? 'https://www.payu.in/txnstatus',
        'ios_furl': payuConfig['ios_furl']?.toString() ?? 'https://www.payu.in/txnstatus',
        PayUPaymentParamKey.userCredential: null, // Critical for Xiaomi Fix
        PayUPaymentParamKey.environment:
            (payuConfig['baseUrl']?.toString().contains('test') ?? true)
                ? '1'
                : '0',
        'hash': payuConfig['hash']?.toString(),
        'si': 1,
      };

      // Add UDFs
      for (int i = 1; i <= 5; i++) {
        final key = 'udf$i';
        final val = payuConfig[key]?.toString();
        if (val != null && val.isNotEmpty) paymentParams[key] = val;
      }

      // SI Metadata
      if (payuConfig['si'] == 1 || payuConfig['si'] == '1') {
        paymentParams['isSARecurring'] = true;
      }

      if (payuConfig['si_details'] != null) {
        final dynamic siDetails = payuConfig['si_details'];
        paymentParams['payUSIParams'] =
            siDetails is String ? jsonDecode(siDetails) : siDetails;
      }

      final checkoutConfig = {
        PayUCheckoutProConfigKeys.showExitConfirmationOnCheckoutScreen: true,
        PayUCheckoutProConfigKeys.showExitConfirmationOnPaymentScreen: true,
        PayUCheckoutProConfigKeys.merchantName: 'Pashu Mitra',
      };

      debugPrint('🚀 Launching PayU Checkout Screen...');
      debugPrint('🌍 Environment: ${paymentParams[PayUPaymentParamKey.environment]}');
      debugPrint('🔑 Hash Present: ${paymentParams['hash'] != null}');
      debugPrint('💳 Transaction ID: ${paymentParams[PayUPaymentParamKey.transactionId]}');

      // 7. Critical delay for Xiaomi devices
      await Future.delayed(const Duration(seconds: 1));

      _checkout.openCheckoutScreen(
        payUPaymentParams: paymentParams,
        payUCheckoutProConfig: checkoutConfig,
      );
      
      debugPrint('✅ PayU openCheckoutScreen called successfully');
    } catch (e) {
      debugPrint('❌ Exception in openCheckoutScreen: $e');
      errorCallback?.call('Failed to launch payment: $e');
    }
  }

  @override
  Future<void> generateHash(Map<dynamic, dynamic> response) async {
    try {
      final hashName = response['hashName']?.toString();
      final hashString = response['hashString']?.toString();

      debugPrint('SDK is asking for hash: $hashName');
      
      if (hashName == null || hashString == null) return;

      final generatedHash = await _subscriptionService.generatePayUHash(
        hashName: hashName,
        hashString: hashString,
      );

      debugPrint('Backend provided hash for $hashName');
      _checkout.hashGenerated(hash: {hashName: generatedHash});
    } catch (e) {
      debugPrint('Error generating PayU hash: $e');
    }
  }

  @override
  void onPaymentSuccess(dynamic response) {
    debugPrint('✅ Payment Success: $response');
    if (response is Map) {
      successCallback?.call(response as Map<dynamic, dynamic>);
    }
  }

  @override
  void onPaymentFailure(dynamic response) {
    debugPrint('❌ Payment Failure: $response');
    if (response is Map) {
      failureCallback?.call(response as Map<dynamic, dynamic>);
    }
  }

  @override
  void onPaymentCancel(dynamic isCancelled) {
    debugPrint('⚠️ Payment Cancelled');
    cancelCallback?.call(isCancelled);
  }

  @override
  void onError(dynamic response) {
    debugPrint('❌ PayU Error: $response');
    final Map? resMap = response is Map ? response : null;
    final errorMsg = resMap?['errorMessage']?.toString() ?? response.toString();
    errorCallback?.call(errorMsg);
  }
}
