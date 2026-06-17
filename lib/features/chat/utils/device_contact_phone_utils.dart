import 'package:flutter/foundation.dart';

import '../data/chat_service.dart';

bool deviceContactsSupported() {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

/// Normalizes a phone string to digits only (must match backend [phoneDigits] rules).
String contactPhoneDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Same minimum as backend [MIN_PHONE_DIGITS].
const int kMinContactPhoneDigits = 4;

String canonicalShortContactDigits(String digits) {
  var t = digits.replaceFirst(RegExp(r'^0+'), '');
  if (t.isEmpty) t = digits;
  return t;
}

Set<String> phoneDigitVariantsLong(String digits) {
  if (digits.length < 7) return {};
  final out = <String>{digits};
  var nl = digits.replaceFirst(RegExp(r'^0+'), '');
  if (nl.isEmpty) nl = digits;
  if (nl.length >= 7) out.add(nl);
  if (digits.length >= 10) out.add(digits.substring(digits.length - 10));
  if (nl.length >= 10) out.add(nl.substring(nl.length - 10));
  if (digits.length == 11 && digits.startsWith('1')) {
    out.add(digits.substring(1));
    out.add(digits.substring(digits.length - 10));
  }
  return out;
}

/// Variants to send to contact-matching APIs.
Set<String> phoneDigitVariantsForApi(String digits) {
  if (digits.length < kMinContactPhoneDigits) return {};
  if (digits.length < 7) {
    final out = <String>{digits};
    final c = canonicalShortContactDigits(digits);
    if (c != digits) out.add(c);
    return out;
  }
  final out = phoneDigitVariantsLong(digits);
  out.add(digits);
  return out;
}

bool phonesMatchDigits(String da, String db) {
  if (da.length < kMinContactPhoneDigits || db.length < kMinContactPhoneDigits)
    return false;

  if (da.length < 7 && db.length < 7) {
    return canonicalShortContactDigits(da) == canonicalShortContactDigits(db);
  }

  if (da.length < 7 || db.length < 7) {
    final shorter = da.length <= db.length ? da : db;
    final longer = da.length > db.length ? da : db;
    if (shorter.length < kMinContactPhoneDigits) return false;
    return da == db || longer.endsWith(shorter);
  }

  final A = phoneDigitVariantsLong(da)..add(da);
  final B = phoneDigitVariantsLong(db)..add(db);
  if (A.isEmpty || B.isEmpty) return false;
  for (final x in A) {
    for (final y in B) {
      if (x == y) return true;
      if (x.length >= 10 &&
          y.length >= 10 &&
          x.substring(x.length - 10) == y.substring(y.length - 10)) {
        return true;
      }
      final shorter = x.length <= y.length ? x : y;
      final longer = x.length > y.length ? x : y;
      if (shorter.length >= 9 && longer.endsWith(shorter)) return true;
    }
  }
  return false;
}

RegisteredAppUserByPhone? matchRegisteredAppUserByPhone(
  String contactDigits,
  List<RegisteredAppUserByPhone> registered,
) {
  for (final r in registered) {
    if (phonesMatchDigits(contactDigits, r.phoneDigits)) return r;
  }
  return null;
}
