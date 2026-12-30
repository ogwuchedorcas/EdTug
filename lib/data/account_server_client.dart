import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/services/auth_service.dart';

/// The account could not be deleted. Nothing on the phone has changed.
class AccountDeleteFailure implements Exception {
  final String message;
  const AccountDeleteFailure(this.message);

  @override
  String toString() => 'AccountDeleteFailure: $message';
}

/// Asks our server to delete the signed-in player: their profile, progress,
/// quizzes and sign-in. It has to be the server, because the database rules
/// don't let an app delete those (see functions/lib/delete_account.js).
class AccountServerClient {
  final Uri address;
  final AuthService auth;
  final http.Client Function() _newClient;
  final Duration timeout;

  AccountServerClient({
    required this.address,
    required this.auth,
    http.Client Function()? newClient,
    this.timeout = const Duration(seconds: 40),
  }) : _newClient = newClient ?? http.Client.new;

  Future<void> deleteAccount() async {
    final client = _newClient();
    try {
      Future<int> ask({bool refresh = false}) async {
        final pass = await auth.pass(refresh: refresh);
        if (pass == null) throw const AccountGoneException();
        final response = await client
            .post(address, headers: {'Authorization': 'Bearer $pass'})
            .timeout(timeout);
        return response.statusCode;
      }

      var status = await ask();
      // The pass may simply be old, so try once with a new one.
      if (status == 401) status = await ask(refresh: true);
      if (status != 200) {
        debugPrint('Account server said no: $status');
        throw const AccountDeleteFailure(
          'Something went wrong. Please try again.',
        );
      }
    } on AccountDeleteFailure {
      rethrow;
    } on AccountGoneException {
      return; // an earlier try worked, but its reply never arrived
    } catch (e) {
      debugPrint('Account server not reached: ${e.runtimeType}');
      throw const AccountDeleteFailure(
        'Check your internet connection, then try again.',
      );
    } finally {
      client.close();
    }
  }
}
