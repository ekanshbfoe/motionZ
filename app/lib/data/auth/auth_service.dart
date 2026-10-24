import 'dart:async';

/// A signed-in or guest user. v1 only ever has the local guest (ADR-0010).
class AppUser {
  const AppUser({
    required this.id,
    required this.isGuest,
    this.displayName,
    this.email,
  });

  /// Stable id used to namespace on-device storage (`users/<id>/…`).
  final String id;
  final bool isGuest;
  final String? displayName;
  final String? email;

  @override
  bool operator ==(Object other) =>
      other is AppUser &&
      other.id == id &&
      other.isGuest == isGuest &&
      other.displayName == displayName &&
      other.email == email;

  @override
  int get hashCode => Object.hash(id, isGuest, displayName, email);
}

/// Ways a user may sign in once a backend exists.
sealed class SignInMethod {
  const SignInMethod();
}

class EmailLinkSignIn extends SignInMethod {
  const EmailLinkSignIn(this.email);
  final String email;
}

class GoogleSignIn extends SignInMethod {
  const GoogleSignIn();
}

class SignInUnavailable implements Exception {
  const SignInUnavailable();
  @override
  String toString() => 'Sign-in is not available in this build.';
}

abstract interface class AuthService {
  AppUser get currentUser;
  Stream<AppUser> get userChanges;
  bool get canSignIn;
  Future<AppUser> signIn(SignInMethod method);
  Future<void> signOut();
}

/// The only identity in v1: a permanent on-device guest.
class LocalGuestAuth implements AuthService {
  static const guest = AppUser(id: 'local', isGuest: true);

  @override
  AppUser get currentUser => guest;

  @override
  Stream<AppUser> get userChanges => Stream.value(guest);

  @override
  bool get canSignIn => false;

  @override
  Future<AppUser> signIn(SignInMethod method) =>
      Future.error(const SignInUnavailable());

  @override
  Future<void> signOut() async {}
}
