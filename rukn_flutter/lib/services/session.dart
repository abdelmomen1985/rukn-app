import 'dart:convert';

import '../core/api.dart';

/// Keeps a returning customer signed in (port of rukn-site `refreshCustomerSession`). The backend
/// issues 30-day tokens; one more than a day old is traded for a fresh one, so the 30 days count
/// from the last visit rather than from the sign-in.
enum SessionState { none, expired, fresh, renewable }

const _renewAfter = Duration(days: 1);

/// Reads only the token's own dates; the server stays the judge of whether it is valid.
SessionState sessionState(String? token, DateTime now) {
  if (token == null || token.isEmpty) return SessionState.none;
  final claims = _claims(token);
  DateTime? at(String key) {
    final seconds = asInt(claims[key]);
    return seconds == null ? null : DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  }

  final exp = at('exp');
  if (exp != null && !exp.isAfter(now)) return SessionState.expired;
  final iat = at('iat');
  return iat != null && now.difference(iat) < _renewAfter ? SessionState.fresh : SessionState.renewable;
}

Map<String, dynamic> _claims(String token) {
  try {
    return asMap(jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1])))));
  } catch (_) {
    return const {};
  }
}

/// Trades the stored token for a new one when it is due. False when the server refused it: the
/// customer is signed out. Offline or a server error keeps the current token.
Future<bool> renewSession() async {
  final token = await TokenStore.read();
  if (sessionState(token, DateTime.now()) != SessionState.renewable) return true;
  try {
    final next = asStringOrNull(asMap(await Api.post('/auth/token/refresh'))['token']);
    // Skipped if the customer signed out or in again meanwhile.
    if (next != null && next.isNotEmpty && await TokenStore.read() == token) await TokenStore.write(next);
  } on MedusaError catch (e) {
    if (e.status == 401 && await TokenStore.read() == token) {
      await TokenStore.clear();
      return false;
    }
  } catch (_) {}
  return true;
}
