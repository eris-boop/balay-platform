import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_updater.dart';
import '../services/balay_notify.dart';
import '../services/rust_core.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/mascot_painter.dart';
import '../widgets/motion_art.dart';
import '../widgets/notification_toast.dart';
import '../widgets/update_sheet.dart';
import 'coach_picker_screen.dart';

/// Clean airy Settings inspired by the "meeet." card in the reference collage!
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  bool _loaded = false;
  bool _checkingUpdate = false;
  String? _updateStatus;
  AppVersionInfo? _latestInfo;
  String _installedVer = AppUpdater.currentVersion;
  int _installedBuild = AppUpdater.currentBuild;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _nameCtrl.text = AppStoreScope.of(context).userName;
      _loaded = true;
      AppUpdater.getInstalledVersion().then((v) {
        if (mounted) {
          setState(() {
            _installedVer = v.versionName;
            _installedBuild = v.versionCode;
          });
        }
      });
    }
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _checkingUpdate = true;
      _updateStatus = null;
    });
    final res = await AppUpdater.checkForUpdate();
    if (!mounted) return;
    setState(() {
      _checkingUpdate = false;
      _latestInfo = res.latest;
      _installedVer = res.installedVersion;
      _installedBuild = res.installedBuild;
      if (res.latest == null) {
        _updateStatus = 'Gagal cek server. Coba lagi nanti.';
      } else if (res.hasUpdate) {
        _updateStatus = 'Update v${res.latest!.version} tersedia!';
      } else {
        _updateStatus = 'Sudah versi terbaru (v$_installedVer)!';
      }
    });
    if (res.hasUpdate && res.latest != null && mounted) {
      showBalayUpdateSheet(
        context,
        latest: res.latest!,
        installedVersion: res.installedVersion,
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final coach = store.activeCoach;

    return Scaffold(
      backgroundColor: AppColors.pearl,
      appBar: AppBar(
        title: Text('PENGATURAN', style: AppText.display(size: 18)),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
        children: [
          // Profile card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.divider),
              boxShadow: AppShadows.softCard,
            ),
            child: Row(
              children: [
                FriendAvatar(
                  initials: store.userName.isNotEmpty
                      ? store.userName.substring(
                          0,
                          store.userName.length.clamp(1, 2),
                        )
                      : 'B',
                  color: AppColors.purpleSoft,
                  size: 52,
                  online: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(store.userName, style: AppText.h2(size: 16)),
                      Text(
                        '@${store.userHandle}',
                        style: AppText.label(size: 12, color: AppColors.purple),
                      ),
                      if (store.userEmail.isNotEmpty)
                        Text(
                          store.userEmail,
                          style: AppText.label(
                            size: 11,
                            color: AppColors.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Active buddy banner
          SpringTap(
            onTap: () => Navigator.of(
              context,
            ).push(balayRoute(const CoachPickerScreen())),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    coach.primary,
                    coach.primary.withValues(alpha: 0.78),
                  ],
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: [
                  AnimatedMascot(
                    coach: store.activeCoachId,
                    size: 68,
                    showLegs: false,
                    rimColor: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TEMAN & COACH',
                          style: AppText.label(
                            size: 10,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        Text(
                          '${coach.name} • @balay',
                          style: AppText.display(size: 18, color: Colors.white),
                        ),
                        Text(
                          coach.roleTitle,
                          style: AppText.body(
                            size: 12,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          Text(
            'PROFIL',
            style: AppText.label(size: 12, weight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.divider),
            ),
            child: TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama tampilan',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
          ),
          const SizedBox(height: 18),

          Text(
            'PREFERENSI',
            style: AppText.label(size: 12, weight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                _IconStepperRow(
                  icon: Icons.restaurant_rounded,
                  iconBg: AppColors.mintSoft,
                  iconColor: AppColors.mintDeep,
                  label: 'Target makan harian',
                  value: '${store.mealTarget}x',
                  onMinus: () =>
                      store.updateProfile(mealGoal: store.mealTarget - 1),
                  onPlus: () =>
                      store.updateProfile(mealGoal: store.mealTarget + 1),
                ),
                const Divider(color: AppColors.divider, height: 18),
                _IconStepperRow(
                  icon: Icons.water_drop_rounded,
                  iconBg: AppColors.skySoft,
                  iconColor: AppColors.skyDeep,
                  label: 'Target air minum',
                  value: '${store.waterTarget} gls',
                  onMinus: () =>
                      store.updateProfile(waterGoal: store.waterTarget - 1),
                  onPlus: () =>
                      store.updateProfile(waterGoal: store.waterTarget + 1),
                ),
                const Divider(color: AppColors.divider, height: 18),
                _IconStepperRow(
                  icon: Icons.icecream_outlined,
                  iconBg: const Color(0xFFFFEAEA),
                  iconColor: AppColors.danger,
                  label: 'Batas gula harian (WHO)',
                  value: '${store.sugarTarget} g',
                  onMinus: () =>
                      store.updateProfile(sugarGoal: store.sugarTarget - 5),
                  onPlus: () =>
                      store.updateProfile(sugarGoal: store.sugarTarget + 5),
                ),
                const Divider(color: AppColors.divider, height: 16),
                _ToggleRow(
                  icon: Icons.notifications_active_outlined,
                  iconBg: AppColors.orangeSoft,
                  iconColor: const Color(0xFFD97706),
                  title: 'Pengingat jadwal makan',
                  value: store.mealReminder,
                  onChanged: (v) => store.updateProfile(mealRem: v),
                ),
                _ToggleRow(
                  icon: Icons.directions_run_rounded,
                  iconBg: AppColors.pinkSoft,
                  iconColor: AppColors.pinkDeep,
                  title: 'Pengingat jadwal lari',
                  value: store.runReminder,
                  onChanged: (v) => store.updateProfile(runRem: v),
                ),
                _ToggleRow(
                  icon: Icons.auto_awesome_rounded,
                  iconBg: AppColors.purpleSoft,
                  iconColor: AppColors.purple,
                  title: 'Asisten otomatis di grup',
                  value: store.groupBotAutoJoin,
                  onChanged: (v) => store.updateProfile(botAutoJoin: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          GradientPillButton(
            label: 'Simpan Perubahan',
            onTap: () {
              store.updateProfile(name: _nameCtrl.text);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Pengaturan tersimpan!')),
              );
              Navigator.of(context).pop();
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final ok = await store.openWhatsApp(
                message: store.buildDailyShareSummary(),
              );
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('WhatsApp tidak ditemukan di perangkat ini.'),
                  ),
                );
              }
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: const StadiumBorder(),
              side: const BorderSide(color: AppColors.waGreen, width: 1.5),
              foregroundColor: AppColors.ink,
            ),
            icon: const Icon(Icons.share_rounded, color: AppColors.waGreen),
            label: Text(
              'Bagikan Rekap ke WhatsApp',
              style: AppText.body(weight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'NOTIFIKASI HP & PANGGILAN',
            style: AppText.label(size: 12, weight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.amberSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        color: AppColors.amberDeep,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notifikasi Sistem Android',
                            style: AppText.body(
                              weight: FontWeight.w800,
                              size: 14,
                            ),
                          ),
                          Text(
                            'Panggilan masuk, pesan teman, pengingat makan & jadwal kalender.',
                            style: AppText.label(
                              size: 11,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await BalayNotify.requestPermissions();
                          await BalayNotify.startBackgroundPoll();
                          await BalayNotify.show(
                            channel: 'balay_chats',
                            title: 'Tes Notifikasi Balay!',
                            body:
                                'Mantap! Notifikasi HP & panggilan masuk siap muncul di layar.',
                          );
                          if (context.mounted) {
                            BalayToastOverlay.show(
                              context,
                              title: 'Tes Notifikasi Balay!',
                              body: 'Notifikasi berhasil dikirim ke HP kamu.',
                              icon: Icons.notifications_active_rounded,
                              accent: Editorial.amber,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Editorial.ink,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: const Icon(Icons.notifications_rounded, size: 16),
                        label: const Text('Tes Notifikasi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await BalayNotify.requestPermissions();
                        await BalayNotify.scheduleReminder(
                          id: 8888,
                          title: 'Pengingat Balay Aktif!',
                          body:
                              'Alarm terjadwal berhasil menyala bahkan saat aplikasi ditutup.',
                          when: DateTime.now().add(const Duration(seconds: 5)),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Alarm 5 detik dijadwalkan! Coba keluar/kunci layar HP.',
                              ),
                            ),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                      ),
                      icon: const Icon(Icons.alarm_rounded, size: 16),
                      label: const Text('Alarm 5 dtk'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'PEMBARUAN APLIKASI',
            style: AppText.label(size: 12, weight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.purpleSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        color: AppColors.purple,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Balay v$_installedVer (Build $_installedBuild)',
                            style: AppText.body(
                              weight: FontWeight.w800,
                              size: 14,
                            ),
                          ),
                          Text(
                            _updateStatus ??
                                'Cek update otomatis langsung tanpa kirim file APK.',
                            style: AppText.label(
                              size: 11,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _checkingUpdate ? null : _checkUpdate,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Editorial.ink,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: _checkingUpdate
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 16),
                        label: Text(
                          _checkingUpdate ? 'Mengecek...' : 'Cek Update',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: AppUpdater.latestApkUrl),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Link download APK terbaru disalin!',
                              ),
                            ),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('Link APK'),
                    ),
                  ],
                ),
                if (_latestInfo != null &&
                    _latestInfo!.build > _installedBuild) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => showBalayUpdateSheet(
                      context,
                      latest: _latestInfo!,
                      installedVersion: _installedVer,
                    ),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text('Pasang v${_latestInfo!.version} sekarang'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () async {
              Navigator.of(context).pop();
              await store.logout();
            },
            icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
            label: Text(
              'Keluar Akun',
              style: AppText.body(
                color: AppColors.danger,
                weight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Column(
              children: [
                Text(
                  'balay v13.0.0',
                  style: AppText.label(size: 11, color: AppColors.inkLight),
                ),
                const SizedBox(height: 2),
                Text(
                  'Core v${RustCore.apiLevel} (${RustCore.engineLabel}) • GPS • Nutrisi • Rute • Bot',
                  style: AppText.label(size: 10, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconStepperRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _IconStepperRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: AppText.body(weight: FontWeight.w700, size: 14),
          ),
        ),
        SpringTap(
          onTap: onMinus,
          child: Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: AppColors.softGray,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.remove_rounded,
              size: 17,
              color: AppColors.ink,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(value, style: AppText.body(weight: FontWeight.w800)),
        ),
        SpringTap(
          onTap: onPlus,
          child: Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: AppColors.ink,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: AppText.body(size: 14, weight: FontWeight.w700),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.orange,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
