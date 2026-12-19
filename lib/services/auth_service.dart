import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Authentication and role state for the single warehouse instance.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static String? _role;

  static String? get role => _role;
  static User? get currentUser => _auth.currentUser;

  static Future<UserCredential> registerAuth({
    required String email,
    required String password,
    String name = '',
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _initializeUserProfile(
      credential.user!,
      name: name,
      allowCreate: true,
    );
    return credential;
  }

  static Future<void> login({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    await _loadUserSession();
  }

  static Future<void> restoreSession() async {
    if (_auth.currentUser == null) return;
    try {
      await _loadUserSession();
    } catch (error) {
      final message = error.toString();
      if (!message.contains('Akun ini sudah dinonaktifkan') &&
          !message.contains(
            'Pendaftaran Anda masih menunggu persetujuan admin',
          ) &&
          !message.contains('Pendaftaran Anda ditolak oleh admin') &&
          !message.contains('Profil pengguna tidak ditemukan')) {
        rethrow;
      }
    }
  }

  static Future<void> _loadUserSession() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User belum login');
    try {
      await _initializeUserProfile(user);
    } catch (error) {
      final message = error.toString();
      if (message.contains('Akun ini sudah dinonaktifkan') ||
          message.contains(
            'Pendaftaran Anda masih menunggu persetujuan admin',
          ) ||
          message.contains('Pendaftaran Anda ditolak oleh admin') ||
          message.contains('Profil pengguna tidak ditemukan')) {
        await _auth.signOut();
        _role = null;
      }
      rethrow;
    }
  }

  /// The first Firebase account is the single default admin. Later accounts
  /// get a regular role and cannot claim admin by creating their own profile.
  static Future<void> _initializeUserProfile(
    User user, {
    String? name,
    bool allowCreate = false,
  }) async {
    final profileRef = _db.collection('users').doc(user.uid);
    final configRef = _db.collection('app_config').doc('instance');

    _role = await _db.runTransaction<String>((transaction) async {
      final profile = await transaction.get(profileRef);
      final config = await transaction.get(configRef);

      if (profile.exists) {
        final existingRole = profile.data()?['role'] as String? ?? 'user';
        if (!config.exists && existingRole == 'admin') {
          transaction.set(configRef, {
            'adminUid': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        final status = profile.data()?['status'] as String? ?? 'approved';
        if (status == 'pending') {
          throw Exception('Pendaftaran Anda masih menunggu persetujuan admin.');
        }
        if (status == 'rejected') {
          throw Exception(
            'Pendaftaran Anda ditolak oleh admin. Hubungi admin untuk informasi lebih lanjut.',
          );
        }
        if (profile.data()?['active'] == false) {
          throw Exception('Akun ini sudah dinonaktifkan');
        }
        return existingRole;
      }

      if (config.exists && !allowCreate) {
        throw Exception('Profil pengguna tidak ditemukan. Hubungi admin.');
      }

      final isFirstAccount = !config.exists;
      final assignedRole = isFirstAccount ? 'admin' : 'user';
      transaction.set(profileRef, {
        'email': user.email,
        'name': (name?.isNotEmpty ?? false) ? name : user.displayName ?? '',
        'role': assignedRole,
        'status': isFirstAccount ? 'approved' : 'pending',
        'active': isFirstAccount,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (isFirstAccount) {
        transaction.set(configRef, {
          'adminUid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      return assignedRole;
    });
  }

  static bool isOwner() => _role == 'owner' || _role == 'admin';
  static bool isAdmin() => _role == 'admin';
  static bool isStaff() => _role == 'staff';
  static bool isUser() => _role == 'user';
  static bool isCustomservices() => _role == 'customservices';
  static bool isSuplayer() => _role == 'suplayer';

  static Future<void> logout() async {
    await _auth.signOut();
    _role = null;
  }
}
