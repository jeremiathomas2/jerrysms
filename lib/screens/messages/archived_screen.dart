import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';

class ArchivedScreen extends StatefulWidget {
  const ArchivedScreen({super.key});

  @override
  State<ArchivedScreen> createState() => _ArchivedScreenState();
}

class _ArchivedScreenState extends State<ArchivedScreen> {
  final AppData data = AppData.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Archived',
              style: TextStyle(
                  color: context.cTxt, fontWeight: FontWeight.w800))),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          final list = data.conversations
              .where((c) => c.archived && !c.blocked)
              .toList();
          if (list.isEmpty) {
            return Center(
                child: Text('No archived conversations',
                    style: TextStyle(color: context.cSoft)));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final c = list[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  child: Row(children: [
                    avatarFor(data.conversationTitle(c), c.avatarColor,
                        saved: data.conversationIsSaved(c)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(data.conversationTitle(c),
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: context.cTxt))),
                    TextButton(
                      onPressed: () {
                        c.archived = false;
                        data
                            .persistConversation(c)
                            .then((_) => data.broadcast());
                      },
                      child: const Text('Unarchive'),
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
