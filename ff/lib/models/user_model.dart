class UserModel {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phoneNumber;
  final String? authority;
  final Map<String, dynamic>? image;

  const UserModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phoneNumber,
    this.authority,
    this.image,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['_id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phoneNumber']?.toString() ?? '',
      authority: json['authority'] ?? '',
      image: json['image'] is Map<String, dynamic> ? json['image'] : null,
    );
  }

  UserModel copyWith({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? email,
    String? authority,
    Map<String, dynamic>? image,
  }) {
    return UserModel(
      id: id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      authority: authority ?? this.authority,
      image: image ?? this.image,
    );
  }

  static UserModel empty() {
    return const UserModel(
      id: '',
      firstName: '',
      lastName: '',
      email: '',
      phoneNumber: '',
      authority: null,
      image: null,
    );
  }

  static UserModel fromMap(Map<String, String> updates) {
    if (updates.containsKey('_id') &&
        updates.containsKey('firstName') &&
        updates.containsKey('lastName') &&
        updates.containsKey('email') &&
        updates.containsKey('phoneNumber')) {
      return UserModel(
        id: updates['_id'] ?? '',
        firstName: updates['firstName'] ?? '',
        lastName: updates['lastName'] ?? '',
        email: updates['email'] ?? '',
        phoneNumber: updates['phoneNumber'] ?? '',
        authority: updates['authority'],
        image:
            updates['image'] != null
                ? Map<String, dynamic>.from(updates['image'] as Map)
                : null,
      );
    } else {
      throw ArgumentError('Missing required fields in updates map');
    }
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phoneNumber': phoneNumber,
      'authority': authority,
      'image': image,
    };
  }
}
