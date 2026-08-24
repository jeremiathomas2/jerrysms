import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/campaign.dart';
import '../../models/message.dart';
import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';

class BulkProgressScreen extends StatefulWidget {
  final String campaignId;
  const BulkProgressScreen({super.key, required this.campaignId});

  @override
  State<BulkProgressScreen> createState() => _BulkProgressScreenState();
}

class _BulkProgressScreenState extends State<BulkProgressScreen> {
  final AppData data = AppData.instance;
  late CampaignModel campaign;
  bool _cancelled = false;
  int _persistCounter = 0;

  @override
  void initState() {
    super.initState();
    final matches =
        data.campaigns.where((c) => c.id == widget.campaignId).toList();
    campaign = matches.isNotEmpty
        ? matches.first
        : CampaignModel(
            id: widget.campaignId,
            name: 'Bulk Campaign',
            message: '',
            date: DateTime.now(),
            recipients: 0);
    _runCampaign();
  }

  Future<void> _runCampaign() async {
    campaign.status = CampaignStatus.sending;
    data.persistCampaign(campaign);

    for (final number in List<String>.from(campaign.recipientsList)) {
      if (_cancelled) return;
      final status = await SmsPlatformBridge.sendSms(
        to: number,
        body: campaign.message,
        simId: data.resolveDefaultSim().id,
      );
      if (_cancelled) return;
      setState(() {
        campaign.sent++;
        campaign.pending = campaign.recipients - campaign.sent;
        if (status == MessageStatus.failed) {
          campaign.failed++;
        } else {
          // Delivery reports arrive asynchronously on device; count optimistic
          // deliveries here and reconcile via carrier reports when wired.
          campaign.delivered++;
        }
      });
      if (++_persistCounter % 5 == 0 || campaign.sent >= campaign.recipients) {
        data.persistCampaign(campaign);
      }
      if (!SmsPlatformBridge.nativeAvailable) {
        await Future.delayed(const Duration(milliseconds: 140));
      }
    }

    if (_cancelled) return;
    setState(() {
      campaign.status = campaign.failed == 0
          ? CampaignStatus.completed
          : CampaignStatus.partiallyCompleted;
    });
    await data.persistCampaign(campaign);
    data.broadcast();
    if (mounted && data.notifyBulkComplete) {
      showGlassSnack(
        context,
        'Bulk SMS ${campaign.status == CampaignStatus.completed ? "completed" : "completed with errors"}',
        icon: Icons.done_all_rounded,
      );
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        campaign.recipients == 0 ? 0.0 : campaign.sent / campaign.recipients;
    final done = campaign.sent >= campaign.recipients && campaign.recipients > 0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Sending Bulk SMS',
              style:
                  TextStyle(color: context.cTxt, fontWeight: FontWeight.w800))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: GlassCard(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(campaign.name,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: context.cTxt)),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 14,
                    backgroundColor:
                        context.isDark ? Colors.white.o(0.14) : Colors.black12,
                    color: context.cTxt),
              ),
              const SizedBox(height: 10),
              Text(
                  '${campaign.sent} / ${campaign.recipients}   (${(progress * 100).toStringAsFixed(0)}%)',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: context.cTxt)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                      child: _stat('Sent', campaign.sent, context.cAccent)),
                  Expanded(
                      child:
                          _stat('Delivered', campaign.delivered, kSuccessGreen)),
                  Expanded(child: _stat('Failed', campaign.failed, kFailRed)),
                  Expanded(
                      child: _stat('Pending', campaign.pending, kPendingAmber)),
                ],
              ),
              const SizedBox(height: 24),
              if (done)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: context.cAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: () => Navigator.pop(context),
                    child: Text('Done'),
                  ),
                )
              else
                Center(
                    child: Text(
                        'Sending${SmsPlatformBridge.nativeAvailable ? "" : " (simulated)"} — do not close the app',
                        style: TextStyle(
                            color: context.cSoft,
                            fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int value, Color color) => Column(children: [
        Text('$value',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label,
            style: TextStyle(fontSize: 11, color: context.cSoft)),
      ]);
}
