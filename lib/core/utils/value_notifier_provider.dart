import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A provider holding one UI value (filter, selection...) that widgets can
/// read and set: `ref.read(p.notifier).set(v)`.
class ValueHolder<T> extends Notifier<T> {
  ValueHolder(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;
}

NotifierProvider<ValueHolder<T>, T> valueProvider<T>(T initial) =>
    NotifierProvider<ValueHolder<T>, T>(() => ValueHolder<T>(initial));
