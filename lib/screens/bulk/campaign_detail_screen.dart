import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass_card.dart';

class CampaignDetailScreen extends StatelessWidget {
  final String campaignId;
  const CampaignDetailScreen({super.key, required this.campaignId});

  Widget _card(BuildContext context, String label, int value, Color color) =>
      GlassCard(
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$value',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: color)),
              Text(label,
                  style: TextStyle(fontSize: 11.5, color: context.cSoft)),
            ]),
      );

  @override
  Widget build(BuildContext context) {
    final matches =
        AppData.instance.campaigns.where((x) => x.id == campaignId).toList();
    if (matches.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Campaign Details')),
        body: const Center(child: Text('Campaign not found')),
      );
    }
    final c = matches.first;
    final hasRecipients = c.recipientsList.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Campaign Details',
              style:
                  TextStyle(color: context.cTxt, fontWeight: FontWeight.w800))),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: hasRecipients ? 4 : 3,
        itemBuilder: (context, index) {
          if (index == 0) {
            return GlassCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: context.cTxt)),
                    const SizedBox(height: 6),
                    Text(c.message,
                        style: TextStyle(color: context.cSoft)),
                    const SizedBox(height: 10),
                    Text('${c.date}',
                        style: TextStyle(
                            fontSize: 11.5, color: context.cFaint)),
                  ]),
            );
          }
          if (index == 1) {
            return const SizedBox(height: 12);
          }
          if (index == 2) {
            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.4,
              children: [
                _card(context, 'Recipients', c.recipients, context.cAccent),
                _card(context, 'Sent', c.sent, kAccentDarkBlueSoft),
                _card(context, 'Delivered', c.delivered, kSuccessGreen),
                _card(context, 'Failed', c.failed, kFailRed),
              ],
            );
          }
          // Keep the original single card, but build its potentially long
          // recipient list lazily.
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Recipients',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: context.cTxt,
                          fontSize: 14)),
                  const SizedBox(height: 6),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: c.recipientsList.length,
                    itemBuilder: (context, recipientIndex) {
                      final recipient = c.recipientsList[recipientIndex];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(children: [
                          Icon(Icons.person_outline_rounded,
                              size: 15, color: context.cFaint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(recipient,
                                style: TextStyle(
                                    fontSize: 12.5, color: context.cTxt)),
                          ),
                        ]),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
