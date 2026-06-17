import 'package:quran_app/features/elearning/lms_currency.dart';

/// Single course from `GET /api/lms/courses` — matches portal LMS API.
class LmsCourseListDto {
  const LmsCourseListDto({
    required this.id,
    required this.title,
    required this.description,
    required this.courseType,
    required this.lessonsCount,
    required this.enrolled,
    required this.instructor,
    required this.instructorId,
    required this.hasCertificate,
    required this.status,
    this.category = '',
    this.createdAt,
    this.thumbnail,
    this.enrollmentCustomFields = const [],
    this.pricingType = 'paid',
    this.enrollmentFee = kLmsDefaultEnrollmentFeeEtb,
  });

  final String id;
  final String title;
  final String description;
  final String courseType;
  final int lessonsCount;
  final int enrolled;
  final String instructor;
  final String instructorId;
  final bool hasCertificate;
  final String status;
  final String category;
  final String? createdAt;
  final String? thumbnail;
  final List<Map<String, dynamic>> enrollmentCustomFields;
  final String pricingType;
  final double enrollmentFee;

  static int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  static List<Map<String, dynamic>> _ecf(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  factory LmsCourseListDto.fromJson(Map<String, dynamic> json) {
    final pricingType = json['pricingType']?.toString() == 'free'
        ? 'free'
        : 'paid';
    final rawFee = json['enrollmentFee'];
    final parsedFee = rawFee is num
        ? rawFee.toDouble()
        : double.tryParse('$rawFee');
    final enrollmentFee = pricingType == 'free'
        ? 0.0
        : (parsedFee != null && parsedFee.isFinite
              ? parsedFee
              : kLmsDefaultEnrollmentFeeEtb);
    return LmsCourseListDto(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      courseType: json['courseType']?.toString() ?? 'video',
      lessonsCount: _asInt(json['lessonsCount']),
      enrolled: _asInt(json['enrolled']),
      instructor: json['instructor']?.toString() ?? '',
      instructorId: json['instructorId']?.toString() ?? '',
      hasCertificate: json['hasCertificate'] == true,
      status: json['status']?.toString() ?? 'draft',
      category: json['category']?.toString().trim() ?? '',
      createdAt: json['createdAt']?.toString(),
      thumbnail: json['thumbnail']?.toString(),
      enrollmentCustomFields: _ecf(json['enrollmentCustomFields']),
      pricingType: pricingType,
      enrollmentFee: enrollmentFee,
    );
  }

  /// Map shape expected by [CourseCard] and catalog filters.
  Map<String, dynamic> toCatalogMap() => {
    'id': id,
    'title': title,
    'description': description,
    'courseType': courseType,
    'lessonsCount': lessonsCount,
    'enrolled': enrolled,
    'instructor': instructor,
    'instructorId': instructorId,
    'hasCertificate': hasCertificate,
    'status': status,
    'category': category,
    if (createdAt != null) 'createdAt': createdAt,
    if (thumbnail != null && thumbnail!.isNotEmpty) 'thumbnail': thumbnail,
    'enrollmentCustomFields': enrollmentCustomFields,
    'pricingType': pricingType,
    'enrollmentFee': enrollmentFee,
  };
}
