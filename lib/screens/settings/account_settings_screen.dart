import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../utils/helpers.dart';
import '../../widgets/design_widgets.dart';
import 'change_password_screen.dart';

class AccountSettingsScreen extends StatefulWidget {
  final String initialName;
  final String initialEmail;
  final ValueChanged<String>? onNameChanged;
  const AccountSettingsScreen({
    super.key,
    required this.initialName,
    required this.initialEmail,
    this.onNameChanged,
  });
  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  late final TextEditingController name;
  late final TextEditingController email;
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.initialName);
    email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account settings')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 25),
      children: [
        const PageIntro(
          eyebrow: 'WHO YOU ARE',
          title: 'Your account',
          subtitle: 'Your profile, just the way you like it.',
        ),
        const SizedBox(height: 24),
        Center(
          child: Container(
            height: 98,
            width: 98,
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: AppColors.primary,
              size: 53,
            ),
          ),
        ),
        const SizedBox(height: 28),
        const SectionHeading(title: 'Personal information'),
        const SizedBox(height: 13),
        TextField(
          controller: name,
          decoration: const InputDecoration(
            labelText: 'Display name',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email address',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 23),
        Panel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const ToneIcon(
              icon: Icons.password_rounded,
              color: AppColors.blue,
              size: 44,
            ),
            title: const Text(
              'Change password',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text(
              'Keep your account secure',
              style: TextStyle(color: AppColors.grey, fontSize: 11),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
            ),
          ),
        ),
        const SizedBox(height: 26),
        ElevatedButton.icon(
          onPressed: () {
            if (name.text.trim().isEmpty || !email.text.contains('@')) {
              showInfo(context, 'Please enter a valid name and email.');
              return;
            }
            widget.onNameChanged?.call(name.text.trim());
            showInfo(
              context,
              'Display name updated for this session. Email changes require authentication backend.',
            );
          },
          icon: const Icon(Icons.check_rounded),
          label: const Text('Save changes'),
        ),
      ],
    ),
  );
}
