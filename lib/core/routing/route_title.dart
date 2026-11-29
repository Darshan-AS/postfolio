import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/routing/app_routes.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Keeps the browser tab / OS task switcher title synced with the active
/// [GoRouter] route (`Section — Postfolio`). Detail screens override this with
/// a nested [Title] containing the specific entity name once loaded.
class RouteTitle extends StatefulWidget {
  const RouteTitle({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  static String format(String? section) {
    final trimmed = section?.trim();
    if (trimmed == null || trimmed.isEmpty) return t.appTitle;
    return '$trimmed — ${t.appTitle}';
  }

  static String resolveForPath(String path) {
    final normalized = path.split('?').first;
    if (normalized == AppRoutes.dashboard ||
        normalized.startsWith('${AppRoutes.dashboard}/')) {
      return format(t.nav.dashboard);
    }
    if (normalized == AppRoutes.deposits ||
        normalized.startsWith('${AppRoutes.deposits}/')) {
      return format(t.nav.oneTimeDeposits);
    }
    if (normalized == AppRoutes.rd ||
        normalized.startsWith('${AppRoutes.rd}/')) {
      return format(t.nav.recurringDeposits);
    }
    if (normalized == AppRoutes.customers ||
        normalized.startsWith('${AppRoutes.customers}/')) {
      return format(t.nav.customers);
    }
    if (normalized == AppRoutes.settings ||
        normalized.startsWith('${AppRoutes.settings}/')) {
      return format(t.settings.title);
    }
    if (normalized == '${AppRoutes.profile}/${AppRoutes.editRoute}') {
      return format(t.settings.editProfile);
    }
    if (normalized == AppRoutes.profile ||
        normalized.startsWith('${AppRoutes.profile}/')) {
      return format(t.settings.profileTitle);
    }
    if (normalized == AppRoutes.login) {
      return format(t.auth.welcome);
    }
    return t.appTitle;
  }

  @override
  State<RouteTitle> createState() => _RouteTitleState();
}

class _RouteTitleState extends State<RouteTitle> {
  String _currentPath = '';

  @override
  void initState() {
    super.initState();
    _currentPath = _readPath();
    widget.router.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void didUpdateWidget(covariant RouteTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_onRouteChanged);
      widget.router.routerDelegate.addListener(_onRouteChanged);
      _currentPath = _readPath();
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  String _readPath() {
    final configPath =
        widget.router.routerDelegate.currentConfiguration.uri.path;
    return configPath.isNotEmpty
        ? configPath
        : widget.router.routeInformationProvider.value.uri.path;
  }

  void _onRouteChanged() {
    final nextPath = _readPath();
    if (nextPath == _currentPath) return;

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _currentPath = _readPath());
      });
    } else if (mounted) {
      setState(() => _currentPath = nextPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Title(
      title: RouteTitle.resolveForPath(_currentPath),
      color: Theme.of(context).colorScheme.primary,
      child: widget.child,
    );
  }
}
