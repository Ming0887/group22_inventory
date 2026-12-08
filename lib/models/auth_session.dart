class AuthSession {
  final String token;
  final String email;
  final String name;

  const AuthSession({
    required this.token,
    required this.email,
    required this.name,
  });

  Map<String, String> toJson() => {
    'token': token,
    'email': email,
    'name': name,
  };

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    token: json['token'] as String,
    email: json['email'] as String,
    name: json['name'] as String,
  );
}
