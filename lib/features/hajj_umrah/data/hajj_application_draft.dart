import 'dart:convert';

/// Local draft for the multi-step Hajj/Umrah application (not the server "draft" status).
class HajjApplicationDraft {
  HajjApplicationDraft({
    required this.savedAtMs,
    required this.currentStep,
    required this.termsAccepted,
    this.preselectedPackageId,
    this.preselectedPackageName,
    this.preselectedType,
    required this.type,
    required this.fullName,
    required this.arabicName,
    required this.gender,
    this.dobMs,
    required this.phoneLocal,
    required this.homeRegion,
    required this.homeCity,
    required this.homeCityOther,
    required this.emergName,
    required this.emergPhoneLocal,
    required this.nationalId,
    required this.residenceId,
    required this.passportNumber,
    this.passportExpiryMs,
    required this.travelType,
    required this.departureRegion,
    required this.departureCity,
    required this.departureCityOther,
    required this.travelMonth,
    required this.travelerCount,
    required this.previousHajj,
    required this.flightIncluded,
    required this.roomPreference,
    required this.makkahMadinah,
    required this.healthIssues,
    required this.wheelchair,
    required this.mahramName,
    required this.mahramRelation,
    required this.mahramPassport,
    required this.packageType,
    this.packageId,
    required this.notes,
    required this.companions,
    this.passportFilePath,
    this.idFrontFilePath,
    this.idBackFilePath,
    this.photoFilePath,
  });

  static const int schemaVersion = 1;

  final int savedAtMs;
  final int currentStep;
  final bool termsAccepted;
  final String? preselectedPackageId;
  final String? preselectedPackageName;
  final String? preselectedType;

  final String type;
  final String fullName;
  final String arabicName;
  final String gender;
  final int? dobMs;
  final String phoneLocal;
  final String homeRegion;
  final String homeCity;
  final String homeCityOther;
  final String emergName;
  final String emergPhoneLocal;
  final String nationalId;
  final String residenceId;
  final String passportNumber;
  final int? passportExpiryMs;
  final String travelType;
  final String departureRegion;
  final String departureCity;
  final String departureCityOther;
  final String travelMonth;
  final int travelerCount;
  final bool previousHajj;
  final bool flightIncluded;
  final String roomPreference;
  final bool makkahMadinah;
  final String healthIssues;
  final bool wheelchair;
  final String mahramName;
  final String mahramRelation;
  final String mahramPassport;
  final String packageType;
  final String? packageId;
  final String notes;
  final List<HajjCompanionDraft> companions;

  final String? passportFilePath;
  final String? idFrontFilePath;
  final String? idBackFilePath;
  final String? photoFilePath;

  Map<String, dynamic> toJson() => {
    'v': schemaVersion,
    'savedAt': savedAtMs,
    'currentStep': currentStep,
    'termsAccepted': termsAccepted,
    'preselectedPackageId': preselectedPackageId,
    'preselectedPackageName': preselectedPackageName,
    'preselectedType': preselectedType,
    'type': type,
    'fullName': fullName,
    'arabicName': arabicName,
    'gender': gender,
    'dobMs': dobMs,
    'phoneLocal': phoneLocal,
    'homeRegion': homeRegion,
    'homeCity': homeCity,
    'homeCityOther': homeCityOther,
    'emergName': emergName,
    'emergPhoneLocal': emergPhoneLocal,
    'nationalId': nationalId,
    'residenceId': residenceId,
    'passportNumber': passportNumber,
    'passportExpiryMs': passportExpiryMs,
    'travelType': travelType,
    'departureRegion': departureRegion,
    'departureCity': departureCity,
    'departureCityOther': departureCityOther,
    'travelMonth': travelMonth,
    'travelerCount': travelerCount,
    'previousHajj': previousHajj,
    'flightIncluded': flightIncluded,
    'roomPreference': roomPreference,
    'makkahMadinah': makkahMadinah,
    'healthIssues': healthIssues,
    'wheelchair': wheelchair,
    'mahramName': mahramName,
    'mahramRelation': mahramRelation,
    'mahramPassport': mahramPassport,
    'packageType': packageType,
    'packageId': packageId,
    'notes': notes,
    'companions': companions.map((c) => c.toJson()).toList(),
    'passportFilePath': passportFilePath,
    'idFrontFilePath': idFrontFilePath,
    'idBackFilePath': idBackFilePath,
    'photoFilePath': photoFilePath,
  };

