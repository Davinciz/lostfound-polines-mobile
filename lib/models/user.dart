class User {
  final String id;
  final String? nim;
  final String? name;
  final String? email;
  final String? role;
  final String? fcmToken;
  final String? profileImageUrl;
  final String? whatsapp;
  final bool waVisible;

  User({
    required this.id,
    this.nim,
    this.name,
    this.email,
    this.role,
    this.fcmToken,
    this.profileImageUrl,
    this.whatsapp,
    this.waVisible = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String? ?? '',
      nim: json['nim'] as String?,
      name: json['name'] as String?,
      email: json['email'] as String?,
      role: json['role'] as String?,
      fcmToken: json['fcm_token'] as String?,
      profileImageUrl: json['profile_image_url'] as String?,
      whatsapp: json['whatsapp'] as String?,
      waVisible: json['wa_visible'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nim': nim,
      'name': name,
      'email': email,
      'role': role,
      'fcm_token': fcmToken,
      'profile_image_url': profileImageUrl,
      'whatsapp': whatsapp,
      'wa_visible': waVisible,
    };
  }

  User copyWith({bool? waVisible}) {
    return User(
      id: id,
      nim: nim,
      name: name,
      email: email,
      role: role,
      fcmToken: fcmToken,
      profileImageUrl: profileImageUrl,
      whatsapp: whatsapp,
      waVisible: waVisible ?? this.waVisible,
    );
  }

  bool get isAdmin => role == 'admin';
  bool get isUser => role == 'user';
}
