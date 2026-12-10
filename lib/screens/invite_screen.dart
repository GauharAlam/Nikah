import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_snacks.dart';

/// Refer and earn: the member's invite link, how it works, what each approved
/// friend pays them and the friend, and what they have earned so far.
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  InviteInfo? _info;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final InviteInfo info = await context.read<AppStore>().inviteInfo();
      if (mounted) setState(() => _info = info);
    } on BackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// The page a shared link opens; an older server sends none, so the app link.
  static String _linkOf(InviteInfo info) => info.link.isNotEmpty ? info.link : AppConfig.appLink;

  void _share(InviteInfo info) {
    unawaited(SharePlus.instance.share(ShareParams(
      text: trArgs(
        'Assalamu alaikum. I am using {app} to find a spouse, a private place where every profile is checked. '
        'Join with my code {code} and we both get free credits: {link}',
        <String, Object>{'app': AppBrand.name, 'code': info.code, 'link': _linkOf(info)},
      ),
    )));
  }

  Future<void> _copy(InviteInfo info) async {
    await Clipboard.setData(ClipboardData(text: _linkOf(info)));
    if (mounted) showAppSnack(context, tr('Link copied.'));
  }

  @override
  Widget build(BuildContext context) {
    final InviteInfo? info = _info;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: AppTheme.paper,
        title: Text(tr('Refer and earn'), style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
      ),
      bottomNavigationBar: info == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(18, 6, 18, 14),
              child: PrimaryButton(
                key: const Key('invite_now'),
                label: tr('Invite your friends now'),
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () => _share(info),
              ),
            ),
      body: _error != null
          ? _Failed(message: _error!, onRetry: _load)
          : info == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: <Widget>[
                    const _Hero(),
                    const SizedBox(height: 14),
                    const _HowItWorks(),
                    const SizedBox(height: 14),
                    _LinkCard(
                      info: info,
                      link: _linkOf(info),
                      onCopy: () => _copy(info),
                      onShare: () => _share(info),
                    ),
                    const SizedBox(height: 14),
                    _Rewards(info: info),
                    const SizedBox(height: 14),
                    _Earned(info: info),
                    const SizedBox(height: 14),
                    Text(
                      tr('Credits let you ask a match for their contact details. Rewards come only when a friend\'s profile is approved by our team.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
                    ),
                    if (AppConfig.isDemo) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        tr('Demo build: this code earns nothing.'),
                        textAlign: TextAlign.center,
                        style: AppTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
    );
  }
}

/// A white, softly shadowed card, the screen's building block.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.color = Colors.white});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.slate200),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.night.withValues(alpha: 0.05), blurRadius: 18, offset: const Offset(0, 6)),
          ],
        ),
        child: child,
      );
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('invite_hero'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.midnight, AppTheme.night],
        ),
      ),
      child: Stack(
        children: <Widget>[
          // Soft glows behind the picture.
          Positioned(
            right: -40,
            top: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.moonlight.withValues(alpha: 0.12)),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -60,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppTheme.goldAccent.withValues(alpha: 0.18)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 12, 22),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tr('Invite friends,'),
                        style: AppTheme.ts(24, FontWeight.w800, color: Colors.white, height: 1.15),
                      ),
                      Text(
                        tr('earn credits'),
                        style: AppTheme.ts(24, FontWeight.w800, color: AppTheme.moonlight, height: 1.15),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        tr('Help someone find their life partner, and get free credits for yourself.'),
                        style: AppTheme.ts(13, FontWeight.w500, color: Colors.white.withValues(alpha: 0.82), height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const _Gift(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// An invite card with two people and a heart, with a small stack of coins.
class _Gift extends StatelessWidget {
  const _Gift();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 6,
            top: 4,
            child: Transform.rotate(
              angle: -0.12,
              child: Container(
                width: 78,
                height: 90,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 6)),
                  ],
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.people_alt_rounded, size: 34, color: AppTheme.brand),
                    Icon(Icons.favorite_rounded, size: 22, color: AppTheme.goldAccent),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(right: 0, bottom: 2, child: _Coin(size: 40)),
          const Positioned(right: 26, bottom: -4, child: _Coin(size: 30)),
        ],
      ),
    );
  }
}

