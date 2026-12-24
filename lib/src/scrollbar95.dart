import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';

import 'globals.dart';

// The Windows 95 colors, darker than the package's general background.
const _face = Color(0xFFC0C0C0);
const _light = Color(0xFFDFDFDF);
const _shadow = Color(0xFF808080);
const _darkShadow = Color(0xFF0A0A0A);

/// A container that gives its [child] Windows 95 scrollbars.
///
/// The child does the scrolling (a [ListView], [SingleChildScrollView] and so
/// on). A bar appears on the right and/or bottom for each direction in which the
/// child has content that doesn't fit, and there are none when everything fits.
/// For both directions, nest two scroll views or use a two-dimensional one.
/// Scrolling inside text fields is ignored.
///
/// Needs a bounded width and height.
class Scrollbar95 extends StatefulWidget {
  const Scrollbar95({
    super.key,
    required this.child,
    this.thickness = 16,
    this.lineExtent = 40,
  });

  final Widget child;

  /// Width of the vertical bar and height of the horizontal one.
  final double thickness;

  /// How far one press of an arrow button scrolls.
  final double lineExtent;

  @override
  State<Scrollbar95> createState() => _Scrollbar95State();
}

/// A scroll view found inside the child, and how deeply it is nested.
class _Target {
  _Target(this.scrollable, this.depth);

  final ScrollableState scrollable;
  final int depth;
}

class _Scrollbar95State extends State<Scrollbar95> {
  final _targets = <Axis, _Target>{};
  bool _showVertical = false;
  bool _showHorizontal = false;

