import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/group.dart';
import '../../services/app_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final AppData data = AppData.instance;
  String query = '';

  @override
  void initState() {
    super.initState();
    // Keep the contact picker (for adding members) in sync with the device.
    data.syncDeviceContacts();
  }

  void _createGroup() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: GlassSheet(title: 'Create Group', children: [
          TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Group name')),
          const SizedBox(height: 10),
          TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                  labelText: 'Description (optional)')),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: kAccentDarkBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  showGlassSnack(context, 'Please enter a group name',
                      icon: Icons.error_outline_rounded);
                  return;
                }
                final now = DateTime.now();
                final g = GroupModel(
                  id: 'g${now.microsecondsSinceEpoch}',
                  name: name,
                  description: descCtrl.text.trim(),
                  createdAt: now,
                  updatedAt: now,
                );
                data.upsertGroup(g);
                Navigator.pop(sheetCtx);
                showGlassSnack(context, 'Group "$name" created');
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => GroupDetailScreen(groupId: g.id)));
              },
              child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Create Group')),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        final list = data.groups
            .where((g) => g.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
              title: Text('Groups',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: context.cTxt))),
          floatingActionButton: GlassFab(
            onPressed: _createGroup,
            icon: Icons.add_rounded,
            label: 'New Group',
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              GlassSearchField(
                  hint: 'Search groups…',
                  onChanged: (v) => setState(() => query = v)),
              const SectionLabel('Your Groups', icon: Icons.groups_rounded),
              ...list.map((g) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () async {
                        await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    GroupDetailScreen(groupId: g.id)));
                        setState(() {});
                      },
                      child: Row(children: [
                        CircleAvatar(
                            radius: 24,
                            backgroundColor: kAccentDarkBlue.o(0.14),
                            child: Icon(Icons.groups_rounded,
                                color: context.cTxt)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g.name,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15.5,
                                      color: context.cTxt)),
                              const SizedBox(height: 2),
                              Text(g.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12, color: context.cSoft)),
                              const SizedBox(height: 4),
                              Text('${g.members.length} members',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: kAccentDarkBlueSoft,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded,
                            color: context.cFaint),
                      ]),
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }
}