class _Coin extends StatelessWidget {
  const _Coin({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFFFE68A), Color(0xFFE0A920)],
          ),
          border: Border.all(color: const Color(0xFFFFF3C4), width: 2),
          boxShadow: <BoxShadow>[
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Icon(Icons.star_rounded, size: size * 0.55, color: const Color(0xFFFFF8DD)),
      );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String label) => Expanded(
          child: Column(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, color: AppTheme.brand, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate800, height: 1.3),
              ),
            ],
          ),
        );
    const Widget arrow = Padding(
      padding: EdgeInsets.only(top: 12),
      child: Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
    );
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('How it works'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              step(Icons.link_rounded, tr('Share your link')),
              arrow,
              step(Icons.how_to_reg_rounded, tr('Friend joins and is approved')),
              arrow,
              step(Icons.workspace_premium_rounded, tr('You both get credits')),
            ],
          ),
        ],
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.info, required this.link, required this.onCopy, required this.onShare});

  final InviteInfo info;
  final String link;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Your invite link'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.slate200),
                  ),
                  child: Row(
                    children: <Widget>[
                      // Shrinks a little rather than hide the code at its end.
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            link.replaceFirst(RegExp('^https?://'), ''),
                            key: const Key('invite_link'),
                            maxLines: 1,
                            style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate700),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('invite_copy'),
                        tooltip: tr('Copy link'),
                        onPressed: onCopy,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy_rounded, size: 19, color: AppTheme.slate700),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Square, so the whole link fits beside it.
              IconButton.filled(
                key: const Key('share_invite'),
                tooltip: tr('Share'),
                style: IconButton.styleFrom(
                  fixedSize: const Size(50, 50),
                  backgroundColor: AppTheme.brand,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: onShare,
                icon: const Icon(Icons.share_rounded, size: 22, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Text(tr('Your code'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate500)),
              const SizedBox(width: 8),
              SelectableText(
                info.code,
                key: const Key('invite_code'),
                style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.brand, letterSpacing: 3),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            tr('Friends enter it while making their profile.'),
            style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
          ),
        ],
      ),
    );
  }
}

class _Rewards extends StatelessWidget {
  const _Rewards({required this.info});

  final InviteInfo info;

  @override
  Widget build(BuildContext context) {
    Widget half(Key key, IconData icon, int amount, String caption) => Expanded(
          child: Row(
            key: key,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: AppTheme.brand, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text.rich(
                      TextSpan(children: <InlineSpan>[
                        TextSpan(text: '$amount ', style: AppTheme.ts(20, FontWeight.w800, color: AppTheme.slate900)),
                        TextSpan(text: tr('credits'), style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.brand)),
                      ]),
                    ),
                    const SizedBox(height: 2),
                    Text(caption, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        );
    return _Panel(
      color: AppTheme.brandSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Your rewards'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              children: <Widget>[
                half(const Key('reward_you'), Icons.stars_outlined, info.perInvite, tr('for you, for each approved friend')),
                VerticalDivider(width: 22, color: AppTheme.brand.withValues(alpha: 0.25)),
                half(const Key('reward_friend'), Icons.card_giftcard_rounded, info.friendGets, tr('for your friend too')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            info.capReached
                ? tr('You have earned the most invite credits. Your friends still get theirs.')
                : trArgs('You can earn up to {cap} credits from invites.', <String, Object>{'cap': info.cap}),
            style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.goldDeep),
          ),
        ],
      ),
    );
  }
}

class _Earned extends StatelessWidget {
  const _Earned({required this.info});

  final InviteInfo info;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.workspace_premium_rounded, color: AppTheme.brand, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Credits you earned'), style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    const SizedBox(height: 2),
                    Text(tr('From friends you invited'), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
                  ],
                ),
              ),
              Column(
                children: <Widget>[
                  Text(
                    '${info.earned}',
                    key: const Key('invite_earned'),
                    style: AppTheme.ts(28, FontWeight.w800, color: AppTheme.midnight, height: 1.0),
                  ),
                  Text(tr('credits'), style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              _Stat(key: const Key('invite_approved'), value: info.invited, label: tr('Friends approved')),
              const SizedBox(width: 10),
              _Stat(key: const Key('invite_waiting'), value: info.waiting, label: tr('Waiting for review')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(color: AppTheme.paper, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: <Widget>[
              Text('$value', style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate600, height: 1.2)),
              ),
            ],
          ),
        ),
      );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: Text(tr('Try again'))),
            ],
          ),
        ),
      );
}
