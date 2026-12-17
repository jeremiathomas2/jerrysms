import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';

class BlockedNumbersScreen extends StatefulWidget {
  const BlockedNumbersScreen({super.key});

  @override
  State<BlockedNumbersScreen> createState() => _BlockedNumbersScreenState();
}

class _BlockedNumbersScreenState extends State<BlockedNumbersScreen> {
  final AppData data = AppData.instance;

  void _showAddDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Block Number',
            style:
                TextStyle(color: context.cTxt, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration:
              const InputDecoration(hintText: '+255 7XX XXX XXX'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel')),
          TextButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                data.blockNumber(ctrl.text.trim());
              }
              Navigator.pop(dialogCtx);
            },
            child: Text('Block'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Blocked Numbers',
              style: TextStyle(
                  color: context.cTxt, fontWeight: FontWeight.w800))),
      floatingActionButton: GlassFab(
        onPressed: _showAddDialog,
        icon: Icons.block_rounded,
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          if (data.blockedNumbers.isEmpty) {
            return Center(
                child: Text('No blocked numbers',
                    style: TextStyle(color: context.cSoft)));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
            itemCount: data.blockedNumbers.length,
            itemBuilder: (context, index) {
              final n = data.blockedNumbers[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  child: Row(children: [
                    const Icon(Icons.block_rounded, color: kFailRed),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(n,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600))),
                    TextButton(
                      onPressed: () => data.unblockNumber(n),
                      child: const Text('Unblock'),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
