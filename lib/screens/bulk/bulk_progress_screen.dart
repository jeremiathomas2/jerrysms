import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/adaptive.dart';

import '../../models/campaign.dart';
import '../../models/message.dart';
import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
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
  bool _completionHapticFired = false;

  @override
  void initState() {
    super.initState();
    final matches = data.campaigns.where((c) => c.id == widget.campaignId).toList();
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
    if (mounted && !_completionHapticFired) {
      _completionHapticFired = true;
      if (!AppMotion.reduceMotion(context)) {
        HapticFeedback.mediumImpact();
      }
    }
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
    final progress = campaign.recipients == 0 ? 0.0 : campaign.sent / campaign.recipients;
    final done = campaign.sent >= campaign.recipients && campaign.recipients > 0;
    final reduceMotion = AppMotion.reduceMotion(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Sending Bulk SMS',
              style: TextStyle(color: context.cTxt, fontWeight: FontWeight.w800))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: GlassCard(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(campaign.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: context.cTxt)),
                  ),
                  AnimatedSwitcher(
                    duration: reduceMotion ? Duration.zero : AppMotion.standard,
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: anim,
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: done
                        ? Icon(Icons.check_circle_rounded,
                            key: const ValueKey('done'),
                            color: campaign.failed == 0 ? kSuccessGreen : kPendingAmber,
                            size: 28)
                        : const SizedBox(key: ValueKey('progress'), width: 28, height: 28),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress),
                  duration: reduceMotion ? Duration.zero : AppMotion.standard,
                  curve: AppMotion.enter,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 14,
                    backgroundColor: context.isDark ? Colors.white.o(0.14) : Colors.black12,
                    color: context.cTxt,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${campaign.sent} / ${campaign.recipients}   (${(progress * 100).toStringAsFixed(0)}%)',
                style: TextStyle(fontWeight: FontWeight.w700, color: context.cTxt),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: _AnimatedStat(label: 'Sent', value: campaign.sent, color: context.cAccent)),
                  Expanded(child: _AnimatedStat(label: 'Delivered', value: campaign.delivered, color: kSuccessGreen)),
                  Expanded(child: _AnimatedStat(label: 'Failed', value: campaign.failed, color: kFailRed)),
                  Expanded(child: _AnimatedStat(label: 'Pending', value: campaign.pending, color: kPendingAmber)),
                ],
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: reduceMotion ? Duration.zero : AppMotion.standard,
                child: done
                    ? SizedBox(
                        key: const ValueKey('done-btn'),
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: context.cAccent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Done'),
                        ),
                      )
                    : Center(
                        key: const ValueKey('sending'),
                        child: Text(
                          'Sending${SmsPlatformBridge.nativeAvailable ? "" : " (simulated)"} - do not close the app',
                          style: TextStyle(color: context.cSoft, fontSize: 12),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedStat extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _AnimatedStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: reduceMotion ? Duration.zero : AppMotion.standard,
        curve: AppMotion.enter,
        builder: (context, v, _) => Text(
          v.round().toString(),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
        ),
      ),
      Text(label, style: TextStyle(fontSize: 11, color: context.cSoft)),
    ]);
  }
}
