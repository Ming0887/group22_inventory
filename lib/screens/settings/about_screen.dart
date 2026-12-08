import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../widgets/design_widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About SmartStock')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
      children: [
        Container(
          height: 260,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.deep, Color(0xFF23805A)],
            ),
            borderRadius: BorderRadius.circular(27),
          ),
          child: Stack(
            children: [
              const Positioned.fill(child: DecorativeCircles()),
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ToneIcon(
                      icon: Icons.inventory_2_rounded,
                      color: Color(0xFFBDEED0),
                      size: 76,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'smartstock',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        fontSize: 31,
                        letterSpacing: -1,
                      ),
                    ),
                    SizedBox(height: 7),
                    Text(
                      'Less waste. More control.',
                      style: TextStyle(color: Color(0xFFD6F2E2), fontSize: 13),
                    ),
                    SizedBox(height: 12),
                    Eyebrow('STUDIO EDITION • V2.0', color: Color(0xFFBDEED0)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),
        const SectionHeading(title: 'Our purpose'),
        const SizedBox(height: 11),
        const Panel(
          child: Text(
            'SmartStock helps mini-mart owners manage their products, stay ahead of expiration dates and avoid unnecessary stock waste. Designed to make everyday inventory work simple, clear and enjoyable.',
            style: TextStyle(fontSize: 13, height: 1.6),
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Built around three goals'),
        const SizedBox(height: 11),
        const Panel(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ToneIcon(
                  icon: Icons.inventory_2_rounded,
                  color: AppColors.primary,
                  size: 42,
                ),
                title: Text('Organize stock'),
              ),
              Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ToneIcon(
                  icon: Icons.event_available_rounded,
                  color: AppColors.orange,
                  size: 42,
                ),
                title: Text('Track expiration dates'),
              ),
              Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ToneIcon(
                  icon: Icons.eco_rounded,
                  color: AppColors.blue,
                  size: 42,
                ),
                title: Text('Reduce product waste'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
