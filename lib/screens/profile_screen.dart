import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../widgets/design_widgets.dart';
import 'settings/settings_screen.dart';
import 'settings/account_settings_screen.dart';
import 'settings/privacy_settings_screen.dart';
import 'settings/help_support_screen.dart';

class ProfileScreen extends StatelessWidget {
  final String userName;
  final String email;
  final VoidCallback onLogout;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<String> onNameChanged;
  final VoidCallback onNearby;
  final VoidCallback onAlerts;
  const ProfileScreen({
    super.key,
    required this.userName,
    required this.email,
    required this.onLogout,
    required this.onThemeChanged,
    required this.onNameChanged,
    required this.onNearby,
    required this.onAlerts,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
    children: [
      const PageIntro(
        eyebrow: 'YOUR WORKSPACE',
        title: 'My profile',
        subtitle: 'Make SmartStock feel like your own.',
      ),
      const SizedBox(height: 22),
      Container(
        height: 209,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF11382B), Color(0xFF25815C)],
          ),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: DecorativeCircles()),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 64,
                    width: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDBF4E5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.primary,
                      size: 36,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.6,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFD3F0DE),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 11),
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        color: Color(0xFFB7EBCB),
                        size: 15,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Store member',
                        style: TextStyle(
                          color: Color(0xFFB7EBCB),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      const SectionHeading(title: 'Your preferences'),
      const SizedBox(height: 12),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        child: Column(
          children: [
            _ProfileRow(
              icon: Icons.settings_suggest_rounded,
              color: AppColors.primary,
              title: 'App settings',
              subtitle: 'Appearance, language & alerts',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      SettingsScreen(onThemeChanged: onThemeChanged),
                ),
              ),
            ),
            const Divider(height: 1, indent: 64),
            _ProfileRow(
              icon: Icons.person_outline_rounded,
              color: AppColors.blue,
              title: 'Account settings',
              subtitle: 'Name, email & password',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AccountSettingsScreen(
                    initialName: userName,
                    initialEmail: email,
                    onNameChanged: onNameChanged,
                  ),
                ),
              ),
            ),
            const Divider(height: 1, indent: 64),
            _ProfileRow(
              icon: Icons.lock_outline_rounded,
              color: const Color(0xFF9273BA),
              title: 'Privacy & security',
              subtitle: 'Permissions & data protection',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PrivacySettingsScreen(),
                ),
              ),
            ),
            const Divider(height: 1, indent: 64),
            _ProfileRow(
              icon: Icons.location_on_outlined,
              color: AppColors.primary,
              title: 'Nearby restock stores',
              subtitle: 'GPS map & nearby grocery outlets',
              onTap: onNearby,
            ),
            const Divider(height: 1, indent: 64),
            _ProfileRow(
              icon: Icons.notifications_active_outlined,
              color: AppColors.orange,
              title: 'Inventory alerts',
              subtitle: 'Expiry and low-stock reminders',
              onTap: onAlerts,
            ),
            const Divider(height: 1, indent: 64),
            _ProfileRow(
              icon: Icons.help_outline_rounded,
              color: AppColors.orange,
              title: 'Help & support',
              subtitle: 'FAQ, feedback & about',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      OutlinedButton.icon(
        onPressed: onLogout,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: Color(0xFFEBD7D6)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        icon: const Icon(Icons.logout_rounded, color: AppColors.red),
        label: const Text(
          'Sign out',
          style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: 16),
      const Center(
        child: Text(
          'SmartStock • Designed to reduce waste',
          style: TextStyle(fontSize: 10, color: AppColors.grey),
        ),
      ),
    ],
  );
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ProfileRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(15),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Row(
        children: [
          ToneIcon(icon: icon, color: color, size: 43),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.grey,
            size: 21,
          ),
        ],
      ),
    ),
  );
}
