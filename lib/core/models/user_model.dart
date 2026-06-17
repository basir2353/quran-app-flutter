class UserModel {
  final String id;
  final String email;
  final String name;
  final String? username;
  final String? phone;
  final String role;
  final bool isVerified;
  final bool profileCompleted;
  final String? gender;
  final String? dateOfBirth;
  final String? country;
  final String? city;
  final String? profilePhoto;

  const UserModel({
    required this.id,
    required this.email,
    required this.name,
    this.username,
    this.phone,
    required this.role,
    required this.isVerified,
    required this.profileCompleted,
    this.gender,
    this.dateOfBirth,
    this.country,
    this.city,
    this.profilePhoto,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      name: json['name'] as String? ?? json['email'] as String? ?? '',
      username: json['username'] as String?,
      phone: json['phone'] as String?,
      role: json['role'] as String? ?? 'Member',
      isVerified: json['isVerified'] as bool? ?? false,
      profileCompleted: json['profileCompleted'] as bool? ?? false,
      gender: json['gender'] as String?,
      dateOfBirth: json['dateOfBirth'] as String?,
      country: json['country'] as String?,
      city: json['city'] as String?,
      profilePhoto: json['profilePhoto'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'username': username,
    'phone': phone,
    'role': role,
    'isVerified': isVerified,
    'profileCompleted': profileCompleted,
    'gender': gender,
    'dateOfBirth': dateOfBirth,
    'country': country,
    'city': city,
    'profilePhoto': profilePhoto,
  };

  UserModel copyWith({
    String? id,
    String? email,
    String? name,
    String? username,
    String? phone,
    String? role,
    bool? isVerified,
    bool? profileCompleted,
    String? gender,
    String? dateOfBirth,
    String? country,
    String? city,
    String? profilePhoto,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      username: username ?? this.username,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      isVerified: isVerified ?? this.isVerified,
      profileCompleted: profileCompleted ?? this.profileCompleted,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      country: country ?? this.country,
      city: city ?? this.city,
      profilePhoto: profilePhoto ?? this.profilePhoto,
    );
  }
}
