import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bottom navigation tabs, by position. They are the same whether or not someone is signed in.
class RootTab {
  RootTab._();
  static const int home = 0;
  static const int marketplace = 1;
  static const int directory = 2;
  static const int live = 3;
}

/// Current bottom navigation tab index (see [RootTab]).
final rootTabIndexProvider = StateProvider<int>((ref) => RootTab.home);

/// Whether the main screen shows the sign-in page in place of the current tab. Set after logging
/// out, so the next thing on screen is the way back in, with the bottom bar still there; tapping a
/// tab or signing in clears it.
final rootLoginProvider = StateProvider<bool>((ref) => false);
