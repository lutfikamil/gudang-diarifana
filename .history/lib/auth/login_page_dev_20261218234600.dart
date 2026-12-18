import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/gestures.dart';
import '../services/auth_service.dart';
import '../pages/dashboard_page.dart';
import 'register_page.dart';

class DevLoginPage extends StatefulWidget {
  const DevLoginPage({super.key});

  @override
  State<DevLoginPage> createState() => _DevLoginPageState();
}

class _DevLoginPageState extends State<DevLoginPage> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;
  bool sendingReset = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _validate() {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text.trim();

    if (email.isEmpty || pass.isEmpty) {
      _showError("Email dan password wajib diisi");
      return false;
    }

    if (!email.contains('@') || !email.contains('.')) {
      _showError("Format email tidak valid");
      return false;
    }

    if (pass.length < 6) {
      _showError("Password minimal 6 karakter");
      return false;
    }

    return true;
  }

  Future<void> _forgotPassword() async {
    if (sendingReset || loading) return;
    final resetEmailCtrl = TextEditingController(text: emailCtrl.text.trim());
    final formKey = GlobalKey<FormState>();

    final email = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Lupa password?'),
            content: Form(
              key: formKey,
              child: TextFormField(
                controller: resetEmailCtrl,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email akun',
                  hintText: 'nama@email.com',
                ),
                validator: (value) {
                  final input = value?.trim() ?? '';
                  if (input.isEmpty ||
                      !input.contains('@') ||
                      !input.contains('.')) {
                    return 'Masukkan alamat email yang valid';
                  }
                  return null;
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, resetEmailCtrl.text.trim());
                  }
                },
                child: const Text('Kirim link'),
              ),
            ],
          ),
    );
    resetEmailCtrl.dispose();
    if (email == null || !mounted) return;

    setState(() => sendingReset = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      emailCtrl.text = email;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jika email terdaftar, link reset password akan dikirim. Periksa kotak masuk atau folder spam.',
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'invalid-email' => 'Format email tidak valid',
        'too-many-requests' => 'Terlalu banyak permintaan. Coba lagi nanti.',
        'network-request-failed' => 'Periksa koneksi internet Anda.',
        _ =>
          'Tidak dapat mengirim link reset password. Periksa email dan coba lagi.',
      };
      _showError(message);
    } catch (error) {
      _showError('Gagal mengirim link reset password: $error');
    } finally {
      if (mounted) setState(() => sendingReset = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // LOGO
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset(
                        'assets/images/logo-la.png',
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // JUDUL
                    Text(
                      'GUDANG LA GROSIR',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 6),

                    const Text('Manajemen Gudang', textAlign: TextAlign.center),

                    const SizedBox(height: 24),

                    // EMAIL
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PASSWORD
                    TextField(
                      controller: passCtrl,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip:
                              obscurePassword
                                  ? 'Tampilkan password'
                                  : 'Sembunyikan password',
                          onPressed:
                              () => setState(
                                () => obscurePassword = !obscurePassword,
                              ),
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed:
                            (loading || sendingReset) ? null : _forgotPassword,
                        child:
                            sendingReset
                                ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Text('Lupa password?'),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // TOMBOL LOGIN
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            loading
                                ? null
                                : () async {
                                  if (!_validate()) return;

                                  setState(() => loading = true);

                                  try {
                                    await AuthService.login(
                                      email: emailCtrl.text.trim(),
                                      password: passCtrl.text.trim(),
                                    );

                                    if (!context.mounted) return;

                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => DashboardPage(),
                                      ),
                                    );
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    _showError(e.toString());
                                  } finally {
                                    if (context.mounted) {
                                      setState(() => loading = false);
                                    }
                                  }
                                },
                        child:
                            loading
                                ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Text('LOGIN'),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // DAFTAR AKUN
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterPage(),
                          ),
                        );
                      },
                      child: const Text('Belum punya akun? Daftar di sini'),
                    ),

                    const SizedBox(height: 12),

                    // FOOTER
                    const Text(
                      'SELAMAT DATANG DI APLIKASI GUDANG LA GROSIR',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 12),

                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                        children: [
                          const TextSpan(text: 'Created by '),
                          TextSpan(
                            text: 'lm-Digital',
                            style: const TextStyle(
                              color: Colors.blue,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer:
                                TapGestureRecognizer()
                                  ..onTap = () async {
                                    final url = Uri.parse(
                                      'https://diarifana.my.id',
                                    );

                                    if (await canLaunchUrl(url)) {
                                      await launchUrl(
                                        url,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    }
                                  },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
