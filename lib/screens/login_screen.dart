import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';
import '../widgets/design_widgets.dart';
import '../viewmodels/auth_view_model.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final ValueChanged<bool> onThemeChanged;
  final AuthViewModel auth;
  const LoginScreen({
    super.key,
    required this.onThemeChanged,
    required this.auth,
  });
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final keyForm = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  bool remember = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (!keyForm.currentState!.validate()) return;
    final ok = await widget.auth.login(email.text.trim(), password.text);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.auth.error ?? 'Unable to sign in.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              children: [
                Container(
                  height: 300,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF102F25), Color(0xFF237E59)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(38),
                      bottomRight: Radius.circular(38),
                    ),
                  ),
                  child: Stack(
                    children: [
                      const Positioned.fill(child: DecorativeCircles()),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 33, 30, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 47,
                                  height: 47,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(.14),
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: const Icon(
                                    Icons.inventory_2_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'smartstock',
                                  style: TextStyle(
                                    fontSize: 24,
                                    letterSpacing: -1.0,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(
                                  Icons.auto_awesome,
                                  color: Color(0xFFA8EBC8),
                                  size: 21,
                                ),
                              ],
                            ),
                            const Spacer(),
                            const Eyebrow(
                              'A SMARTER WAY TO STOCK',
                              color: Color(0xFFA7E3C0),
                            ),
                            const SizedBox(height: 13),
                            const Text(
                              'Less waste.\nMore control.',
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.08,
                                letterSpacing: -1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Your inventory, beautifully organized.',
                              style: TextStyle(
                                color: Color(0xFFD5F1E2),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 25, 26, 20),
                  child: Form(
                    key: keyForm,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Welcome back',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.7,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Sign in to continue managing your store.',
                          style: TextStyle(fontSize: 12, color: AppColors.grey),
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(
                              Icons.mail_outline_rounded,
                              color: AppColors.primary,
                            ),
                          ),
                          validator: (v) =>
                              v == null || !v.contains('@') || !v.contains('.')
                              ? 'Enter a valid email address'
                              : null,
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          controller: password,
                          obscureText: hidden,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.primary,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                hidden
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () => setState(() => hidden = !hidden),
                            ),
                          ),
                          validator: (v) => v == null || v.length < 6
                              ? 'At least 6 characters required'
                              : null,
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Checkbox(
                              value: remember,
                              activeColor: AppColors.primary,
                              onChanged: (v) =>
                                  setState(() => remember = v ?? false),
                            ),
                            const Text(
                              'Remember me',
                              style: TextStyle(fontSize: 12),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => showInfo(
                                context,
                                'Password recovery requires a connected authentication backend.',
                              ),
                              child: const Text(
                                'Forgot password?',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: widget.auth.isSubmitting ? null : login,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  widget.auth.isSubmitting
                                      ? 'Signing in...'
                                      : 'Sign in',
                                ),
                                const SizedBox(width: 8),
                                widget.auth.isSubmitting
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                      ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    RegisterScreen(auth: widget.auth),
                              ),
                            ),
                            child: const Text(
                              'New to SmartStock? Create an account',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
