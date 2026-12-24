import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/mascot_painter.dart';
import 'chat_room_screen.dart';

class ChatListScreen extends StatefulWidget {
  final ValueChanged<String>? onOpenThread;

  const ChatListScreen({super.key, this.onOpenThread});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _pollTimer;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted) return;
      AppStoreScope.of(context).refreshThreadsOnly();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openThread(BuildContext context, String id) {
    if (widget.onOpenThread != null) {
      widget.onOpenThread!(id);
    } else {
      Navigator.of(context).push(balayRoute(ChatRoomScreen(threadId: id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = store.threads.where((t) {
      if (_filter == 'bot' && t.kind != ChatKind.bot) return false;
      if (_filter == 'group' && t.kind != ChatKind.group) return false;
      if (_filter == 'direct' && t.kind != ChatKind.direct) return false;
      if (q.isNotEmpty) {
        final msgText = t.lastMessage?.text.toLowerCase() ?? '';
        if (!t.title.toLowerCase().contains(q) && !msgText.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.pearl,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('OBROLAN', style: AppText.display(size: 24)),
                        Text(
                          'Username kamu: @${store.userHandle}',
                          style: AppText.label(size: 12, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  SpringTap(
                    onTap: () => _showAddFriendSheet(context, store),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.divider),
                        boxShadow: AppShadows.softCard,
                      ),
                      child: const Icon(Icons.person_add_alt_1_rounded, color: AppColors.ink, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringTap(
                    onTap: () => _showCreateGroupSheet(context, store),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(color: AppColors.purple, shape: BoxShape.circle),
                      child: const Icon(Icons.group_add_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  fillColor: AppColors.canvas,
                  hintText: 'Cari obrolan atau grup...',
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.inkMuted),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bot + Real accepted friends strip
            SizedBox(
              height: 82,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: SpringTap(
                      onTap: () => _showAddFriendSheet(context, store),
                      child: Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: AppColors.canvas,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.divider, width: 1.5),
                            ),
                            child: const Icon(Icons.add_rounded, color: AppColors.purple, size: 26),
                          ),
                          const SizedBox(height: 5),
                          Text('Add', style: AppText.label(size: 11, color: AppColors.ink)),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: SpringTap(
                      onTap: () => _openThread(context, store.botThread.id),
                      child: Column(
                        children: [
                          CoachAvatar(coach: store.activeCoachId, size: 52),
                          const SizedBox(height: 5),
                          Text('@balay', style: AppText.label(size: 11, weight: FontWeight.w800, color: AppColors.purple)),
                        ],
                      ),
                    ),
                  ),
                  ...store.friends.map((f) => Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: SpringTap(
                          onTap: () {
                            final existing = store.threads.where(
                              (t) => t.kind == ChatKind.direct && t.memberIds.contains(f.id),
                            );
                            if (existing.isNotEmpty) {
                              _openThread(context, existing.first.id);
                            }
                          },
                          child: Column(
                            children: [
                              FriendAvatar(initials: f.initials, color: f.avatarColor, size: 52, online: f.online),
                              const SizedBox(height: 5),
                              SizedBox(
                                width: 58,
                                child: Text(
                                  f.name.split(' ').first,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.label(size: 11, color: AppColors.ink),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),

            // Incoming Friend Requests
            if (store.friendRequests.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Column(
                  children: store.friendRequests
                      .map((req) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                            decoration: BoxDecoration(
                              color: AppColors.purpleSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                FriendAvatar(
                                  initials: req.displayName.isNotEmpty
                                      ? req.displayName.substring(0, req.displayName.length.clamp(1, 2))
                                      : '?',
                                  color: req.avatarColor,
                                  size: 40,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(req.displayName, style: AppText.body(size: 13.5, weight: FontWeight.w800)),
                                      Text('@${req.username} mau berteman', style: AppText.label(size: 11, color: AppColors.purple)),
                                    ],
                                  ),
                                ),
                                IconButton.filledTonal(
                                  onPressed: () => store.respondFriendRequest(req.requestId, false),
                                  style: IconButton.styleFrom(backgroundColor: Colors.white, minimumSize: const Size(34, 34)),
                                  icon: const Icon(Icons.close_rounded, size: 17, color: AppColors.inkMuted),
                                ),
                                const SizedBox(width: 4),
                                IconButton.filled(
                                  onPressed: () async {
                                    final tid = await store.respondFriendRequest(req.requestId, true);
                                    if (tid != null && context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Resmi berteman dengan ${req.displayName}!')),
                                      );
                                    }
                                  },
                                  style: IconButton.styleFrom(backgroundColor: AppColors.purple, minimumSize: const Size(34, 34)),
                                  icon: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),

            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _ChatFilterPill(label: 'Semua', active: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
                  _ChatFilterPill(label: '@balay', active: _filter == 'bot', onTap: () => setState(() => _filter = 'bot')),
                  _ChatFilterPill(label: 'Grup', active: _filter == 'group', onTap: () => setState(() => _filter = 'group')),
                  _ChatFilterPill(label: 'Teman', active: _filter == 'direct', onTap: () => setState(() => _filter = 'direct')),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: RefreshIndicator(
                color: AppColors.purple,
                onRefresh: () => store.refreshThreadsOnly(),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  itemCount: filtered.length + (store.friends.isEmpty ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (ctx, i) {
                    if (i == filtered.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: ShareTheVibeCard(
                          title: 'Share the vibe',
                          subtitle: 'Teman yang belum daftar Balay belum bisa di-add. Ajak mereka daftar dulu yuk!',
                          buttonLabel: '+ Cari / Undang Teman',
                          onPressed: () => _showAddFriendSheet(context, store),
                        ),
                      );
                    }

                    final t = filtered[i];
                    final last = t.lastMessage;
                    final isBot = t.kind == ChatKind.bot;
                    final isGroup = t.kind == ChatKind.group;

                    return StaggeredEntrance(
                      index: i,
                      child: SpringTap(
                        onTap: () => _openThread(context, t.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isBot ? AppColors.purpleSoft : AppColors.canvas,
                            borderRadius: BorderRadius.circular(22),
                            border: isBot ? null : Border.all(color: AppColors.divider),
                            boxShadow: isBot ? null : AppShadows.softCard,
                          ),
                          child: Row(
                            children: [
                              if (isBot)
                                CoachAvatar(coach: store.activeCoachId, size: 50)
                              else if (isGroup)
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: t.accentColor.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.groups_rounded, color: t.accentColor, size: 26),
                                )
                              else
                                FriendAvatar(
                                  initials: _initialsOf(t.title),
                                  color: t.accentColor,
                                  size: 50,
                                  online: t.subtitle.startsWith('Online'),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            t.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.body(size: 15, weight: FontWeight.w800),
                                          ),
                                        ),
                                        if (isBot || (isGroup && t.hasBot)) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.purple.withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              isBot ? 'BOT' : '@balay',
                                              style: AppText.label(size: 9, weight: FontWeight.w800, color: AppColors.purple),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      last == null
                                          ? t.subtitle
                                          : isGroup && last.senderId != 'me'
                                              ? '${last.senderName}: ${last.text}'
                                              : last.text,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body(
                                        size: 12.5,
                                        weight: t.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500,
                                        color: t.unreadCount > 0 ? AppColors.ink : AppColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    last != null ? formatHm(last.sentAt) : '',
                                    style: AppText.label(
                                      size: 11,
                                      color: t.unreadCount > 0 ? AppColors.purple : AppColors.inkLight,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  if (t.unreadCount > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(color: AppColors.purple, borderRadius: BorderRadius.circular(999)),
                                      child: Text('${t.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                    )
                                  else if (t.pinned)
                                    const Icon(Icons.push_pin_rounded, size: 15, color: AppColors.inkLight),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name.substring(0, name.length.clamp(1, 2)).toUpperCase() : '?';
  }

  void _showAddFriendSheet(BuildContext context, AppStore store) {
    final searchCtrl = TextEditingController();
    List<OnlineUserCandidate> results = [];
    bool searching = false;
    bool searchedOnce = false;
    String? errorMsg;

    showMascotSheet(
      context: context,
      coach: store.activeCoachId,
      pose: MascotPose.wave,
      title: 'CARI TEMAN',
      subtitle: 'Hanya akun yang sudah daftar Balay yang bisa di-add',
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> runSearch() async {
            final q = searchCtrl.text.trim().replaceAll('@', '');
            if (q.length < 2) {
              setModalState(() {
                errorMsg = 'Ketik minimal 2 huruf @username temanmu.';
                results = [];
                searchedOnce = false;
              });
              return;
            }
            setModalState(() {
              searching = true;
              errorMsg = null;
            });
            try {
              final list = await store.searchOnlineUsers(q);
              setModalState(() {
                results = list;
                searchedOnce = true;
              });
            } catch (e) {
              setModalState(() => errorMsg = e.toString());
            }
            setModalState(() => searching = false);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: searchCtrl,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => runSearch(),
                decoration: InputDecoration(
                  fillColor: AppColors.canvas,
                  hintText: 'Ketik @username teman...',
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                  suffixIcon: IconButton(
                    onPressed: runSearch,
                    icon: const Icon(Icons.search_rounded, color: AppColors.purple),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (errorMsg != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(errorMsg!, style: AppText.label(size: 12, color: AppColors.danger)),
                ),
              if (searching)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(color: AppColors.purple),
                  ),
                )
              else if (searchedOnce && results.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      const FluffyCloudMascot(color: AppColors.softGray, size: 70, waving: false, happyClosed: false),
                      const SizedBox(height: 6),
                      Text(
                        '@${searchCtrl.text.trim().replaceAll('@', '')} belum terdaftar',
                        style: AppText.body(size: 14, weight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pastikan temanmu sudah membuat akun di Balay, lalu cari ulang username-nya.',
                        textAlign: TextAlign.center,
                        style: AppText.label(size: 12, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                )
              else if (!searchedOnce)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.purpleSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Username kamu: @${store.userHandle}\nBagikan ke temanmu supaya mereka bisa cari & add kamu!',
                    textAlign: TextAlign.center,
                    style: AppText.label(size: 12, color: AppColors.purple),
                  ),
                )
              else
                ...results.map((u) => Container(
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        children: [
                          FriendAvatar(initials: u.initials, color: u.avatarColor, size: 42, online: u.online),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(u.displayName, style: AppText.body(size: 14, weight: FontWeight.w800)),
                                Text('@${u.username}', style: AppText.label(size: 11.5, color: AppColors.inkMuted)),
                              ],
                            ),
                          ),
                          if (u.relation == 'accepted')
                            const StatPill(text: 'Teman', bg: AppColors.mintSoft, fg: AppColors.mintDeep)
                          else if (u.relation == 'pending_out')
                            const StatPill(text: 'Menunggu', bg: AppColors.softGray, fg: AppColors.inkMuted)
                          else
                            ElevatedButton(
                              onPressed: () async {
                                try {
                                  final st = await store.sendFriendRequest(targetUserId: u.id);
                                  setModalState(() {
                                    results = results
                                        .map((x) => x.id == u.id
                                            ? OnlineUserCandidate(
                                                id: x.id,
                                                username: x.username,
                                                displayName: x.displayName,
                                                statusText: x.statusText,
                                                avatarColor: x.avatarColor,
                                                online: x.online,
                                                relation: st == 'accepted' ? 'accepted' : 'pending_out',
                                              )
                                            : x)
                                        .toList();
                                  });
                                } catch (e) {
                                  setModalState(() => errorMsg = e.toString());
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.ink,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                u.relation == 'pending_in' ? 'Terima' : 'Add',
                                style: AppText.label(size: 12, weight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                    )),
              const SizedBox(height: 14),
              GradientPillButton(
                label: 'Undang via WhatsApp',
                icon: Icons.share_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF25D366), Color(0xFF16A34A)]),
                onTap: () async {
                  await store.openWhatsApp(
                    message:
                        'Yuk daftar Balay & add usernameku: @${store.userHandle}\nhttps://humble-lavenderblush-eagle-95.hostingersite.com',
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showCreateGroupSheet(BuildContext context, AppStore store) {
    final nameCtrl = TextEditingController();
    final selected = <String>{};
    var includeBot = store.groupBotAutoJoin;
    var color = AppColors.purple;
    const palette = [AppColors.purple, AppColors.greenBean, AppColors.pinkHot, AppColors.orange];

    showMascotSheet(
      context: context,
      coach: store.activeCoachId,
      pose: MascotPose.happy,
      title: 'BUAT GRUP BARU',
      subtitle: 'Hanya teman yang sudah diterima yang bisa masuk grup',
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                fillColor: AppColors.canvas,
                hintText: 'Nama grup (mis. Lari Sore)',
                prefixIcon: Icon(Icons.groups_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Warna: ', style: AppText.label(size: 12, color: AppColors.ink)),
                const SizedBox(width: 8),
                ...palette.map((c) => GestureDetector(
                      onTap: () => setModalState(() => color = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(color: color == c ? AppColors.ink : Colors.transparent, width: 2.5),
                        ),
                      ),
                    )),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Sertakan asisten @balay', style: AppText.body(weight: FontWeight.w800)),
              value: includeBot,
              activeThumbColor: AppColors.purple,
              onChanged: (v) => setModalState(() => includeBot = v),
            ),
            const SizedBox(height: 6),
            Text('Pilih teman (${selected.length})', style: AppText.body(weight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (store.friends.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Kamu belum punya teman yang diterima. Add teman dulu di tombol Cari Teman!',
                  style: AppText.label(size: 12, color: AppColors.inkMuted),
                ),
              )
            else
              ...store.friends.map((f) {
                final picked = selected.contains(f.id);
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: picked,
                  activeColor: AppColors.purple,
                  secondary: FriendAvatar(initials: f.initials, color: f.avatarColor, size: 38),
                  title: Text(f.name, style: AppText.body(size: 14, weight: FontWeight.w700)),
                  subtitle: Text('@${f.handle}', style: AppText.label(size: 11)),
                  onChanged: (v) => setModalState(() {
                    if (v == true) {
                      selected.add(f.id);
                    } else {
                      selected.remove(f.id);
                    }
                  }),
                );
              }),
            const SizedBox(height: 12),
            GradientPillButton(
              label: 'Buat Grup',
              onTap: () async {
                final title = nameCtrl.text.trim();
                if (title.isEmpty) return;
                final grp = await store.createGroup(
                  name: title,
                  memberIds: selected.toList(),
                  includeBot: includeBot,
                  accentColor: color,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) _openThread(context, grp.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatFilterPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ChatFilterPill({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: SpringTap(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.ink : AppColors.canvas,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? AppColors.ink : AppColors.divider),
          ),
          child: Text(
            label,
            style: AppText.label(
              size: 12,
              weight: FontWeight.w800,
              color: active ? Colors.white : AppColors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
