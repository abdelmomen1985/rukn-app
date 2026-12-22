import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// An endlessly looping horizontal strip: [children] repeat for ever and drift at [speed] logical
/// pixels per second in the reading direction (in Arabic the stream moves rightward, like the
/// site's AnnouncementBar).
///
/// Touching the strip holds it and lets the reader swipe; it moves on shortly after they let go.
/// With «remove animations» on it stays still and can only be swiped.
class Marquee extends StatefulWidget {
  const Marquee({super.key, required this.children, this.speed = 40});

  final List<Widget> children;
  final double speed;

  @override
  State<Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> with SingleTickerProviderStateMixin {
  static const _resumeAfter = Duration(seconds: 2);

  final _scroll = ScrollController();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  Timer? _resume;
  bool _held = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) {
      _ticker.stop();
    } else if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    // Capped, so coming back from a covered screen does not make the strip jump.
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    if (_held || !_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.offset + widget.speed * dt);
  }

  void _hold() {
    _resume?.cancel();
    _held = true;
  }

  void _release() {
    _resume?.cancel();
    _resume = Timer(_resumeAfter, () => _held = false);
  }

  @override
  void dispose() {
    _resume?.cancel();
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.children.isEmpty) return const SizedBox.shrink();
    // The strip scrolls every frame: keep that from the page's own scroll listeners.
    return NotificationListener<ScrollNotification>(
      onNotification: (_) => true,
      child: Listener(
        onPointerDown: (_) => _hold(),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        // The content dissolves into the edges instead of being cut by them.
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            colors: const [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
            stops: [0, 20 / rect.width.clamp(80, double.infinity), 1 - 20 / rect.width.clamp(80, double.infinity), 1],
          ).createShader(rect),
          child: ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            itemBuilder: (_, i) => widget.children[i % widget.children.length],
          ),
        ),
      ),
    );
  }
}
