import 'package:flutter/material.dart';

import 'anim.dart';

/// Navegación del área de contenido, compartida por todas las interfaces.
class AppNav {
  AppNav._();

  static final key = GlobalKey<NavigatorState>();

  /// Sección activa: home | search | library | settings.
  static final section = ValueNotifier<String>('home');

  /// Texto de búsqueda actual (la barra superior lo escribe).
  static final searchQuery = ValueNotifier<String>('');

  static final canPop = ValueNotifier<bool>(false);

  /// Nombres de las rutas en la pila ('' = página de detalle).
  static final _stack = <String>[];

  static Route<T> route<T>(Widget page, {String name = ''}) {
    markRouteForEntrance();
    return PageRouteBuilder<T>(
      settings: RouteSettings(name: name),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.015), end: Offset.zero)
              .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 160),
    );
  }

  static void push(Widget page) => key.currentState?.push(route(page));

  /// Va a una sección raíz, limpiando el historial de detalle.
  static void root(String name, Widget page) {
    if (section.value == name && _stack.length <= 1) return;
    key.currentState?.pushAndRemoveUntil(route(page, name: name), (_) => false);
  }

  /// Abre una sección "encima" (como Ajustes): se cierra volviendo atrás.
  /// Si ya está abierta, la cierra y regresa a donde estabas.
  static void toggleOverlaySection(String name, Widget page) {
    final nav = key.currentState;
    if (nav == null) return;
    if (_stack.contains(name)) {
      var passed = false;
      // Quita la sección y todo lo que se abrió encima de ella.
      nav.popUntil((r) {
        if (passed || r.isFirst) return true;
        if (r.settings.name == name) passed = true;
        return false;
      });
    } else {
      nav.push(route(page, name: name));
    }
  }

  static void back() => key.currentState?.maybePop();

  static void _sync(NavigatorState? nav) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      canPop.value = nav?.canPop() ?? false;
      final named = _stack.lastWhere((n) => n.isNotEmpty, orElse: () => 'home');
      section.value = named;
    });
  }
}

/// Mantiene [AppNav.section] y [AppNav.canPop] sincronizados con el historial.
class NavObserver extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) {
    AppNav._stack.add(route.settings.name ?? '');
    AppNav._sync(navigator);
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (AppNav._stack.isNotEmpty) AppNav._stack.removeLast();
    AppNav._sync(navigator);
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    final i = AppNav._stack.lastIndexOf(route.settings.name ?? '');
    if (i >= 0) AppNav._stack.removeAt(i);
    AppNav._sync(navigator);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (AppNav._stack.isNotEmpty) AppNav._stack.removeLast();
    AppNav._stack.add(newRoute?.settings.name ?? '');
    AppNav._sync(navigator);
  }
}
