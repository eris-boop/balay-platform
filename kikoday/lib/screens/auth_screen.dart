import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/mascot_painter.dart';

/// Clean, joyful, pastel-sky Login & Register screen inspired by the reference collage
/// ("Collection." / "Share the vibe" / "meeet.") — ZERO technical/AI-vendor jargon!
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  bool _busy = false;
  bool _hidePass = true;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(AppStore store) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isRegister) {
        await store.register(
          displayName: _nameCtrl.text,
          username: _userCtrl.text,
          email: _emailCtrl.text,
          phone: _phoneCtrl.text,
          password: _passCtrl.text,
        );
      } else {
        await store.login(
          identifier: _userCtrl.text,
          password: _passCtrl.text,
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.sunriseGrad),
        child: Stack(
          children: [
            const Positioned.fill(
              child: FloatingAmbientLayer(
                colorA: AppColors.purple,
                colorB: AppColors.orange,
                dense: true,
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  // Minimal premium brand header ("balay." matching "Collection." / "meeet.")
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('balay', style: AppText.brand(size: 38, color: AppColors.ink, letterSpacing: -1.2)),
                      Text('.', style: AppText.brand(size: 38, color: AppColors.purple)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Catat harimu, seru bareng teman',
                    style: AppText.body(size: 13.5, color: AppColors.inkMuted, weight: FontWeight.w600),
                  ),

                  // Fluffy clouds + mascot hugging the clean white card!
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 102,
                          bottom: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.canvas,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1F233A).withValues(alpha: 0.08),
                                  blurRadius: 30,
                                  offset: const Offset(0, -6),
                                ),
                              ],
                            ),
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(24, 34, 24, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Center(
                                    child: Text(
                                      _isRegister ? 'Gabung Balay' : 'Halo lagi!',
                                      style: AppText.display(size: 23),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Center(
                                    child: Text(
                                      _isRegister
                                          ? 'Bikin akun biar bisa add teman & bikin grup'
                                          : 'Masuk untuk lanjut chat & cek aktivitasmu',
                                      textAlign: TextAlign.center,
                                      style: AppText.body(size: 13, color: AppColors.inkMuted),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  PillSegmentedToggle(
                                    labels: const ['Masuk', 'Daftar'],
                                    icons: const [Icons.login_rounded, Icons.person_add_alt_1_rounded],
                                    selectedIndex: _isRegister ? 1 : 0,
                                    activeColor: AppColors.ink,
                                    onChanged: (i) => setState(() {
                                      _isRegister = i == 1;
                                      _error = null;
                                    }),
                                  ),
                                  const SizedBox(height: 18),

                                  if (_error != null)
                                    Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: AppColors.danger.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _error!,
                                              style: AppText.label(size: 12, color: AppColors.danger),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                  AnimatedSize(
                                    duration: const Duration(milliseconds: 240),
                                    curve: Curves.easeOutCubic,
                                    child: Column(
                                      children: [
                                        if (_isRegister) ...[
                                          TextField(
                                            controller: _nameCtrl,
                                            textInputAction: TextInputAction.next,
                                            decoration: const InputDecoration(
                                              hintText: 'Nama panggilan / lengkap',
                                              prefixIcon: Icon(Icons.person_outline_rounded),
                                            ),
                                          ),
                                          const SizedBox(height: 11),
                                        ],
                                        TextField(
                                          controller: _userCtrl,
                                          textInputAction: TextInputAction.next,
                                          autocorrect: false,
                                          decoration: InputDecoration(
                                            hintText: _isRegister ? 'Username unik (mis. budi.run)' : 'Username atau email',
                                            prefixIcon: const Icon(Icons.alternate_email_rounded),
                                          ),
                                        ),
                                        const SizedBox(height: 11),
                                        if (_isRegister) ...[
                                          TextField(
                                            controller: _emailCtrl,
                                            keyboardType: TextInputType.emailAddress,
                                            textInputAction: TextInputAction.next,
                                            decoration: const InputDecoration(
                                              hintText: 'Alamat email',
                                              prefixIcon: Icon(Icons.mail_outline_rounded),
                                            ),
                                          ),
                                          const SizedBox(height: 11),
                                          TextField(
                                            controller: _phoneCtrl,
                                            keyboardType: TextInputType.phone,
                                            textInputAction: TextInputAction.next,
                                            decoration: const InputDecoration(
                                              hintText: 'No. WhatsApp (opsional)',
                                              prefixIcon: Icon(Icons.phone_outlined),
                                            ),
                                          ),
                                          const SizedBox(height: 11),
                                        ],
                                        TextField(
                                          controller: _passCtrl,
                                          obscureText: _hidePass,
                                          onSubmitted: (_) => _busy ? null : _submit(store),
                                          decoration: InputDecoration(
                                            hintText: _isRegister ? 'Buat password (min. 6 karakter)' : 'Password',
                                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                                            suffixIcon: IconButton(
                                              onPressed: () => setState(() => _hidePass = !_hidePass),
                                              icon: Icon(
                                                _hidePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  GradientPillButton(
                                    label: _isRegister ? 'Buat Akun' : 'Masuk',
                                    loading: _busy,
                                    onTap: () => _submit(store),
                                  ),
                                  const SizedBox(height: 16),
                                  Center(
                                    child: GestureDetector(
                                      onTap: () => setState(() {
                                        _isRegister = !_isRegister;
                                        _error = null;
                                      }),
                                      child: RichText(
                                        text: TextSpan(
                                          style: AppText.body(size: 13, color: AppColors.inkMuted),
                                          children: [
                                            TextSpan(text: _isRegister ? 'Sudah punya akun? ' : 'Belum punya akun? '),
                                            TextSpan(
                                              text: _isRegister ? 'Masuk' : 'Daftar sekarang',
                                              style: AppText.body(
                                                size: 13,
                                                weight: FontWeight.w800,
                                                color: AppColors.purple,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Cute trio peeking clouds & mascot right on the curve!
                        Positioned(
                          left: 36,
                          top: 14,
                          child: IgnorePointer(
                            child: FluffyCloudMascot(
                              color: AppColors.ink,
                              faceColor: Colors.white,
                              size: 86,
                              waving: false,
                              speedMultiplier: 0.9,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 34,
                          top: 18,
                          child: IgnorePointer(
                            child: FluffyCloudMascot(
                              color: AppColors.amber,
                              faceColor: AppColors.ink,
                              size: 84,
                              speedMultiplier: 1.15,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          child: IgnorePointer(
                            child: AnimatedMascot(
                              coach: _isRegister ? CoachId.wendy : CoachId.kiko,
                              pose: _busy ? MascotPose.think : MascotPose.wave,
                              size: 118,
                              showLegs: false,
                              rimColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
