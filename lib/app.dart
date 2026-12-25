import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/providers/app_state_provider.dart';
import 'core/providers/backup_providers.dart';
import 'core/routes/app_router.dart';
import 'core/services/backup_service.dart';
import 'core/theme/app_theme.dart';
import 'features/backup/presentation/restore_dialog.dart';

class MyDuitGwehApp extends ConsumerStatefulWidget {
  const MyDuitGwehApp({super.key});

  @override
  ConsumerState<MyDuitGwehApp> createState() => _MyDuitGwehAppState();
}

class _MyDuitGwehAppState extends ConsumerState<MyDuitGwehApp>
    with WidgetsBindingObserver {
  DateTime? _pausedAt;
  bool _isOfferingBackup = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appRouter.routerDelegate.addListener(_offerIncomingBackup);
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_offerIncomingBackup);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      ref.read(autoBackupProvider).run();
    } else if (state == AppLifecycleState.resumed) {
      // Salinan ke folder Download bisa saja selesai saat aplikasi ditinggalkan
      ref.invalidate(lastBackupProvider);
      ref.invalidate(isBackupDueProvider);
      _lockAfterLongPause();
      _offerIncomingBackup();
    }
  }

  void _lockAfterLongPause() {
    final pausedAt = _pausedAt;
    if (pausedAt == null || !ref.read(isPinEnabledProvider)) return;
    if (DateTime.now().difference(pausedAt) < const Duration(minutes: 1)) {
      return;
    }
    final isLocked = ref.read(isAppLockedProvider.notifier);
    // Layar kunci yang sudah tampil tidak ditumpuk lagi
    if (isLocked.state) return;
    isLocked.state = true;
    appRouter.push('/kunci-pin');
  }

  /// Menawarkan cadangan yang dikirim dari aplikasi lain begitu pengguna
  /// melewati kunci PIN, atau saat pengguna baru diminta mengisi nama.
  Future<void> _offerIncomingBackup() async {
    const allowedPages = {
      '/beranda',
      '/riwayat',
      '/statistik',
      '/dompet',
      '/nama',
    };
    final page = appRouter.routerDelegate.currentConfiguration.uri.path;
    if (_isOfferingBackup ||
        !allowedPages.contains(page) ||
        ref.read(isAppLockedProvider)) {
      return;
    }

    _isOfferingBackup = true;
    try {
      final incoming = ref.read(incomingBackupProvider);
      if (!await incoming.isWaiting()) return;
      final context = appRouter.routerDelegate.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;

      final isRestored = await readAndRestoreBackup(
        context,
        () async => BackupService.read(await incoming.take()),
      );
      if (isRestored && page == '/nama' && mounted) {
        final hasName = ref.read(userNameProvider).isNotEmpty;
        if (hasName) appRouter.go('/pilihan-pin');
      }
    } finally {
      _isOfferingBackup = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeDuit = ref.watch(activeDuitProvider);
    final accentColor = activeDuit.color;
    final themeModeStr = ref.watch(themeModeProvider);
    final themeMode = switch (themeModeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(accentColor),
      darkTheme: AppTheme.darkTheme(accentColor),
      themeMode: themeMode,
      builder: (context, child) {
        return AnimatedTheme(
          duration: const Duration(milliseconds: 300),
          data: Theme.of(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
      routerConfig: appRouter,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
