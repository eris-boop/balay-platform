import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_models.dart';
import '../services/chat_attachment_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/mascot_painter.dart';
import 'call_screen.dart';

class ChatRoomScreen extends StatefulWidget {
  final String threadId;

  const ChatRoomScreen({super.key, required this.threadId});

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _pollTimer;
  String? _replyPreview;
  bool _showMentionMenu = false;
  bool _uploading = false;
  int _lastMsgCount = 0;

  Future<void> _pickAndSend(AppStore store, String kind) async {
    if (_uploading) return;
    setState(() => _uploading = true);
    final res = await ChatAttachmentService.pickAndUpload(
      kind: kind,
      token: store.api.token ?? '',
    );
    if (!mounted) return;
    setState(() => _uploading = false);
    if (res.cancelled) return;
    if (res.error != null || res.attachment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error ?? 'Gagal mengunggah lampiran.')),
      );
      return;
    }
    final a = res.attachment!;
    final isImg = a.kind == 'image';
    store.sendMessage(
      widget.threadId,
      isImg ? 'Mengirim foto' : 'Mengirim file: ${a.name}',
      replyPreview: _replyPreview,
      customCard: ChatActionCard(
        kind: MessageCardKind.attachment,
        title: a.name,
        subtitle: isImg ? 'Foto • Balay' : 'File ${a.ext.toUpperCase()}',
        attachmentUrl: a.url,
        attachmentName: a.name,
        attachmentMime: a.mime,
        attachmentSizeBytes: a.sizeBytes,
        attachmentKind: a.kind,
      ),
    );
    setState(() => _replyPreview = null);
    _scrollToBottom();
  }

  @override
  void initState() {
    super.initState();
    _inputCtrl.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = AppStoreScope.of(context);
      store.markThreadRead(widget.threadId);
      if (store.isOnlineCloud && widget.threadId != 't_bot') {
        _pollTimer = Timer.periodic(const Duration(milliseconds: 2400), (_) {
          if (mounted) store.pollThreadMessages(widget.threadId);
        });
      }
    });
  }

  void _onTextChanged() {
    final text = _inputCtrl.text;
    final show = text.endsWith('@') ||
        RegExp(r'@[a-zA-Z0-9._]{0,10}$').hasMatch(text);
    if (show != _showMentionMenu) {
      setState(() => _showMentionMenu = show);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _inputCtrl.removeListener(_onTextChanged);
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _insertMention(String handle) {
    final text = _inputCtrl.text;
    final replaced = text.replaceFirst(RegExp(r'@[a-zA-Z0-9._]*$'), '@$handle ');
    final next = replaced == text ? '$text@$handle ' : replaced;
    _inputCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() => _showMentionMenu = false);
  }

  void _send(AppStore store, [String? preset]) {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    final reply = _replyPreview;
    if (preset == null) _inputCtrl.clear();
    setState(() {
      _replyPreview = null;
      _showMentionMenu = false;
    });
    store.sendMessage(widget.threadId, text, replyPreview: reply);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final coach = store.activeCoach;
    final thread = store.threadById(widget.threadId);
    if (thread == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Obrolan tidak ditemukan.')),
      );
    }

    if (thread.messages.length != _lastMsgCount) {
      _lastMsgCount = thread.messages.length;
      _scrollToBottom();
    }

    final isBot = thread.kind == ChatKind.bot;
    final isGroup = thread.kind == ChatKind.group;
    final isTyping = store.typingThreadIds.contains(thread.id);
    final directFriend = (!isBot && !isGroup && thread.memberIds.isNotEmpty)
        ? store.friendById(thread.memberIds.first)
        : null;

    final quickChips = isBot
        ? <String>[
            'aku sudah makan nasi goreng',
            'catat jam 16:30 beli buah',
            'jadwal makan hari ini',
            'rekap hari ini',
            'lari 17:30 4 km',
          ]
        : isGroup
            ? <String>[
                '@balay rekap hari ini',
                '@balay ajak lari 17:00 5 km',
                '@balay catat bawa minum',
              ]
            : <String>[
                '@balay rekap hari ini',
                'Ayo lari sore!',
                '@balay sudah makan siang',
              ];

    final mentionCandidates = <_MentionItem>[
      if (thread.hasBot || isBot)
        _MentionItem(
          handle: 'balay',
          label: '${coach.name} (Asisten)',
          isBot: true,
        ),
      if (isGroup)
        ...thread.memberIds
            .map((id) => store.friendById(id))
            .whereType<Friend>()
            .map((f) => _MentionItem(handle: f.handle, label: f.name)),
    ];

    return Scaffold(
      backgroundColor: AppColors.chatBg,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
        ),
        title: Row(
          children: [
            if (isBot)
              CoachAvatar(coach: store.activeCoachId, size: 40)
            else if (isGroup)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: thread.accentColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.groups_rounded, color: thread.accentColor, size: 22),
              )
            else
              FriendAvatar(
                initials: directFriend?.initials ?? '?',
                color: thread.accentColor,
                size: 40,
                online: true,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: 15, weight: FontWeight.w800),
                  ),
                  Text(
                    isTyping
                        ? (isBot || thread.hasBot ? 'mengetik...' : 'membalas...')
                        : thread.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label(
                      size: 11,
                      color: isTyping ? AppColors.purple : AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isGroup)
            IconButton(
              onPressed: () => store.toggleGroupBot(thread.id),
              tooltip: thread.hasBot ? 'Nonaktifkan bot di grup' : 'Aktifkan bot di grup',
              icon: Icon(
                Icons.smart_toy_rounded,
                color: thread.hasBot ? AppColors.purple : AppColors.inkLight,
              ),
            ),
          if (!isBot && !isGroup && directFriend != null)
            IconButton(
              onPressed: () async {
                final calleeId = int.tryParse(directFriend.id) ?? 0;
                if (calleeId <= 0) return;
                try {
                  final res = await store.api.post('calls/start', {
                    'calleeId': calleeId,
                    'threadId': int.tryParse(thread.id) ?? 0,
                  });
                  final call = res['call'] as Map<String, dynamic>?;
                  final callId = (call?['id'] as num?)?.toInt() ?? 0;
                  if (callId > 0 && context.mounted) {
                    Navigator.of(context).push(
                      balayRoute(
                        CallScreen(
                          callId: callId,
                          peerName: directFriend.name,
                          peerHandle: directFriend.handle,
                          peerColor: directFriend.avatarColor,
                          peerPhone: directFriend.phone,
                          isIncoming: false,
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal memulai panggilan: $e')),
                    );
                  }
                }
              },
              tooltip: 'Telepon ${directFriend.name}',
              icon: const Icon(Icons.call_rounded, color: AppColors.purple),
            ),
          if (!isBot)
            IconButton(
              onPressed: () async {
                final ok = await store.openWhatsApp(
                  phone: directFriend?.phone,
                  message: isGroup
                      ? 'Yuk gabung grup "${thread.title}" di Balay!\n${store.buildDailyShareSummary()}'
                      : 'Halo ${thread.title}! Aku kirim dari Balay',
                );
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('WhatsApp tidak ditemukan di perangkat ini.')),
                  );
                }
              },
              tooltip: 'Lanjut di WhatsApp',
              icon: const Icon(Icons.open_in_new_rounded, color: AppColors.waGreen, size: 20),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Date pill
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              itemCount: thread.messages.length + 1 + (isTyping ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (i == 0) {
                  return Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: AppShadows.softCard,
                      ),
                      child: Text(
                        isBot
                            ? 'Hari ini • Asisten @balay siap bantu'
                            : 'Hari ini • Tag @balay kapan aja',
                        style: AppText.label(size: 11, color: AppColors.inkMuted),
                      ),
                    ),
                  );
                }
                if (isTyping && i == thread.messages.length + 1) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.bubbleBot,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CoachAvatar(coach: store.activeCoachId, size: 22, showBorder: false),
                          const SizedBox(width: 8),
                          const TypingDots(color: AppColors.purple, size: 6.5),
                        ],
                      ),
                    ),
                  );
                }

                final msg = thread.messages[i - 1];
                return _MessageBubble(
                  msg: msg,
                  isGroup: isGroup,
                  coachId: store.activeCoachId,
                  store: store,
                  threadId: thread.id,
                  onReply: () => setState(() => _replyPreview = msg.text),
                  onReact: (emoji) => store.reactToMessage(thread.id, msg.id, emoji),
                );
              },
            ),
          ),

          // @mention autocomplete popup
          if (_showMentionMenu && mentionCandidates.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: AppColors.canvas,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: mentionCandidates.map((m) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: m.isBot
                            ? CoachAvatar(coach: store.activeCoachId, size: 22, showBorder: false)
                            : const Icon(Icons.person_rounded, size: 16),
                        backgroundColor: m.isBot ? AppColors.purpleSoft : AppColors.softGray,
                        shape: const StadiumBorder(side: BorderSide.none),
                        label: Text(
                          '@${m.handle}',
                          style: AppText.label(
                            size: 12,
                            weight: FontWeight.w800,
                            color: m.isBot ? AppColors.purple : AppColors.ink,
                          ),
                        ),
                        onPressed: () => _insertMention(m.handle),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

          // Quick command chips strip
          Container(
            height: 44,
            color: AppColors.chatBg,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: quickChips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (ctx, i) {
                final chip = quickChips[i];
                return GestureDetector(
                  onTap: () => _send(store, chip),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Center(
                      child: Text(
                        chip,
                        style: AppText.label(
                          size: 11,
                          weight: FontWeight.w700,
                          color: chip.startsWith('@') ? AppColors.purple : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Reply preview bar
          if (_replyPreview != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
              color: AppColors.canvas,
              child: Row(
                children: [
                  Container(width: 3, height: 28, color: AppColors.purple),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _replyPreview!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label(size: 12, color: AppColors.inkMuted),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _replyPreview = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),

          if (_uploading)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.purpleSoft,
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.purple),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Mengunggah lampiran (maks 10 MB)...',
                    style: AppText.label(size: 11.5, weight: FontWeight.w800, color: AppColors.purple),
                  ),
                ],
              ),
            ),

          // Composer bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 8, 10, 10),
              color: AppColors.canvas,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _showShareActivitySheet(context, store),
                    icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.purple, size: 25),
                    tooltip: 'Kirim Rekap / Foto / File',
                  ),
                  if (!isBot)
                    IconButton(
                      onPressed: _uploading ? null : () => _pickAndSend(store, 'image'),
                      icon: const Icon(Icons.photo_library_outlined, color: AppColors.inkMuted, size: 22),
                      tooltip: 'Kirim Foto (maks 10 MB)',
                    ),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(store),
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: isBot
                            ? 'Tulis atau catat aktivitas...'
                            : 'Ketik pesan atau @${coach.handle}...',
                        fillColor: AppColors.softGray,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppColors.purple, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _send(store),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: AppColors.purple,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showShareActivitySheet(BuildContext context, AppStore store) {
    final coach = store.activeCoach;
    final nr = store.nextRun;
    showMascotSheet(
      context: context,
      coach: store.activeCoachId,
      title: 'KIRIM LAMPIRAN & AKTIVITAS',
      subtitle: 'Foto, file maks 10 MB, atau bagikan progres',
      child: Column(
        children: [
          if (!widget.threadId.startsWith('t_bot')) ...[
            _ShareOption(
              color: AppColors.purpleSoft,
              icon: Icons.photo_library_rounded,
              title: 'Kirim Foto dari Galeri',
              subtitle: 'JPG / PNG / WebP / GIF • Maks 10 MB',
              onTap: () {
                Navigator.of(context).pop();
                _pickAndSend(store, 'image');
              },
            ),
            const SizedBox(height: 10),
            _ShareOption(
              color: AppColors.amberSoft,
              icon: Icons.attach_file_rounded,
              title: 'Kirim File / Dokumen',
              subtitle: 'PDF, Word, Excel, ZIP, Audio, MP4 • Maks 10 MB',
              onTap: () {
                Navigator.of(context).pop();
                _pickAndSend(store, 'file');
              },
            ),
            const SizedBox(height: 10),
          ],
          _ShareOption(
            color: AppColors.mint,
            icon: Icons.bar_chart_rounded,
            title: 'Bagikan Rekap Hari Ini',
            subtitle: 'Makan ${store.todayMeals.length}/${store.mealTarget}x • Catatan ${store.completedNotesCount}/${store.notes.length}',
            onTap: () {
              Navigator.of(context).pop();
              store.sendMessage(
                widget.threadId,
                'Ini rekap aktivitasku hari ini!',
                customCard: ChatActionCard(
                  kind: MessageCardKind.summary,
                  title: 'REKAP ${store.userName.split(' ').first}',
                  subtitle: 'Dibagikan dari Balay',
                  badge: 'LV ${store.level}',
                  lines: [
                    '🍽️ Makan: ${store.todayMeals.length}/${store.mealTarget} kali (${store.todayCalories} kkal)',
                    '💧 Air: ${store.waterGlasses}/${store.waterTarget} gelas',
                    '📝 Catatan selesai: ${store.completedNotesCount}/${store.notes.length}',
                    if (nr != null) '🏃 Lari: ${nr.dayLabel} ${nr.timeLabel} (${nr.targetKm} km)',
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _ShareOption(
            color: AppColors.lime,
            icon: Icons.directions_run_rounded,
            title: 'Tag @${coach.handle} Ajak Lari',
            subtitle: 'Buat polling RSVP lari otomatis di obrolan',
            onTap: () {
              Navigator.of(context).pop();
              _send(store, '@${coach.handle} ajak lari 17:00 4 km');
            },
          ),
          const SizedBox(height: 10),
          _ShareOption(
            color: AppColors.sky,
            icon: Icons.restaurant_rounded,
            title: 'Catat Makan Cepat via Bot',
            subtitle: 'Ketik menu makan di kolom pesan',
            onTap: () {
              Navigator.of(context).pop();
              _inputCtrl.text = '@${coach.handle} aku sudah makan ';
              _inputCtrl.selection = TextSelection.collapsed(offset: _inputCtrl.text.length);
            },
          ),
        ],
      ),
    );
  }
}

class _MentionItem {
  final String handle;
  final String label;
  final bool isBot;

  const _MentionItem({required this.handle, required this.label, this.isBot = false});
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage msg;
  final bool isGroup;
  final CoachId coachId;
  final AppStore store;
  final String threadId;
  final VoidCallback onReply;
  final ValueChanged<String> onReact;

  const _MessageBubble({
    required this.msg,
    required this.isGroup,
    required this.coachId,
    required this.store,
    required this.threadId,
    required this.onReply,
    required this.onReact,
  });

  @override
  Widget build(BuildContext context) {
    final isMe = msg.senderId == 'me';
    final bg = isMe
        ? AppColors.bubbleMe
        : msg.isBot
            ? AppColors.bubbleBot
            : AppColors.bubbleOther;
    final fg = isMe ? Colors.white : AppColors.ink;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showReactionPicker(context),
        child: Container(
          margin: const EdgeInsets.only(bottom: 9),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.80,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isMe ? 20 : 6),
                    bottomRight: Radius.circular(isMe ? 6 : 20),
                  ),
                  border: msg.isBot
                      ? Border.all(color: AppColors.purple.withValues(alpha: 0.22), width: 1.2)
                      : null,
                  boxShadow: isMe ? null : AppShadows.softCard,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMe && (isGroup || msg.isBot)) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (msg.isBot) ...[
                            CoachAvatar(coach: coachId, size: 18, showBorder: false),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            msg.isBot ? '${msg.senderName} • Bot' : msg.senderName,
                            style: AppText.label(
                              size: 11,
                              weight: FontWeight.w800,
                              color: msg.isBot ? AppColors.purple : AppColors.mintDeep,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (msg.replyPreview != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isMe
                              ? Colors.white.withValues(alpha: 0.16)
                              : AppColors.softGray,
                          borderRadius: BorderRadius.circular(10),
                          border: Border(
                            left: BorderSide(
                              color: isMe ? Colors.white : AppColors.purple,
                              width: 3,
                            ),
                          ),
                        ),
                        child: Text(
                          msg.replyPreview!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label(
                            size: 11,
                            color: isMe ? Colors.white.withValues(alpha: 0.9) : AppColors.inkMuted,
                          ),
                        ),
                      ),
                    Text(
                      msg.text,
                      style: AppText.body(
                        size: 13.5,
                        color: fg,
                        weight: FontWeight.w500,
                      ),
                    ),
                    if (msg.card != null && msg.card!.kind != MessageCardKind.none) ...[
                      const SizedBox(height: 8),
                      _InlineActionCard(
                        card: msg.card!,
                        store: store,
                        threadId: threadId,
                        messageId: msg.id,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatHm(msg.sentAt),
                          style: AppText.label(
                            size: 10,
                            color: isMe ? Colors.white.withValues(alpha: 0.78) : AppColors.inkLight,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.done_all_rounded,
                            size: 14,
                            color: msg.read ? AppColors.mint : Colors.white.withValues(alpha: 0.7),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (msg.reaction != null)
                Positioned(
                  right: isMe ? 8 : null,
                  left: isMe ? null : 8,
                  bottom: -10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: AppShadows.softCard,
                    ),
                    child: Text(msg.reaction!, style: const TextStyle(fontSize: 13)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReactionPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            ...['👍', '❤️', '😂', '🔥', '🏃'].map((e) => GestureDetector(
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onReact(e);
                  },
                  child: Text(e, style: const TextStyle(fontSize: 28)),
                )),
            IconButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                onReply();
              },
              icon: const Icon(Icons.reply_rounded, color: AppColors.purple),
              tooltip: 'Balas',
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineActionCard extends StatelessWidget {
  final ChatActionCard card;
  final AppStore store;
  final String threadId;
  final String messageId;

  const _InlineActionCard({
    required this.card,
    required this.store,
    required this.threadId,
    required this.messageId,
  });

  @override
  Widget build(BuildContext context) {
    if (card.kind == MessageCardKind.attachment && (card.attachmentUrl ?? '').isNotEmpty) {
      final url = card.attachmentUrl!;
      final isImg = card.attachmentKind == 'image';
      if (isImg) {
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (ctx) => Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  title: Text(card.attachmentName ?? 'Foto', style: AppText.body(size: 14, color: Colors.white)),
                  actions: [
                    IconButton(
                      onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.download_rounded),
                    ),
                  ],
                ),
                body: Center(
                  child: InteractiveViewer(
                    child: Image.network(url, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(
              url,
              width: 220,
              height: 180,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Container(
                  width: 220,
                  height: 140,
                  color: AppColors.softGray,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(strokeWidth: 2, color: AppColors.purple),
                );
              },
              errorBuilder: (_, _, _) => Container(
                width: 220,
                padding: const EdgeInsets.all(14),
                color: AppColors.softGray,
                child: const Text('Foto gagal dimuat'),
              ),
            ),
          ),
        );
      }
      return Material(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.purpleSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.insert_drive_file_rounded, color: AppColors.purple, size: 21),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.attachmentName ?? card.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 12.5, weight: FontWeight.w800),
                      ),
                      Text(
                        '${card.formattedSize} • Tap untuk buka',
                        style: AppText.label(size: 10.5, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.download_rounded, color: AppColors.purple, size: 20),
              ],
            ),
          ),
        ),
      );
    }

    final bg = switch (card.kind) {
      MessageCardKind.mealLogged => AppColors.mint.withValues(alpha: 0.42),
      MessageCardKind.noteAdded => AppColors.sky.withValues(alpha: 0.46),
      MessageCardKind.runAdded => AppColors.lime.withValues(alpha: 0.56),
      MessageCardKind.runPoll => AppColors.amberSoft,
      _ => AppColors.canvas,
    };

    final joined = card.pollJoinedIds.contains('me') ||
        (store.userId != null && card.pollJoinedIds.contains('${store.userId}'));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  card.title,
                  style: AppText.display(size: 13),
                ),
              ),
              if (card.badge.isNotEmpty)
                StatPill(text: card.badge, bg: Colors.white, fg: AppColors.ink),
            ],
          ),
          const SizedBox(height: 3),
          Text(card.subtitle, style: AppText.label(size: 11.5, color: AppColors.inkMuted)),
          if (card.lines.isNotEmpty) ...[
            const SizedBox(height: 7),
            ...card.lines.map((l) => Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(l, style: AppText.body(size: 12, weight: FontWeight.w600)),
                )),
          ],
          if (card.kind == MessageCardKind.runPoll) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${card.pollJoinedIds.length} orang ikut lari!',
                    style: AppText.label(size: 11.5, weight: FontWeight.w800, color: AppColors.ink),
                  ),
                ),
                GestureDetector(
                  onTap: () => store.toggleRunPollRsvp(threadId, messageId),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: joined ? AppColors.mintDeep : AppColors.ink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      joined ? 'Ikut ✓' : 'Ikut!',
                      style: AppText.label(size: 11, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ShareOption extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShareOption({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.canvas,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: AppColors.ink, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(size: 14, weight: FontWeight.w800)),
                    Text(subtitle, style: AppText.label(size: 11.5, color: AppColors.inkMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

