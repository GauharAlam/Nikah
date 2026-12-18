import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_store.dart';
import '../theme/app_theme.dart';

/// A member's own photo in a circle, with their initials until it loads or
/// when there is no photo. Used on the Me card and the Me tab.
class OwnAvatar extends StatefulWidget {
  const OwnAvatar({
    super.key,
    required this.name,
    required this.photo,
    required this.size,
    this.ringColor,
    this.ringWidth = 0,
  });

  final String name;

  /// The stored photo path, or null when they have no photo.
  final String? photo;
  final double size;
  final Color? ringColor;
  final double ringWidth;

  /// Download links already looked up, so the tab bar does not ask again on
  /// every rebuild.
  static final Map<String, String> _links = <String, String>{};

  @override
  State<OwnAvatar> createState() => _OwnAvatarState();
}

class _OwnAvatarState extends State<OwnAvatar> {
  String _url = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OwnAvatar old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo) _load();
  }

  Future<void> _load() async {
    final String? stored = widget.photo;
    if (stored == null || stored.isEmpty) {
      if (_url.isNotEmpty) setState(() => _url = '');
      return;
    }
    final String? known = OwnAvatar._links[stored];
    if (known != null) {
      if (known != _url) setState(() => _url = known);
      return;
    }
    try {
      final String url = await context.read<AppStore>().photoSource(stored);
      if (!url.startsWith('http')) return;
      OwnAvatar._links[stored] = url;
      if (mounted && widget.photo == stored) setState(() => _url = url);
    } on Object {
      // The initials stand in.
    }
  }

  String get _initials {
    final List<String> parts =
        widget.name.trim().split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1 || widget.size >= 48) return parts.first.characters.first.toUpperCase();
    return (parts[0].characters.first + parts[1].characters.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final Widget initials = Container(
      color: AppTheme.midnight,
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: widget.size >= 48
            ? AppTheme.serif(widget.size * 0.42, color: AppTheme.gold)
            : AppTheme.ts(widget.size * 0.38, FontWeight.w800, color: AppTheme.gold),
      ),
    );
    return Container(
      width: widget.size,
      height: widget.size,
      padding: EdgeInsets.all(widget.ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.ringColor ?? Colors.transparent,
      ),
      child: ClipOval(
        child: _url.isEmpty
            ? initials
            : Image.network(
                _url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
      ),
    );
  }
}
