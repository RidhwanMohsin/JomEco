/// A signed-in JomCharge account.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.isAdmin = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    if (id is! int || name is! String || email is! String) {
      throw const FormatException('Invalid user.');
    }
    // Older servers do not send the flag: not an admin.
    return AppUser(
      id: id,
      name: name,
      email: email,
      isAdmin: json['is_admin'] == true,
    );
  }

  final int id;
  final String name;
  final String email;

  /// Can set station statuses and remove driver reports. The server checks
  /// this again on every admin request.
  final bool isAdmin;

  /// The first word of the name, for greetings.
  String get firstName {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed.split(RegExp(r'\s+')).first;
  }
}
