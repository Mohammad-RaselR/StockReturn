import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/localization/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/purchases/purchases_screen.dart';
import 'features/returns/returns_screen.dart';
import 'features/settings/more_screen.dart';
import 'features/suppliers/suppliers_screen.dart';
import 'models/ledger_and_dashboard.dart';
import 'providers/app_provider.dart';

class StockReturnBdApp extends StatelessWidget {
  const StockReturnBdApp({super.key});

  static final ThemeData _lightTheme = AppTheme.lightTheme();
  static final ThemeData _darkTheme = AppTheme.darkTheme();

  @override
  Widget build(BuildContext context) {
    final appState = context
        .select<AppProvider, ({AppSettings settings, bool isInitialized})>(
          (p) => (settings: p.settings, isInitialized: p.isInitialized),
        );
    final settings = appState.settings;

    return MaterialApp(
      title: 'StockReturn',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: settings.isDark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(settings.language),
      supportedLocales: const [Locale('en'), Locale('bn')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: appState.isInitialized
          ? const MainNavigationShell()
          : const _SplashLoader(),
    );
  }
}

class _SplashLoader extends StatelessWidget {
  const _SplashLoader();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _selectedIndex = 0;

  void _setTab(int idx) {
    setState(() => _selectedIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final titles = [
      l10n.tr('dashboard'),
      l10n.tr('purchases'),
      l10n.tr('returns'),
      l10n.tr('suppliers'),
      l10n.tr('more'),
    ];

    Widget currentPage() {
      switch (_selectedIndex) {
        case 0:
          return DashboardScreen(onNavigateTab: _setTab);
        case 1:
          return const PurchasesScreen();
        case 2:
          return const ReturnsScreen();
        case 3:
          return const SuppliersScreen();
        default:
          return const MoreScreen();
      }
    }

    final activeContent = KeyedSubtree(
      key: ValueKey('tab_$_selectedIndex'),
      child: currentPage(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIndex == 0 ? l10n.tr('app_title') : titles[_selectedIndex],
        ),
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _setTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    NavigationRailDestination(
                      icon: const Icon(Icons.dashboard_outlined),
                      selectedIcon: const Icon(Icons.dashboard),
                      label: Text(l10n.tr('dashboard')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.shopping_cart_outlined),
                      selectedIcon: const Icon(Icons.shopping_cart),
                      label: Text(l10n.tr('purchases')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.assignment_return_outlined),
                      selectedIcon: const Icon(Icons.assignment_return),
                      label: Text(l10n.tr('returns')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.people_outline),
                      selectedIcon: const Icon(Icons.people),
                      label: Text(l10n.tr('suppliers')),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.menu),
                      selectedIcon: const Icon(Icons.menu_open),
                      label: Text(l10n.tr('more')),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: activeContent),
              ],
            )
          : activeContent,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _setTab,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.dashboard_outlined),
                  selectedIcon: const Icon(Icons.dashboard),
                  label: l10n.tr('dashboard'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.shopping_cart_outlined),
                  selectedIcon: const Icon(Icons.shopping_cart),
                  label: l10n.tr('purchases'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.assignment_return_outlined),
                  selectedIcon: const Icon(Icons.assignment_return),
                  label: l10n.tr('returns'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.people_outline),
                  selectedIcon: const Icon(Icons.people),
                  label: l10n.tr('suppliers'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.menu),
                  selectedIcon: const Icon(Icons.menu_open),
                  label: l10n.tr('more'),
                ),
              ],
            ),
    );
  }
}
