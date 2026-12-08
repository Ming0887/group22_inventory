import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../utils/helpers.dart';
import '../../widgets/design_widgets.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final formKey = GlobalKey<FormState>();
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  bool hidden = true;
  @override
  void dispose() {
    current.dispose();
    next.dispose();
    confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change password')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      children: [
        const PageIntro(
          eyebrow: 'STAY SECURE',
          title: 'New password',
          subtitle: 'A stronger password keeps your store safer.',
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            children: [
              ToneIcon(
                icon: Icons.lock_reset_rounded,
                color: AppColors.primary,
                size: 52,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Use at least 6 characters for your new password.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 23),
        Form(
          key: formKey,
          child: Column(
            children: [
              TextFormField(
                controller: current,
                obscureText: hidden,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Enter current password' : null,
              ),
              const SizedBox(height: 13),
              TextFormField(
                controller: next,
                obscureText: hidden,
                decoration: const InputDecoration(
                  labelText: 'New password',
                  prefixIcon: Icon(Icons.password_rounded),
                ),
                validator: (v) => v == null || v.length < 6
                    ? 'At least 6 characters required'
                    : null,
              ),
              const SizedBox(height: 13),
              TextFormField(
                controller: confirm,
                obscureText: hidden,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.verified_user_outlined),
                ),
                validator: (v) =>
                    v != next.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Checkbox(
                    value: !hidden,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => hidden = !(v ?? false)),
                  ),
                  const Text('Show passwords', style: TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: () {
            if (formKey.currentState!.validate())
              showInfo(
                context,
                'Form validated. Updating passwords requires Firebase Authentication or another backend.',
              );
          },
          icon: const Icon(Icons.shield_outlined),
          label: const Text('Update password'),
        ),
      ],
    ),
  );
}
