import 'package:cloud_functions/cloud_functions.dart';

class InvitationService {
  final FirebaseFunctions functions = FirebaseFunctions.instance;

  Future<void> validateInvitationCode(String code) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) return;
    final result = await functions
        .httpsCallable('validateInvitationCode')
        .call(<String, dynamic>{'code': normalizedCode});
    if (result.data is! Map || result.data['valid'] != true) {
      throw Exception('رمز الدعوة غير صحيح');
    }
  }

  Future<void> completeRegistration(String code, {Map<String, dynamic> profile = const {}}) async {
    await functions.httpsCallable('completeRegistration').call(
      <String, dynamic>{'code': code.trim().toUpperCase(), ...profile},
    );
  }
}
