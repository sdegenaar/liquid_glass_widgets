import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/wanderlust_type.dart';

/// Travel concierge chat — adapts cleanly to both Light (warm Ivory) and Dark
/// (deep Navy) appearances.
///
/// Content (the conversation) is solid, calm surfaces; the chrome around it —
/// app bar, suggestion chips, composer — is glass, matching how Apple layers
/// Liquid Glass over content.
class ConciergePage extends StatefulWidget {
  const ConciergePage({
    super.key,
    this.accent = CupertinoColors.activeBlue,
    this.hostName,
    this.stayName,
  });

  final Color accent;

  /// Optional host name when opened from a stay's "Message" button.
  final String? hostName;

  /// Optional stay name paired with [hostName].
  final String? stayName;

  @override
  State<ConciergePage> createState() => _ConciergePageState();
}

class _Message {
  const _Message(this.text, {required this.fromUser});

  final String text;
  final bool fromUser;
}

class _ConciergePageState extends State<ConciergePage> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();

  bool _voiceReplies = false;
  bool _notifications = true;
  bool _thinking = false;

  late final List<_Message> _messages = widget.hostName != null
      ? [
          _Message(
            'Hello! I’m ${widget.hostName}, your host at '
            '${widget.stayName ?? 'your stay'}. Ask me anything about '
            'transfers, private dining, or early check-in.',
            fromUser: false,
          ),
        ]
      : [
          const _Message(
            'Good evening. I can plan itineraries, book tables, arrange transfers '
            'and find the perfect stay. Where are you dreaming of?',
            fromUser: false,
          ),
          const _Message(
            'Plan three days in Kyoto for us in November.',
            fromUser: true,
          ),
          const _Message(
            'Day 1 — Arashiyama bamboo grove at dawn, then a long kaiseki lunch.\n'
            'Day 2 — Fushimi Inari before the crowds, tea ceremony in Gion.\n'
            'Day 3 — Maple viewing at Eikando, then a private onsen evening at your '
            'ryokan.\n\nShall I reserve the Maple Garden Ryokan for those dates?',
            fromUser: false,
          ),
        ];

  static const _suggestions = [
    'Best time to visit Santorini?',
    'What should I pack for Bali?',
    'Book a spa treatment',
    'Arrange an airport transfer',
    'Reserve a table in Rome',
  ];

  static const _replies = {
    'santorini': 'Late May to early October is ideal — warm sea, long golden '
        'evenings. September is quietest, and the light is at its best.',
    'pack': 'Light linen, a sarong for temples, reef-safe sunscreen and a '
        'rain shell — Bali\'s showers are brief but dramatic.',
    'spa': 'I found a 90-minute hot-stone ritual at 4:00 PM tomorrow at the '
        'resort spa. Shall I book it?',
    'transfer': 'Done — a private car will meet you at arrivals with a name '
        'board. Send me your flight number and I will track it.',
    'table': 'Roscioli has a candlelit table for two at 8:30 PM. I can hold it '
        'for 15 minutes while you decide.',
  };

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty || _thinking) return;
    HapticFeedback.selectionClick();
    _input.clear();
    setState(() {
      _messages.add(_Message(text, fromUser: true));
      _thinking = true;
    });
    _scrollToEnd();

    final lower = text.toLowerCase();
    final reply = _replies.entries
        .firstWhere(
          (e) => lower.contains(e.key),
          orElse: () => const MapEntry(
            '',
            'Lovely idea. Give me a moment and I will put together a few '
                'options tailored to you.',
          ),
        )
        .value;

    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.add(_Message(reply, fromUser: false));
      });
      _scrollToEnd();
    });
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isDark = GlassTheme.brightnessOf(context) == Brightness.dark;
    final primaryInk = CupertinoColors.label.resolveFrom(context);
    final secondaryInk = CupertinoColors.secondaryLabel.resolveFrom(context);

    return GlassScaffold(
      background:
          isDark ? NavyBackdrop(accent: widget.accent) : const IvoryBackdrop(),
      topEdgeFade: false,
      statusBarStyle:
          isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
      appBar: GlassAppBar(
        scrollController: _scroll,
        leading: GlassIconButton(
          useOwnLayer: true,
          icon: const Icon(CupertinoIcons.back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.hostName ?? 'Concierge',
              style: WanderlustType.display(
                18,
                weight: FontWeight.w700,
                color: primaryInk,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              widget.hostName != null
                  ? 'Typically replies in 5 min'
                  : 'Available 24/7',
              style: TextStyle(fontSize: 11.5, color: secondaryInk),
            ),
          ],
        ),
        actions: [
          GlassIconButton(
            useOwnLayer: true,
            icon: const Icon(CupertinoIcons.slider_horizontal_3),
            onPressed: _showSettingsSheet,
          ),
        ],
      ),
      bottomBar: Padding(
        padding: EdgeInsets.only(
          bottom: media.viewInsets.bottom > 0
              ? 8
              : (media.padding.bottom > 0 ? media.padding.bottom - 8 : 12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => GlassButton.custom(
                  useOwnLayer: true,
                  height: 44,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                  onTap: () => _send(_suggestions[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(CupertinoIcons.sparkles, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          _suggestions[i],
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassTextField(
                useOwnLayer: true,
                controller: _input,
                focusNode: _focus,
                placeholder: 'Ask your concierge…',
                shape: const LiquidRoundedSuperellipse(borderRadius: 28),
                textInputAction: TextInputAction.send,
                prefixIcon: const Icon(CupertinoIcons.mic),
                suffixIcon: Icon(
                  CupertinoIcons.arrow_up_circle_fill,
                  color: widget.accent,
                  size: 30,
                ),
                onSuffixTap: () => _send(_input.text),
                onSubmitted: _send,
              ),
            ),
          ],
        ),
      ),
      bottomBarHeight: 120,
      body: ListView.builder(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          16,
          media.padding.top + 64,
          16,
          140 + media.padding.bottom,
        ),
        itemCount: _messages.length + (_thinking ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _messages.length) return _TypingBubble(isDark: isDark);
          return _Bubble(
            message: _messages[i],
            accent: widget.accent,
            isDark: isDark,
          );
        },
      ),
    );
  }

  void _showSettingsSheet() {
    GlassModalSheet.show<void>(
      context: context,
      detents: const {GlassSheetDetent.fitted},
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback fn) {
            setSheetState(fn);
            setState(() {});
          }

          final primaryInk = CupertinoColors.label.resolveFrom(context);
          final secondaryInk =
              CupertinoColors.secondaryLabel.resolveFrom(context);

          Widget row(
            String title,
            String subtitle,
            bool value,
            ValueChanged<bool> onChanged,
          ) =>
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: primaryInk,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: secondaryInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassSwitch(
                      useOwnLayer: true,
                      value: value,
                      onChanged: onChanged,
                    ),
                  ],
                ),
              );

          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Concierge',
                            style:
                                WanderlustType.display(26, color: primaryInk),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Assistant preferences',
                            style:
                                TextStyle(fontSize: 13.5, color: secondaryInk),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GlassIconButton(
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      size: 38,
                      iconSize: 16,
                      iconColor: primaryInk,
                      semanticLabel: 'Close preferences',
                      icon: const Icon(CupertinoIcons.xmark),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                row(
                  'Spoken replies',
                  'Read answers aloud',
                  _voiceReplies,
                  (v) => update(() => _voiceReplies = v),
                ),
                row(
                  'Trip updates',
                  'Flight changes and reminders',
                  _notifications,
                  (v) => update(() => _notifications = v),
                ),
                const SizedBox(height: 14),
                GlassButton.custom(
                  useOwnLayer: true,
                  size: GlassButtonSize.large,
                  style: GlassButtonStyle.prominent,
                  tintColor: widget.accent,
                  onTap: () => Navigator.of(sheetContext).pop(),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.accent,
    required this.isDark,
  });

  final _Message message;
  final Color accent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final user = message.fromUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.8;
    final assistantBg =
        isDark ? const Color(0x14FFFFFF) : const Color(0xD9FFFFFF);
    final assistantBorder =
        isDark ? const Color(0x1AFFFFFF) : const Color(0x14000000);
    final textColor = user
        ? CupertinoColors.white
        : (isDark ? CupertinoColors.white : const Color(0xFF14171F));

    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: user ? accent : assistantBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(22),
            topRight: const Radius.circular(22),
            bottomLeft: Radius.circular(user ? 22 : 6),
            bottomRight: Radius.circular(user ? 6 : 22),
          ),
          border: user ? null : Border.all(color: assistantBorder),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontSize: 15.5,
            height: 1.42,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final baseColor = isDark ? CupertinoColors.white : const Color(0xFF14171F);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x14FFFFFF) : const Color(0xD9FFFFFF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark ? const Color(0x1AFFFFFF) : const Color(0x14000000),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Dot(baseColor, 0.9),
            const SizedBox(width: 5),
            _Dot(baseColor, 0.6),
            const SizedBox(width: 5),
            _Dot(baseColor, 0.35),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, this.opacity);

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
      ),
    );
  }
}
