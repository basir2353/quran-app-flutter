import 'package:equatable/equatable.dart';

class NameItem extends Equatable {
  final int index;
  final String arabic;
  final String transliteration;
  final String meaning;

  const NameItem({
    required this.index,
    required this.arabic,
    required this.transliteration,
    required this.meaning,
  });

  factory NameItem.fromJson(Map<String, dynamic> json) {
    return NameItem(
      index: (json['index'] as num).toInt(),
      arabic: json['arabic'] as String,
      transliteration: json['transliteration'] as String,
      meaning: json['meaning'] as String,
    );
  }

  @override
  List<Object?> get props => [index, arabic, transliteration, meaning];
}
