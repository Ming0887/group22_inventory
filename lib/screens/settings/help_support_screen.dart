import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../widgets/design_widgets.dart';
import 'about_screen.dart';
import 'feedback_screen.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const questions = [
      [
        'How can I add a new product?',
        'Go to the Add tab, complete the product details, select an expiration date and save.',
      ],
      [
        'How is expiry status calculated?',
        'Expired means the expiry date has passed. Expiring Soon means the product expires within 7 days.',
      ],
      [
        'What is the low-stock threshold?',
        'A product is low stock when its quantity is less than or equal to the minimum stock value.',
      ],
      [
        'Does the app save my data?',
        'Yes. Product records are cached in on-device SQLite and selected photos are copied into app storage, so your inventory remains available after restarting or while offline.',
      ],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          const PageIntro(
            eyebrow: 'WE HAVE YOU COVERED',
            title: 'How can we help?',
            subtitle: 'Quick answers and help when you need it.',
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.deep, Color(0xFF297A59)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              children: [
                ToneIcon(
                  icon: Icons.support_agent_rounded,
                  color: Color(0xFFB6EBC9),
                  size: 60,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Here to help.',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Explore our most asked questions.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFD1EADC),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const SectionHeading(title: 'Frequently asked'),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              children: [
                for (final question in questions)
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 13),
                    title: Text(
                      question[0],
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    iconColor: AppColors.primary,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(15, 0, 15, 16),
                        child: Text(
                          question[1],
                          style: const TextStyle(
                            color: AppColors.grey,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionHeading(title: 'Get in touch'),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const ToneIcon(
                    icon: Icons.chat_bubble_outline_rounded,
                    color: AppColors.primary,
                    size: 44,
                  ),
                  title: const Text(
                    'Share feedback',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Help us make SmartStock better',
                    style: TextStyle(color: AppColors.grey, fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FeedbackScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const ToneIcon(
                    icon: Icons.info_outline,
                    color: AppColors.blue,
                    size: 44,
                  ),
                  title: const Text(
                    'About the app',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