  /// Hides the platform's own scrollbars. Kept, so that rebuilding here doesn't
  /// rebuild the scroll views.
  late ScrollBehavior _behavior;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _behavior = ScrollConfiguration.of(context).copyWith(scrollbars: false);
  }

  @override
  void didUpdateWidget(Scrollbar95 oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The new child may no longer contain a scroll view that was there before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    final source = notification.context;
    if (source.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    final scrollable = source.findAncestorStateOfType<ScrollableState>();
    if (scrollable == null || !scrollable.position.physics.allowUserScrolling) {
      return false;
    }
    final axis = axisDirectionToAxis(notification.metrics.axisDirection);
    final current = _targets[axis];
    // In each direction, the outermost scroll view wins.
    if (current == null ||
        !current.scrollable.mounted ||
        current.scrollable == scrollable ||
        notification.depth < current.depth) {
      setState(() => _targets[axis] = _Target(scrollable, notification.depth));
    }
    return false;
  }

  ScrollPosition? _position(Axis axis) {
    final scrollable = _targets[axis]?.scrollable;
    if (scrollable == null || !scrollable.mounted) return null;
    final position = scrollable.position;
    return position.hasContentDimensions && position.hasPixels
        ? position
        : null;
  }

  static double _overflow(ScrollPosition? position) => position == null
      ? 0
      : position.maxScrollExtent - position.minScrollExtent;

  void _updateVisibility() {
    final vertical = _overflow(_position(Axis.vertical));
    final horizontal = _overflow(_position(Axis.horizontal));
    final limit = widget.thickness + 0.5;
    // Two bars can be the only reason the content doesn't fit, after the window
    // has grown. Then both go.
    if (_showVertical &&
        _showHorizontal &&
        vertical <= limit &&
        horizontal <= limit) {
      _showVertical = _showHorizontal = false;
    } else {
      _showVertical = vertical > 0.5;
      _showHorizontal = horizontal > 0.5;
    }
  }

  @override
  Widget build(BuildContext context) {
    _updateVisibility();
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: _onMetrics,
                  child: ScrollConfiguration(
                    behavior: _behavior,
                    child: widget.child,
                  ),
                ),
              ),
              if (_showVertical)
                SizedBox(
                  key: const Key('scrollbar95-vertical'),
                  width: widget.thickness,
                  child: _Bar(
                    position: _position(Axis.vertical)!,
                    thickness: widget.thickness,
                    lineExtent: widget.lineExtent,
                  ),
                ),
            ],
          ),
        ),
        if (_showHorizontal)
          SizedBox(
            height: widget.thickness,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  key: const Key('scrollbar95-horizontal'),
                  child: _Bar(
                    position: _position(Axis.horizontal)!,
                    thickness: widget.thickness,
                    lineExtent: widget.lineExtent,
                  ),
                ),
                // The corner square where the two bars meet.
                if (_showVertical)
                  SizedBox(
                    width: widget.thickness,
                    child: const ColoredBox(color: _face),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One scrollbar: an arrow button at each end and a track with a thumb.
class _Bar extends StatefulWidget {
  const _Bar({
    required this.position,
    required this.thickness,
    required this.lineExtent,
  });

  final ScrollPosition position;
  final double thickness;
  final double lineExtent;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  static const _minThumb = 8.0;

  Timer? _timer;

  /// Where the pointer is along the track.
  double _pointer = 0;

  /// Where the pointer and the content were when a thumb drag started.
  ({double pointer, double pixels})? _drag;

  ScrollPosition get _position => widget.position;
  bool get _vertical => _position.axis == Axis.vertical;
  bool get _reversed => axisDirectionIsReversed(_position.axisDirection);
  double get _range => _position.maxScrollExtent - _position.minScrollExtent;

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  /// Scrolls so that the content moves [delta] pixels down or to the right.
  void _scrollBy(double delta) =>
      _jumpTo(_position.pixels + (_reversed ? -delta : delta));

  void _jumpTo(double pixels) => _position.jumpTo(pixels
      .clamp(_position.minScrollExtent, _position.maxScrollExtent)
      .toDouble());

  /// Runs [step] now, and again and again while the button is held down.
  void _repeat(VoidCallback step) {
    _stop();
    step();
    _timer = Timer(const Duration(milliseconds: 300), () {
      _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => step());
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// The thumb's length, and its distance from the start of the track.
  (double, double) _thumb(double track) {
    if (_range <= 0 || track < _minThumb) return (0, 0);
    final viewport = _position.viewportDimension;
    final length = (track * viewport / (_range + viewport))
        .clamp(_minThumb, track)
        .toDouble();
    var fraction = ((_position.pixels - _position.minScrollExtent) / _range)
        .clamp(0.0, 1.0)
        .toDouble();
    if (_reversed) fraction = 1 - fraction;
    return (length, fraction * (track - length));
  }

  double _along(Offset offset) => _vertical ? offset.dy : offset.dx;

  void _trackDown(PointerDownEvent event, double track) {
    _pointer = _along(event.localPosition);
    final (length, start) = _thumb(track);
    if (_pointer >= start && _pointer <= start + length) {
      _drag = (pointer: _pointer, pixels: _position.pixels);
      return;
    }
    // A press beside the thumb pages toward the pointer until the thumb gets there.
    final forward = _pointer > start;
    _repeat(() {
      final (length, start) = _thumb(track);
      if (forward ? _pointer <= start + length : _pointer >= start) return;
      final page = _position.viewportDimension * 0.9;
      _scrollBy(forward ? page : -page);
    });
  }

  void _trackMove(PointerMoveEvent event, double track) {
    // The bar can disappear while the pointer is still down.
    if (!mounted) return;
    _pointer = _along(event.localPosition);
    final drag = _drag;
    if (drag == null) return;
    final travel = track - _thumb(track).$1;
    if (travel <= 0) return;
    final delta = (_pointer - drag.pointer) / travel * _range;
    _jumpTo(drag.pixels + (_reversed ? -delta : delta));
  }

  void _release() {
    _stop();
    _drag = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final length =
              _vertical ? constraints.maxHeight : constraints.maxWidth;
          final button = math.min(widget.thickness, length / 2);
          final track = length - 2 * button;
          return ListenableBuilder(
            listenable: _position,
            builder: (context, _) {
              final (thumb, start) = _thumb(track);
              return Flex(
                direction: _position.axis,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _arrow(button, _vertical ? AxisDirection.up : AxisDirection.left),
                  SizedBox(
                    width: _vertical ? null : track,
                    height: _vertical ? track : null,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (event) => _trackDown(event, track),
                      onPointerMove: (event) => _trackMove(event, track),
                      onPointerUp: (_) => _release(),
                      onPointerCancel: (_) => _release(),
                      child: CustomPaint(
                        painter: _TrackPainter(),
                        child: Stack(
                          children: [
                            if (thumb > 0)
                              Positioned(
                                top: _vertical ? start : 0,
                                bottom: _vertical ? null : 0,
                                left: _vertical ? 0 : start,
                                right: _vertical ? 0 : null,
                                height: _vertical ? thumb : null,
                                width: _vertical ? null : thumb,
                                child: const _Face(child: SizedBox.expand()),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _arrow(button, _vertical ? AxisDirection.down : AxisDirection.right),
                ],
              );
            },
          );
        },
      );

  Widget _arrow(double size, AxisDirection direction) {
    final forward = direction == AxisDirection.down ||
        direction == AxisDirection.right;
    return SizedBox(
      width: _vertical ? null : size,
      height: _vertical ? size : null,
      child: _ArrowButton(
        direction: direction,
        onDown: () => _repeat(
            () => _scrollBy(forward ? widget.lineExtent : -widget.lineExtent)),
        onUp: _stop,
      ),
    );
  }
}

class _ArrowButton extends StatefulWidget {
  const _ArrowButton({
    required this.direction,
    required this.onDown,
    required this.onUp,
  });

  final AxisDirection direction;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  State<_ArrowButton> createState() => _ArrowButtonState();
}

class _ArrowButtonState extends State<_ArrowButton> {
  bool _pressed = false;

  void _release() {
    // The bar can disappear while the pointer is still down.
    if (!mounted) return;
    widget.onUp();
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) {
          setState(() => _pressed = true);
          widget.onDown();
        },
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: _Face(
          pressed: _pressed,
          child: SizedBox.expand(
            child: CustomPaint(painter: _ArrowPainter(widget.direction)),
          ),
        ),
      );
}

/// The gray surface of the thumb and the arrow buttons: beveled, or flat with a
/// thin outline while pressed.
class _Face extends StatelessWidget {
  const _Face({required this.child, this.pressed = false});

  final Widget child;
  final bool pressed;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _FacePainter(pressed), child: child);
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.pressed);

  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = _face);

    /// Draws a one pixel frame, [inset] pixels in from the edge.
    void frame(double inset, Color topLeft, Color bottomRight) {
      final r = bounds.deflate(inset);
      if (r.width < 1 || r.height < 1) return;
      final first = Paint()..color = topLeft;
      final second = Paint()..color = bottomRight;
      canvas
        ..drawRect(Rect.fromLTWH(r.left, r.top, r.width, 1), first)
        ..drawRect(Rect.fromLTWH(r.left, r.top, 1, r.height), first)
        ..drawRect(Rect.fromLTWH(r.left, r.bottom - 1, r.width, 1), second)
        ..drawRect(Rect.fromLTWH(r.right - 1, r.top, 1, r.height), second);
    }

    if (pressed) {
      frame(0, _shadow, _shadow);
    } else {
      frame(0, _light, _darkShadow);
      frame(1, Flutter95.white, _shadow);
    }
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) =>
      oldDelegate.pressed != pressed;
}

/// The small black triangle on an arrow button.
class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.direction);

  final AxisDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final turns = switch (direction) {
      AxisDirection.up => 0,
      AxisDirection.right => 1,
      AxisDirection.down => 2,
      AxisDirection.left => 3,
    };
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(turns * math.pi / 2);
    canvas.drawPath(
      Path()
        ..moveTo(0, -2)
        ..lineTo(4, 2)
        ..lineTo(-4, 2)
        ..close(),
      Paint()..color = Flutter95.black,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) =>
      oldDelegate.direction != direction;
}

/// The checkered gray and white track.
class _TrackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = _face);
    final dots = <Offset>[
      for (var row = 0; row * 2 < size.height; row++)
        for (var column = row % 2; column * 2 < size.width; column += 2)
          Offset(column * 2 + 1, row * 2 + 1),
    ];
    canvas.drawPoints(
      PointMode.points,
      dots,
      Paint()
        ..color = Flutter95.white
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) => false;
}
