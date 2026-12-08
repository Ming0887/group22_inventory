import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../widgets/design_widgets.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy policy')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
      children: [
        const PageIntro(
          eyebrow: 'TRANSPARENCY MATTERS',
          title: 'Privacy policy',
          subtitle: 'How your information is handled.',
        ),
        const SizedBox(height: 22),
        const Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current prototype',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 11),
              Text(
                'SmartStock is an educational app. Inventory records are saved in account-separated on-device SQLite caches, and product photos are copied to account-separated app-local storage. When configured with Supabase or the documented HTTPS API, authentication and inventory synchronization use that selected backend. When you tap Nearby and request location access, your GPS coordinates are sent to the public third-party Overpass API to discover nearby mapped stores; map tiles are loaded from OpenStreetMap. Using Directions opens an external maps app/browser with the destination coordinates. Store and notification preferences may still reset when you reopen the app.',
                style: TextStyle(height: 1.6, fontSize: 13),
              ),
              SizedBox(height: 20),
              Text(
                'Before a real launch',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 11),
              Text(
                'A production privacy policy should explain which information is collected, why it is needed, where it is stored, who can access it, retention and deletion rules, and how users can ask questions about their data.',
                style: TextStyle(height: 1.6, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'This page is an informational prototype, not a final legal policy.',
          style: TextStyle(fontSize: 11, color: AppColors.grey),
        ),
      ],
    ),
  );
}
