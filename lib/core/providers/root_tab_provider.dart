import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bottom navigation tabs, by position. Profile exists only when signed in.
class RootTab {
  RootTab._();
  static const int home = 0;
  static const int marketplace = 1;
  static const int directory = 2;
  static const int live = 3;
  static const int profile = 4;
}

/// Current bottom navigation tab index (see [RootTab]).
final rootTabIndexProvider = StateProvider<int>((ref) => RootTab.home);
