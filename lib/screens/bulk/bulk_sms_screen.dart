import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/campaign.dart';
import '../../models/sim_profile.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/section_label.dart';
import 'bulk_progress_screen.dart';
import 'campaign_history_screen.dart';

class _RecipientSummary {
  final int total, saved, unsaved, duplicatesRemoved, invalid;
  final Map<String, String> byNumber;
  _RecipientSummary({
    required this.total,
    required this.saved,
    required this.unsaved,
    required this.duplicatesRemoved,
    required this.invalid,
    required this.byNumber,
  });
}

class BulkSmsScreen extends StatefulWidget {
  final String? preselectedGroupId;
  const BulkSmsScreen({super.key, this.preselectedGroupId});

  @override
  State<BulkSmsScreen> createState() => _BulkSmsScreenState();
}

class _BulkSmsScreenState extends State<BulkSmsScreen> {
  final AppData data = AppData.instance;
  final Set<String> selectedGroupIds = {};
  final List<String> manualNumbers = [];
  final _msgCtrl = TextEditingController();
  final _manualCtrl = TextEditingController();
  SimProfile? sim;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedGroupId != null) {
      selectedGroupIds.add(widget.preselectedGroupId!);
    }
    sim = data.resolveDefaultSim();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  _RecipientSummary get summary {
    final Map<String, String> byNumber = {}; // normalized -> display name
    for (final gid in selectedGroupIds) {
      for (final g in data.groups) {
        if (g.id != gid) continue;
        for (final m in g.members) {
          byNumber[normalizePhone(m.phone)] = m.name;
        }
      }
    }
    int duplicatesFromManual = 0;
    int invalid = 0;
    for (final raw in manualNumbers) {
      final n = normalizePhone(raw);
      if (n.length < 9) {
        invalid++;
        continue;
      }
      if (byNumber.containsKey(n)) {
        duplicatesFromManual++;
      } else {
        byNumber[n] = raw;
      }
    }
    final savedCount = byNumber.keys
        .where((n) =>
            data.contacts.any((c) => normalizePhone(c.phone) == n))
        .length;
    return _RecipientSummary(
      total: byNumber.length,
      saved: savedCount,
      unsaved: byNumber.length - savedCount,
      duplicatesRemoved: duplicatesFromManual,
      invalid: invalid,
      byNumber: byNumber,
    );
  }

  void _addManual(String value) {
    final v = value.trim();
    if (v.isEmpty) return;
    setState(() {
      manualNumbers.add(v);
      _manualCtrl.clear();
    });
  }

  Widget _summaryRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(color: context.cSoft)),
          Text(v,
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: context.cTxt)),
        ]),
      );

  void _reviewRecipients(_RecipientSummary s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: GlassCard(
            radius: 24,
            opacity: 0.9,
            child: Builder(builder: (context) {
              final gids = selectedGroupIds.toList();
              final headerBuilders = <Widget Function()>[
                () => Text('Recipient Summary',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.cTxt,
                        fontSize: 16)),
                () => const SizedBox(height: 12),
                () => _summaryRow('Recipients', '${s.total}'),
                () => _summaryRow('Saved Contacts', '${s.saved}'),
                () => _summaryRow('Unsaved Numbers', '${s.unsaved}'),
                () => _summaryRow('Duplicates Removed', '${s.duplicatesRemoved}'),
                () => _summaryRow('Invalid Numbers', '${s.invalid}'),
                () => const SizedBox(height: 12),
                () => const Divider(),
              ];
              return ListView.builder(
                controller: scrollCtrl,
                itemCount: headerBuilders.length + gids.length,
                itemBuilder: (context, index) {
                  if (index < headerBuilders.length) {
                    return headerBuilders[index]();
                  }
                  final gid = gids[index - headerBuilders.length];
                  final g = data.groups.firstWhere((x) => x.id == gid);
                  return ExpansionTile(
                    title: Text(g.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.cTxt)),
                    children: g.members
                        .map((m) => ListTile(
                            dense: true,
                            title: Text(m.name),
                            subtitle: Text(m.phone)))
                        .toList(),
                  );
                },
              );
            }),
          ),
        ),
      ),
    );
  }

  void _attemptSend(_RecipientSummary s) {
    if (data.confirmBeforeBulk) {
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: context.cSurface.o(0.95),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Confirm Bulk Send',
              style: TextStyle(
                  color: context.cTxt, fontWeight: FontWeight.w800)),
          content: Text(
            'You are about to send this SMS to ${s.total} recipients.\n\n'
            'Estimated SMS segments: ${s.total * smsSegmentCount(_msgCtrl.text)}',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: context.cAccent,
                  foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(dialogCtx);
                _startCampaign(s);
              },
              child: Text('Confirm Send'),
            ),
          ],
        ),
      );
    } else {
      _startCampaign(s);
    }
  }

  Future<void> _startCampaign(_RecipientSummary s) async {
    final text = _msgCtrl.text.trim();
    final numbers = s.byNumber.keys.toList();
    final campaign = CampaignModel(
      id: 'cm${DateTime.now().microsecondsSinceEpoch}',
      name: text.length > 24 ? '${text.substring(0, 24)}.' : (text.isEmpty ? 'Bulk Campaign' : text),
      message: text,
      date: DateTime.now(),
      recipients: s.total,
      status: CampaignStatus.queued,
      pending: s.total,
      recipientsList: numbers,
    );
    await data.insertCampaign(campaign);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BulkProgressScreen(campaignId: campaign.id)),
    ).then((_) {
      _msgCtrl.clear();
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final segs = smsSegmentCount(_msgCtrl.text);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text('Bulk SMS',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: context.cTxt)),
        actions: [
          IconButton(
            icon: Icon(Icons.history_rounded, color: context.cTxt),
            tooltip: 'Campaign history',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CampaignHistoryScreen())),
          ),
        ],
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          final s = summary;
          final estimatedUnits = s.total * (segs == 0 ? 1 : segs);
          final itemBuilders = <Widget Function()>[
            () => GlassCard(
                  child: Row(
                    children: [
                      Icon(Icons.groups_2_rounded, color: context.cTxt),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Recipients: ${s.total}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: context.cTxt)),
                      ),
                    ],
                  ),
                ),
            () => const SectionLabel('Select Groups', icon: Icons.groups_rounded),
            () => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: data.groups.map((g) {
                    final sel = selectedGroupIds.contains(g.id);
                    return FilterChip(
                      selected: sel,
                      label: Text('${g.name} (${g.members.length})'),
                      selectedColor: context.cAccent,
                      labelStyle: TextStyle(
                          color: sel ? Colors.white : context.cAccent,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5),
                      backgroundColor: context.cSurface.o(0.6),
                      checkmarkColor: Colors.white,
                      onSelected: (v) => setState(() => v
                          ? selectedGroupIds.add(g.id)
                          : selectedGroupIds.remove(g.id)),
                    );
                  }).toList(),
                ),
            () => const SectionLabel('Additional Numbers',
                icon: Icons.dialpad_rounded),
            () => GlassCard(
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _manualCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                            hintText: '+255 7XX XXX XXX',
                            border: InputBorder.none,
                            isCollapsed: true),
                        onSubmitted: _addManual,
                      ),
                    ),
                    IconButton(
                        icon: Icon(Icons.add_circle_rounded,
                            color: context.cTxt),
                        onPressed: () => _addManual(_manualCtrl.text)),
                  ]),
                ),
            if (manualNumbers.isNotEmpty)
              () => Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: manualNumbers
                          .map((n) => Chip(
                                label: Text(n,
                                    style: TextStyle(
                                        fontSize: 12, color: context.cTxt)),
                                onDeleted: () => setState(
                                    () => manualNumbers.remove(n)),
                                backgroundColor: context.cSurface.o(0.7),
                              ))
                          .toList(),
                    ),
                  ),
            () => const SectionLabel('Message', icon: Icons.message_rounded),
            () => GlassCard(
                  child: TextField(
                    controller: _msgCtrl,
                    maxLines: 5,
                    minLines: 3,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        hintText: 'Type your bulk message.',
                        border: InputBorder.none),
                  ),
                ),
            () => const SizedBox(height: 6),
            () => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Characters: ${_msgCtrl.text.length}   SMS: $segs',
                        style:
                            TextStyle(fontSize: 12, color: context.cSoft)),
                    Text('Est. units: $estimatedUnits',
                        style: TextStyle(
                            fontSize: 12,
                            color: context.cTxt,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
            () => const SectionLabel('SIM', icon: Icons.sim_card_rounded),
            () => Row(
                  children: SmsPlatformBridge.availableSims.map((simOption) {
                    final sel = sim?.id == simOption.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: sel,
                        label: Text(
                            '${simOption.label} - ${simOption.carrierName}'),
                        selectedColor: context.cAccent,
                        labelStyle: TextStyle(
                            color: sel ? Colors.white : context.cAccent,
                            fontWeight: FontWeight.w600,
                            fontSize: 12),
                        backgroundColor: context.cSurface.o(0.6),
                        onSelected: (_) => setState(() => sim = simOption),
                      ),
                    );
                  }).toList(),
                ),
            () => const SizedBox(height: 20),
            () => OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: context.cAccent,
                      side: BorderSide(color: context.cTxt),
                      padding: const EdgeInsets.symmetric(vertical: 13)),
                  onPressed:
                      s.total == 0 ? null : () => _reviewRecipients(s),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Review Recipients'),
                ),
            () => const SizedBox(height: 10),
            () => SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: context.cAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14))),
                    onPressed: (s.total == 0 || _msgCtrl.text.trim().isEmpty)
                        ? null
                        : () => _attemptSend(s),
                    icon: const Icon(Icons.send_rounded),
                    label: Text('Send Bulk SMS  (${s.total})',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
          ];

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
            itemCount: itemBuilders.length,
            itemBuilder: (context, index) => itemBuilders[index](),
          );
        },
      ),
    );
  }
}
