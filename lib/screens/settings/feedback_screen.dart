import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';
import '../../utils/helpers.dart';
import '../../widgets/design_widgets.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final controller = TextEditingController();
  int rating = 0;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Send feedback')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      children: [
        const PageIntro(
          eyebrow: 'HELP US IMPROVE',
          title: 'Your feedback',
          subtitle: 'Every suggestion helps us grow.',
        ),
        const SizedBox(height: 24),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'How is your experience?',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    onPressed: () => setState(() => rating = i + 1),
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: i < rating ? AppColors.orange : AppColors.grey,
                      size: 33,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                rating == 0 ? 'Tap a star to rate' : '$rating / 5 stars',
                style: const TextStyle(color: AppColors.grey, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Tell us more'),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Share your ideas or tell us what we could improve...',
          ),
        ),
        const SizedBox(height: 22),
        ElevatedButton.icon(
          onPressed: () {
            if (controller.text.trim().isEmpty) {
              showInfo(context, 'Please enter your feedback first.');
              return;
            }
            showInfo(
              context,
              'Thanks for your feedback! This prototype does not transmit messages to a server.',
            );
          },
          icon: const Icon(Icons.send_rounded),
          label: const Text('Send feedback'),
        ),
      ],
    ),
  );
}
