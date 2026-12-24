import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/auth_screen.dart';
import 'state/app_store.dart';
import 'theme/app_theme.dart';
import 'widgets/balay_animations.dart';
import 'widgets/main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.cream,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const BalayApp());
}

class BalayApp extends StatefulWidget {
  final AppStore? storeOverride;
  final bool skipSplash;

  const BalayApp({
    super.key,
    this.storeOverride,
    this.skipSplash = false,
  });

  @override
  State<BalayApp> createState() => _BalayAppState();
}

class _BalayAppState extends State<BalayApp> {
  late final AppStore _store;
  late bool _splashDone;

  @override
  void initState() {
    super.initState();
    _splashDone = widget.skipSplash;
    _store = widget.storeOverride ?? AppStore();
    if (!_store.loaded) {
      _store.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppStoreScope(
      store: _store,
      child: MaterialApp(
        title: 'Balay',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: SparkleBurstOverlay(
          controller: _store.sparkles,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutCubic,
            child: !_splashDone
                ? BalaySplashView(
                    key: const ValueKey('splash'),
                    onFinished: () {
                      if (mounted) setState(() => _splashDone = true);
                    },
                  )
                : const _RootGate(key: ValueKey('gate')),
          ),
        ),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    if (!store.loaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF4F3FC7),
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: store.needsAuth
          ? const AuthScreen(key: ValueKey('auth'))
          : const MainShell(key: ValueKey('shell')),
    );
  }
}
