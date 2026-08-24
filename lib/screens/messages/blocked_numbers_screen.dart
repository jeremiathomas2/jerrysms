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
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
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
          body: data.blockedNumbers.isEmpty
              ? Center(
                  child: Text('No blocked numbers',
                      style:
                          TextStyle(color: context.cSoft)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  children: data.blockedNumbers
                      .map((n) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GlassCard(
                              child: Row(children: [
                                Icon(Icons.block_rounded,
                                    color: kFailRed),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Text(n,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600))),
                                TextButton(
                                  onPressed: () => data.unblockNumber(n),
                                  child: Text('Unblock'),
                                ),
                              ]),
                            ),
                          ))
                      .toList()),
        );
      },
    );
  }
}
