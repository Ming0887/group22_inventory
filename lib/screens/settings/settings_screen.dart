import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../widgets/design_widgets.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  final ValueChanged<bool> onThemeChanged;
  const SettingsScreen({super.key, required this.onThemeChanged});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool notifications = true;
  bool expiryReminders = true;
  bool lowStockReminders = true;
  String language = 'English';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('App settings')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      children: [
        const PageIntro(
          eyebrow: 'MAKE IT YOURS',
          title: 'Preferences',
          subtitle: 'A workspace tailored to your routine.',
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.deep,
            borderRadius: BorderRadius.circular(21),
          ),
          child: const Row(
            children: [
              ToneIcon(
                icon: Icons.tune_rounded,
                color: Color(0xFFB6EBC9),
                size: 49,
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your app, your way',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Manage your viewing and alerts.',
                      style: TextStyle(color: Color(0xFFC5E8D5), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'Personalization'),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 4,
                ),
                leading: const ToneIcon(
                  icon: Icons.language_rounded,
                  color: AppColors.primary,
                  size: 41,
                ),
                title: const Text(
                  'Language',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: Text(
                  language,
                  style: const TextStyle(color: AppColors.grey, fontSize: 11),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.grey,
                ),
                onTap: () async {
                  final answer = await showDialog<String>(
                    context: context,
                    builder: (_) => SimpleDialog(
                      title: const Text('Choose language'),
                      children: ['English', 'Bahasa Melayu', '中文']
                          .map(
                            (s) => SimpleDialogOption(
                              child: Text(s),
                              onPressed: () => Navigator.pop(context, s),
                            ),
                          )
                          .toList(),
                    ),
                  );
                  if (answer != null) setState(() => language = answer);
                },
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.dark_mode_rounded,
                  color: AppColors.blue,
                  size: 41,
                ),
                title: const Text(
                  'Dark appearance',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: const Text(
                  'Switch the theme',
                  style: TextStyle(fontSize: 11),
                ),
                activeColor: AppColors.primary,
                value: Theme.of(context).brightness == Brightness.dark,
                onChanged: widget.onThemeChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'Notifications'),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.notifications_active_outlined,
                  color: AppColors.primary,
                  size: 41,
                ),
                title: const Text(
                  'Push notifications',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: const Text(
                  'Master notification control',
                  style: TextStyle(fontSize: 11),
                ),
                value: notifications,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => notifications = v),
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.hourglass_bottom_rounded,
                  color: AppColors.orange,
                  size: 41,
                ),
                title: const Text(
                  'Expiry reminders',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: const Text(
                  'Items nearing expiration',
                  style: TextStyle(fontSize: 11),
                ),
                value: expiryReminders,
                activeColor: AppColors.primary,
                onChanged: notifications
                    ? (v) => setState(() => expiryReminders = v)
                    : null,
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                secondary: const ToneIcon(
                  icon: Icons.inventory_outlined,
                  color: AppColors.blue,
                  size: 41,
                ),
                title: const Text(
                  'Low-stock reminders',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: const Text(
                  'When supplies are running low',
                  style: TextStyle(fontSize: 11),
                ),
                value: lowStockReminders,
                activeColor: AppColors.primary,
                onChanged: notifications
                    ? (v) => setState(() => lowStockReminders = v)
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'App information'),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.primary,
                ),
                title: const Text('About SmartStock'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.verified_outlined,
                  color: AppColors.primary,
                ),
                title: Text('Version'),
                trailing: Text(
                  '2.0 • Studio',
                  style: TextStyle(color: AppColors.grey, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Language and notification preferences are visual prototypes. Push notifications require device integration.',
          style: TextStyle(fontSize: 10, height: 1.5, color: AppColors.grey),
        ),
      ],
    ),
  );
}