  static HajjApplicationDraft? fromJsonString(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return fromJson(m);
    } catch (_) {
      return null;
    }
  }

  static HajjApplicationDraft? fromJson(Map<String, dynamic> m) {
    final v = m['v'];
    if (v is! int || v != schemaVersion) return null;
    final companionsRaw = m['companions'];
    final companions = <HajjCompanionDraft>[];
    if (companionsRaw is List) {
      for (final e in companionsRaw) {
        if (e is Map<String, dynamic>) {
          final c = HajjCompanionDraft.fromJson(e);
          if (c != null) companions.add(c);
        }
      }
    }
    return HajjApplicationDraft(
      savedAtMs:
          (m['savedAt'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      currentStep: (m['currentStep'] as num?)?.toInt().clamp(0, 6) ?? 0,
      termsAccepted: m['termsAccepted'] == true,
      preselectedPackageId: m['preselectedPackageId'] as String?,
      preselectedPackageName: m['preselectedPackageName'] as String?,
      preselectedType: m['preselectedType'] as String?,
      type: m['type'] as String? ?? 'Hajj',
      fullName: m['fullName'] as String? ?? '',
      arabicName: m['arabicName'] as String? ?? '',
      gender: m['gender'] as String? ?? 'Male',
      dobMs: (m['dobMs'] as num?)?.toInt(),
      phoneLocal: m['phoneLocal'] as String? ?? '',
      homeRegion: m['homeRegion'] as String? ?? '',
      homeCity: m['homeCity'] as String? ?? '',
      homeCityOther: m['homeCityOther'] as String? ?? '',
      emergName: m['emergName'] as String? ?? '',
      emergPhoneLocal: m['emergPhoneLocal'] as String? ?? '',
      nationalId: m['nationalId'] as String? ?? '',
      residenceId: m['residenceId'] as String? ?? '',
      passportNumber: m['passportNumber'] as String? ?? '',
      passportExpiryMs: (m['passportExpiryMs'] as num?)?.toInt(),
      travelType: m['travelType'] as String? ?? 'Group',
      departureRegion: m['departureRegion'] as String? ?? '',
      departureCity: m['departureCity'] as String? ?? '',
      departureCityOther: m['departureCityOther'] as String? ?? '',
      travelMonth: m['travelMonth'] as String? ?? 'January',
      travelerCount: (m['travelerCount'] as num?)?.toInt().clamp(1, 20) ?? 1,
      previousHajj: m['previousHajj'] == true,
      flightIncluded: m['flightIncluded'] == true,
      roomPreference: m['roomPreference'] as String? ?? 'Double',
      makkahMadinah: m['makkahMadinah'] == true,
      healthIssues: m['healthIssues'] as String? ?? '',
      wheelchair: m['wheelchair'] == true,
      mahramName: m['mahramName'] as String? ?? '',
      mahramRelation: m['mahramRelation'] as String? ?? '',
      mahramPassport: m['mahramPassport'] as String? ?? '',
      packageType: m['packageType'] as String? ?? 'Economy',
      packageId: m['packageId'] as String?,
      notes: m['notes'] as String? ?? '',
      companions: companions,
      passportFilePath: m['passportFilePath'] as String?,
      idFrontFilePath:
          (m['idFrontFilePath'] as String?) ?? (m['idFilePath'] as String?),
      idBackFilePath: m['idBackFilePath'] as String?,
      photoFilePath: m['photoFilePath'] as String?,
    );
  }

  String toJsonString() => jsonEncode(toJson());
}

class HajjCompanionDraft {
  HajjCompanionDraft({
    required this.fullName,
    required this.arabicName,
    required this.gender,
    this.dobMs,
    required this.passportNumber,
    this.passportExpiryMs,
    required this.nationalId,
    required this.phoneLocal,
  });

  final String fullName;
  final String arabicName;
  final String gender;
  final int? dobMs;
  final String passportNumber;
  final int? passportExpiryMs;
  final String nationalId;
  final String phoneLocal;

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    'arabicName': arabicName,
    'gender': gender,
    'dobMs': dobMs,
    'passportNumber': passportNumber,
    'passportExpiryMs': passportExpiryMs,
    'nationalId': nationalId,
    'phoneLocal': phoneLocal,
  };

  static HajjCompanionDraft? fromJson(Map<String, dynamic> m) {
    return HajjCompanionDraft(
      fullName: m['fullName'] as String? ?? '',
      arabicName: m['arabicName'] as String? ?? '',
      gender: m['gender'] as String? ?? 'Male',
      dobMs: (m['dobMs'] as num?)?.toInt(),
      passportNumber: m['passportNumber'] as String? ?? '',
      passportExpiryMs: (m['passportExpiryMs'] as num?)?.toInt(),
      nationalId: m['nationalId'] as String? ?? '',
      phoneLocal: m['phoneLocal'] as String? ?? '',
    );
  }
}
