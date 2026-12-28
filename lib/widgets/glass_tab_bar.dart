import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'own_avatar.dart';

/// The floating bar of frosted glass with the main tabs, for members and for
/// the people who answer questions.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({super.key, required this.tabs, required this.index, required this.onTap});

  final List<GlassTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: DecoratedBox(
          key: const Key('tab_bar_glass'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: <BoxShadow>[
              BoxShadow(color: AppTheme.night.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, 8)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            // A light, softly blurred pane: what runs under it shows
            // through as colour, never as detail that fights the icons.
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                height: 66,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.72),
                      AppTheme.paper.withValues(alpha: 0.62),
                    ],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                ),
                child: _SlidingTabs(
                  tabs: tabs,
                  index: index,
                  onTap: onTap,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tab on a [GlassTabBar].
class GlassTab {
  const GlassTab(this.key, this.label, this.icon, this.activeIcon, {this.badge = 0, this.name, this.photo});

  final String key;
  final String label;
  final IconData? icon;
  final IconData? activeIcon;
  final int badge;

  /// For the Me tab: the member's round photo, or their initials, stand in
  /// for an icon.
  final String? name;
  final String? photo;
}

/// The tabs, with one green pill behind the open tab. On a tap the pill
/// glides to the new tab instead of jumping: it stretches a little and turns
/// see-through on the way, like glass, and is solid again when it lands.
class _SlidingTabs extends StatefulWidget {
  const _SlidingTabs({required this.tabs, required this.index, required this.onTap});

  final List<GlassTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  State<_SlidingTabs> createState() => _SlidingTabsState();
}

class _SlidingTabsState extends State<_SlidingTabs> with SingleTickerProviderStateMixin {
  static const Duration _glide = Duration(milliseconds: 460);

  late final AnimationController _move = AnimationController(vsync: this, duration: _glide, value: 1);
  late double _from = widget.index.toDouble();
  late double _to = widget.index.toDouble();

  /// Where the pill is now, in tabs from the left.
  double get _at => lerpDouble(_from, _to, Curves.easeInOutCubic.transform(_move.value))!;

  @override
  void didUpdateWidget(_SlidingTabs old) {
    super.didUpdateWidget(old);
    if (widget.index == old.index) return;
    // Starts from wherever it is, even halfway through another glide.
    _from = _at;
    _to = widget.index.toDouble();
    final bool still = MediaQuery.of(context).disableAnimations;
    // A longer trip takes a little longer, so the speed feels the same.
    final double tabs = (_to - _from).abs();
    _move.duration = still ? Duration.zero : _glide * (0.75 + 0.12 * tabs);
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double slot = box.maxWidth / widget.tabs.length;
        return Stack(
          children: <Widget>[
            AnimatedBuilder(
              animation: _move,
              builder: (BuildContext context, _) {
                // 0 at rest, 1 halfway through the glide.
                final double flight = math.sin(math.pi * _move.value);
                return Positioned(
                  left: _at * slot,
                  top: 0,
                  bottom: 0,
                  width: slot,
                  child: IgnorePointer(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          key: const Key('tab_pill'),
                          width: 44 + 14 * flight,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppTheme.goldAccent.withValues(alpha: 1 - 0.6 * flight),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.7 * flight), width: 1.2),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: AppTheme.goldAccent.withValues(alpha: 0.35 * (1 - flight)),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Keeps the pill level with the icons at any text size.
                        Opacity(
                          opacity: 0,
                          child: Text(
                            widget.tabs[widget.index].label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTheme.ts(10.5, FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Row(
              children: <Widget>[
                for (int i = 0; i < widget.tabs.length; i++)
                  Expanded(
                    child: _TabButton(
                      tab: widget.tabs[i],
                      active: i == widget.index,
                      onTap: () => widget.onTap(i),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.active, required this.onTap});

  final GlassTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color tint = active ? AppTheme.goldAccent : AppTheme.slate600;
    Widget icon = tab.name != null
        ? OwnAvatar(
            key: const Key('tab_me_avatar'),
            name: tab.name!,
            photo: tab.photo,
            size: 26,
            ringColor: active ? AppTheme.night : AppTheme.moonlight.withValues(alpha: 0.5),
            ringWidth: 1.4,
          )
        : TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: active ? AppTheme.night : tint),
            duration: const Duration(milliseconds: 320),
            builder: (_, Color? color, _) => Icon(active ? tab.activeIcon : tab.icon, size: 22, color: color),
          );
    if (tab.badge > 0) {
      icon = Badge(
        label: Text('${tab.badge}'),
        backgroundColor: AppTheme.rose,
        textColor: Colors.white,
        child: icon,
      );
    }
    return Semantics(
      selected: active,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: InkResponse(
        key: Key(tab.key),
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            // The green pill behind the open tab is drawn by _SlidingTabs.
            AnimatedScale(
              scale: active ? 1.08 : 1,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              child: SizedBox(width: 44, height: 30, child: Center(child: icon)),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 320),
              style: AppTheme.ts(
                10.5,
                active ? FontWeight.w800 : FontWeight.w600,
                color: active ? AppTheme.night : AppTheme.slate600,
              ),
              child: Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
