import 'package:flutter/services.dart';

/// Quran Learning signup uses Ethiopian numbers: fixed country code + local digits only in the field.
const qlEthiopiaPhonePrefix = '+251';

/// Input formatters for the local part (digits only, typical mobile length).
List<TextInputFormatter> get qlEthiopiaPhoneInputFormatters => [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(9),
];

String qlComposeEthiopiaPhone(String localDigits) {
  final d = localDigits.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';
  return '$qlEthiopiaPhonePrefix$d';
}

String? qlValidateEthiopiaPhoneRequired(String? localDigits) {
  final d = (localDigits ?? '').replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return 'Required';
  if (d.length != 9) return 'Enter 9 digits after +251';
  if (!d.startsWith('9')) {
    return 'Mobile number should start with 9';
  }
  return null;
}

/// Teacher optional phone: empty OK, otherwise full 9-digit mobile.
String? qlValidateEthiopiaPhoneOptional(String? localDigits) {
  final d = (localDigits ?? '').replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return null;
  if (d.length != 9) return 'Enter 9 digits or leave blank';
  if (!d.startsWith('9')) {
    return 'Mobile number should start with 9';
  }
  return null;
}
