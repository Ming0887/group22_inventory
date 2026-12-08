import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../widgets/design_widgets.dart';
import 'privacy_policy_screen.dart';

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});
  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  bool biometric = false;
  bool hideEmail = true;
  bool analytics = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy & security')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      children: [
        const PageIntro(
          eyebrow: 'YOUR PEACE OF MIND',
          title: 'Privacy first',
          subtitle: 'Be in control of your personal information.',
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.mint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Row(
            children: [
              ToneIcon(
                icon: Icons.shield_rounded,
                color: AppColors.primary,
                size: 55,
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Control your data',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Choose what feels right for you.',
                      style: TextStyle(color: AppColors.primary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'Security controls'),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.fingerprint_rounded,
                  color: AppColors.primary,
                  size: 42,
                ),
                title: const Text(
                  'Biometric login',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Fingerprint or face recognition',
                  style: TextStyle(fontSize: 11),
                ),
                value: biometric,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => biometric = v),
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.visibility_off_outlined,
                  color: AppColors.blue,
                  size: 42,
                ),
                title: const Text(
                  'Hide email',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Profile visibility preference',
                  style: TextStyle(fontSize: 11),
                ),
                value: hideEmail,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => hideEmail = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 23),
        const SectionHeading(title: 'Data preferences'),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.analytics_outlined,
                  color: AppColors.orange,
                  size: 42,
                ),
                title: const Text(
                  'Usage analytics',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Anonymous insights',
                  style: TextStyle(fontSize: 11),
                ),
                value: analytics,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => analytics = v),
              ),
              const Divider(height: 1, indent: 68),
              ListTile(
                leading: const ToneIcon(
                  icon: Icons.policy_outlined,
                  color: AppColors.primary,
                  size: 42,
                ),
                title: const Text(
                  'Privacy policy',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PrivacyPolicyScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Prototype notice: these controls are visual preferences. Biometric login and privacy settings do not enforce device security until backend/device integration is added.',
          style: TextStyle(fontSize: 11, color: AppColors.grey, height: 1.5),
        ),
      ],
    ),
  );
}
