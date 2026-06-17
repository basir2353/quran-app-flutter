import 'package:equatable/equatable.dart';

class Translation extends Equatable {
  final int? id;
  final int ayahId;
  final String languageCode;
  final String? translator;
  final String text;

  const Translation({
    this.id,
    required this.ayahId,
    required this.languageCode,
    this.translator,
    required this.text,
  });

  @override
  List<Object?> get props => [id, ayahId, languageCode, translator, text];
}
