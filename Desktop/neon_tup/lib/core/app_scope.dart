import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// Uygulama durumuna her yerden erişim; durum değişince bağımlı widget'lar yeniden çizilir.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState app, required super.child}) : super(notifier: app);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope bulunamadı');
    return scope!.notifier!;
  }

  /// Dinlemeden (rebuild tetiklemeden) erişim.
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }
}
