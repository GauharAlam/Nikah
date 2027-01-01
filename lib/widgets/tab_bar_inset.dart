import 'package:flutter/widgets.dart';

/// The room the floating tab bar takes at the bottom of a tab's page.
///
/// Tab pages scroll behind the frosted bar, so a list on one adds this to its
/// bottom padding and its last item can still be scrolled clear of the bar.
/// Outside the tabs it is just the safe area, usually zero.
double tabBarInset(BuildContext context) => MediaQuery.paddingOf(context).bottom;
