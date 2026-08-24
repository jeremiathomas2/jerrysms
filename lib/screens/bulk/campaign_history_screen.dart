import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/campaign.dart';
import '../../services/app_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass_card.dart';
import 'campaign_detail_screen.dart';

class CampaignHistoryScreen extends StatefulWidget {
  const CampaignHistoryScreen({super.key});

  @override
  State<CampaignHistoryScreen> createState() => _CampaignHistoryScreenState();
}

class _CampaignHistoryScreenState extends State<CampaignHistoryScreen> {
  final AppData data = AppData.instance;

  Color _statusColor(CampaignStatus s) {
    switch (s) {
      case CampaignStatus.completed:
        return kSuccessGreen;
      case CampaignStatus.partiallyCompleted:
        return kPendingAmber;
      case CampaignStatus.failed:
      case CampaignStatus.cancelled:
        return kFailRed;
      default:
        return context.cAccent;
    }
  }

  String _statusText(CampaignStatus s) => s.name
      .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]}')
      .trim();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
              title: Text('Campaign History',
                  style: TextStyle(
                      color: context.cTxt, fontWeight: FontWeight.w800))),
          body: data.campaigns.isEmpty
              ? Center(
                  child: Text('No campaigns yet',
                      style:
                          TextStyle(color: context.cSoft)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  children: data.campaigns.map((c) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    CampaignDetailScreen(campaignId: c.id))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(c.name,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: context.cTxt,
                                          fontSize: 15))),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                    color:
                                        _statusColor(c.status).o(0.14),
                                    borderRadius:
                                        BorderRadius.circular(20)),
                                child: Text(_statusText(c.status),
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: _statusColor(c.status))),
                              ),
                            ]),
                            const SizedBox(height: 4),
                            Text(c.message,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.cSoft)),
                            const SizedBox(height: 8),
                            Row(children: [
                              _miniStat('Recipients', c.recipients),
                              _miniStat('Sent', c.sent),
                              _miniStat('Delivered', c.delivered),
                              _miniStat('Failed', c.failed),
                            ]),
                          ],
                        ),
                      ),
                    );
                  }).toList()),
        );
      },
    );
  }

  Widget _miniStat(String label, int value) => Expanded(
        child: Column(children: [
          Text('$value',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: context.cTxt,
                  fontSize: 13)),
          Text(label,
              style:
                  TextStyle(fontSize: 9.5, color: context.cFaint)),
        ]),
      );
}
