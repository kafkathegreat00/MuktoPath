import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'extract.dart';
import 'cute_font.dart';
import 'fonts.dart';
import 'app_fonts.dart';

Future<void> _loadFont(String family, String b64) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(
        ByteData.sublistView(Uint8List.fromList(base64Decode(b64)))));
  await loader.load();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    _loadFont('Lora', loraBase64),
    _loadFont('Fredoka', fredokaBase64),
    _loadFont('JetBrainsMono', jetbrainsMonoBase64),
    _loadFont('Baloo', baloo2Base64),
    _loadFont('Poppins', poppinsBase64),
    _loadFont('Playfair', playfairBase64),
    _loadFont('SpaceGrotesk', spaceGroteskBase64),
    _loadFont('HindSiliguri', hindSiliguriBase64),
    _loadFont('Comfortaa', comfortaaBase64),
  ]);
  runApp(const MuktoPathApp());
}

// Reading fonts the user can pick (Settings + reader sheet).
const readFonts = <(String, String?)>[
  ('Serif', 'serif'),
  ('Lora', 'Lora'),
  ('Sans', null),
  ('Rounded', 'Fredoka'),
  ('Cute', 'Baloo'),
  ('Mono', 'JetBrainsMono'),
  ('Poppins', 'Poppins'),
  ('Playfair', 'Playfair'),
  ('Grotesk', 'SpaceGrotesk'),
  ('Bangla', 'HindSiliguri'),
  ('Comfort', 'Comfortaa'),
];
// Whole-app UI font choices (Customize page). Null family = system sans.
const appFonts = <(String, String?)>[
  ('Serif', 'serif'),
  ('Sans', null),
  ('Lora', 'Lora'),
  ('Poppins', 'Poppins'),
  ('Playfair', 'Playfair'),
  ('Grotesk', 'SpaceGrotesk'),
  ('Rounded', 'Fredoka'),
  ('Cute', 'Baloo'),
  ('Comfort', 'Comfortaa'),
  ('Bangla', 'HindSiliguri'),
  ('Mono', 'JetBrainsMono'),
];
final appFontNotifier = ValueNotifier<String?>('serif');
String? fontFamilyOf(String name) =>
    readFonts.firstWhere((f) => f.$1 == name, orElse: () => readFonts.first).$2;

// Accent colour customization (whole app repaints on change).
const accentChoices = <(String, Color)>[
  ('Ember', Color(0xFFC75B2B)),
  ('Teal', Color(0xFF0E7C7B)),
  ('Forest', Color(0xFF3E7C4F)),
  ('Plum', Color(0xFF7C4D8C)),
  ('Crimson', Color(0xFFB23A48)),
  ('Indigo', Color(0xFF3D5AFE)),
];
final accentNotifier = ValueNotifier<Color>(accentChoices.first.$2);
Color get orange => accentNotifier.value;

const cream = Color(0xFFF6F1E7);
const paper = Color(0xFFFBF7EE);
const espresso = Color(0xFF2A1D13);
const sepiaBg = Color(0xFFF1E4C8);
const darkBg = Color(0xFF171310);
const darkPaper = Color(0xFF221A14);
const muted = Color(0xFF6E5A4E);

enum ReadTheme { light, sepia, dark }

// ---- 60fps.design motion system (whole app) ----
// Spring physics, morph, stagger, origin-aware, 200-300ms, exit faster, never linear.
const spring = Cubic(0.34, 1.56, 0.64, 1); // overshoot settle
const springSoft = Cubic(0.22, 1.2, 0.36, 1);
const easeOut = Cubic(0.22, 1, 0.36, 1);
const easeIn = Cubic(0.55, 0, 1, 0.45);
const dMicro = Duration(milliseconds: 160);
const dStd = Duration(milliseconds: 280);
const dExit = Duration(milliseconds: 180);

class StaggerIn extends StatelessWidget {
  final int index; final int delayMs; final Widget child;
  const StaggerIn({super.key, this.index=0, this.delayMs=0, required this.child});
  @override Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin:0,end:1),
    duration: Duration(milliseconds: delayMs + 380 + (index.clamp(0,12)*55)),
    curve: Interval(
        delayMs / (delayMs + 380 + (index.clamp(0,12)*55)), 1,
        curve: springSoft),
    builder: (_,t,child)=>Opacity(opacity:t.clamp(0,1),
      child: Transform.translate(offset: Offset(0, 18*(1-t)),
        child: Transform.scale(scale: .97+.03*t, child: child))),
    child: child);
}

class SuccessToast extends StatelessWidget {
  final String text; const SuccessToast(this.text,{super.key});
  @override Widget build(BuildContext context)=>TweenAnimationBuilder<double>(
    tween:Tween(begin:0,end:1),duration:dStd,curve:spring,
    builder:(_,t,child)=>Transform.translate(offset:Offset(0,24*(1-t)),
      child:Opacity(opacity:t.clamp(0,1),child:child)),
    child: Container(margin:const EdgeInsets.all(16),padding:const EdgeInsets.symmetric(horizontal:16,vertical:13),
      decoration:BoxDecoration(color:espresso,borderRadius:BorderRadius.circular(999)),
      child:Row(mainAxisSize:MainAxisSize.min,children:[
        Container(width:24,height:24,decoration:BoxDecoration(color:orange,shape:BoxShape.circle),
          child:const Center(child:AnimCheck(true,size:15))),
        const SizedBox(width:9),
        Flexible(child:Text(text,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:cream,fontWeight:FontWeight.w700))),
      ])));
}
void showSuccess(BuildContext c,String text){
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:SuccessToast(text),
    backgroundColor:Colors.transparent,elevation:0,behavior:SnackBarBehavior.floating,
    duration:const Duration(milliseconds:1800)));
}

class ShimmerBox extends StatefulWidget{final double h;const ShimmerBox({super.key,this.h=72});
 @override State<ShimmerBox> createState()=>_ShimmerState();}
class _ShimmerState extends State<ShimmerBox> with SingleTickerProviderStateMixin{
 late final AnimationController c=AnimationController(vsync:this,duration:const Duration(milliseconds:1100))..repeat();
 @override void dispose(){c.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AnimatedBuilder(animation:c,builder:(_,__)=>Container(
   height:widget.h,margin:const EdgeInsets.only(bottom:10),
   decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),
     gradient:LinearGradient(begin:Alignment(-1+2*c.value,0),end:Alignment(1+2*c.value,0),
       colors:[paper,cream,paper]))));}


// ---- Smooth side swipe page transition ----
// Clean horizontal slide only: new page glides in from the right,
// old page parallaxes left a little and dims, soft shadow on the
// leading edge. No scale, no squash, no overshoot — the page never
// distorts, it just swipes.
const swipeCurve = Cubic(0.32, 0.72, 0.0, 1.0); // iOS-like glide

class SwipeTransitionsBuilder extends PageTransitionsBuilder {
  const SwipeTransitionsBuilder();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondaryAnimation,
      Widget child) =>
      _SwipePage(animation: animation, secondary: secondaryAnimation, child: child);
}

class _SwipePage extends StatelessWidget {
  final Animation<double> animation, secondary;
  final Widget child;
  const _SwipePage({required this.animation, required this.secondary, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([animation, secondary]),
        builder: (_, __) {
          final t = swipeCurve.transform(animation.value.clamp(0.0, 1.0));
          final sec = swipeCurve.transform(secondary.value.clamp(0.0, 1.0));
          final w = MediaQuery.sizeOf(context).width;
          // incoming: full-width slide from the right; covered: parallax left
          final dx = (1 - t) - 0.25 * sec;
          return Stack(children: [
            Transform.translate(
              offset: Offset(dx * w, 0),
              child: child,
            ),
            // soft shadow on the leading edge while sliding
            if (t > 0 && t < 1)
              Positioned(
                left: (1 - t) * w - 28, top: 0, bottom: 0, width: 28,
                child: IgnorePointer(child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(
                    colors: [Colors.black.withValues(alpha: 0),
                             Colors.black.withValues(alpha: .14)])),
                )),
              ),
            // dim when another page covers this one
            if (sec > 0)
              Positioned.fill(child: IgnorePointer(
                child: ColoredBox(color: Colors.black.withValues(alpha: .16 * sec)))),
          ]);
        },
      );
}

PageRoute<T> springRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 360),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, sec, child) =>
          _SwipePage(animation: a, secondary: sec, child: child),
    );

// ---- Visual elements: Swiss grid, dots, ghost type, shapes ----
class SwissBackdrop extends StatelessWidget {
  final String ghost;
  const SwissBackdrop({super.key, this.ghost = 'Path'});
  @override
  Widget build(BuildContext context) => IgnorePointer(child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _GridPainter())),
        Positioned(right: -28, top: 64,
          child: Text(ghost, style: TextStyle(fontSize: 150, height: 1,
              fontWeight: FontWeight.w800,
              color: espresso.withValues(alpha: .045)))),
        // Decorative ring stays in the background, behind the title,
        // soft and partly off-screen so it never covers the text.
        Positioned(right: -22, top: 92,
          child: Container(width: 84, height: 84,
            decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: orange.withValues(alpha: .16), width: 2)))),
        Positioned(right: 34, top: 128,
          child: Container(width: 9, height: 9,
            decoration: BoxDecoration(
                color: orange.withValues(alpha: .45),
                shape: BoxShape.circle))),
      ]));
}
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final dot = Paint()..color = espresso.withValues(alpha: .10);
    for (double x = 24; x < s.width; x += 28) {
      for (double y = 24; y < s.height; y += 28) {
        c.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
    final line = Paint()..color = espresso.withValues(alpha: .05)..strokeWidth = 1;
    c.drawLine(Offset(s.width * .72, 0), Offset(s.width * .72, s.height), line);
  }
  @override
  bool shouldRepaint(_) => false;
}

class SectionHead extends StatelessWidget {
  final String no, title;
  final Widget? trailing;
  const SectionHead(this.no, this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14, top: 4),
        child: Row(children: [
          Text(no, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
              color: orange, letterSpacing: 1.5)),
          const SizedBox(width: 10),
          Flexible(child: Text(title, maxLines: 1, softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
              color: espresso, letterSpacing: -.4))),
          const SizedBox(width: 14),
          Expanded(child: Container(height: 1, color: espresso.withValues(alpha: .14))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, body;
  const EmptyState(this.icon, this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => StaggerIn(child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 36),
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(24),
          border: Border.all(color: espresso.withValues(alpha: .08))),
        child: Column(children: [
          SizedBox(width: 96, height: 76, child: Stack(alignment: Alignment.center, children: [
            Transform.rotate(angle: -.16, child: Container(width: 58, height: 72,
              decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(10),
                border: Border.all(color: espresso.withValues(alpha: .14))))),
            Transform.rotate(angle: .12, child: Container(width: 58, height: 72,
              decoration: BoxDecoration(color: orange.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: orange.withValues(alpha: .4))))),
            Container(width: 56, height: 56,
              decoration: const BoxDecoration(color: espresso, shape: BoxShape.circle),
              child: Icon(icon, color: orange, size: 27)),
          ])),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800,
                  color: espresso, letterSpacing: -.3)),
          const SizedBox(height: 7),
          Text(body, textAlign: TextAlign.center,
              style: const TextStyle(color: muted, height: 1.55, fontSize: 14)),
        ]),
      ));
}

class PageHead extends StatelessWidget {
  final String eyebrow, title, sub;
  const PageHead(this.eyebrow, this.title, this.sub, {super.key});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 26, height: 3, color: orange),
            const SizedBox(width: 9),
            Text(eyebrow, style: TextStyle(fontSize: 11, letterSpacing: 2.6,
                fontWeight: FontWeight.w800, color: orange)),
          ]),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 38, height: 1.05,
              fontWeight: FontWeight.w800, color: espresso, letterSpacing: -1)),
          const SizedBox(height: 8),
          Text(sub, style: const TextStyle(color: muted, height: 1.55, fontSize: 15)),
        ]);
}


class Prefs {
  final Map<String, dynamic> _m;
  Prefs(this._m);
  static const _ch = MethodChannel('muktopath/native');
  static Future<Prefs> load() async {
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('prefsAll');
      return Prefs(r ?? {});
    } catch (_) {
      return Prefs({});
    }
  }
  void _set(String k, dynamic v) {
    _m[k] = v;
    _ch.invokeMethod('prefsSet', {'key': k, 'value': v}).catchError((_) => null);
  }
  List<String>? getStringList(String k) =>
      (_m[k] as List?)?.map((e) => e.toString()).toList();
  Future<bool> setStringList(String k, List<String> v) async { _set(k, v); return true; }
  double? getDouble(String k) => (_m[k] as num?)?.toDouble();
  Future<bool> setDouble(String k, double v) async { _set(k, v); return true; }
  int? getInt(String k) => (_m[k] as num?)?.toInt();
  Future<bool> setInt(String k, int v) async { _set(k, v); return true; }
  bool? getBool(String k) => _m[k] as bool?;
  Future<bool> setBool(String k, bool v) async { _set(k, v); return true; }
  String? getString(String k) => _m[k] as String?;
  Future<bool> setString(String k, String v) async { _set(k, v); return true; }
}

const nativeCh = MethodChannel('muktopath/native');

class Store {
  static late Prefs p;
  static Future<void> init() async => p = await Prefs.load();
  static List<Map<String, dynamic>> list(String k) => (p.getStringList(k) ?? [])
      .map((s) => Map<String, dynamic>.from(jsonDecode(s)))
      .toList();
  static Future<void> setList(String k, List<Map<String, dynamic>> v) =>
      p.setStringList(k, v.map(jsonEncode).toList());
}

class MuktoPathApp extends StatefulWidget {
  const MuktoPathApp({super.key});
  @override
  State<MuktoPathApp> createState() => _AppState();
}

class _AppState extends State<MuktoPathApp> {
  bool ready = false;
  bool onboarded = true;
  @override
  void initState() {
    super.initState();
    accentNotifier.addListener(() { if (mounted) setState(() {}); });
    appFontNotifier.addListener(() { if (mounted) setState(() {}); });
    Store.init().then((_) {
      final ai = Store.p.getInt('accent') ?? 0;
      if (ai >= 0 && ai < accentChoices.length) {
        accentNotifier.value = accentChoices[ai].$2;
      }
      final af = Store.p.getString('appFont') ?? 'Serif';
      appFontNotifier.value =
          appFonts.firstWhere((f) => f.$1 == af, orElse: () => appFonts.first).$2;
      setState(() { ready = true; onboarded = Store.p.getBool('onboarded') ?? false; });
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Path',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: cream,
          colorScheme: ColorScheme.fromSeed(seedColor: orange, surface: paper),
          fontFamily: appFontNotifier.value,
          pageTransitionsTheme: const PageTransitionsTheme(builders: {
            TargetPlatform.android: SwipeTransitionsBuilder(),
            TargetPlatform.iOS: SwipeTransitionsBuilder(),
          }),
        ),
        home: ready
            ? (onboarded ? const HomePage() : OnboardingPage(onDone: () => setState(() => onboarded = true)))
            : Scaffold(
                body: Center(child: CircularProgressIndicator(color: orange))),
      );
}

class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: espresso, borderRadius: BorderRadius.circular(size * .26)),
        child: CustomPaint(painter: _LogoPainter()),
      );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 24;
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(5 * u, 6.5 * u, 11 * u, 14 * u),
            Radius.circular(2.2 * u)),
        Paint()..color = cream.withValues(alpha: .38));
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(8 * u, 4 * u, 11 * u, 14 * u),
            Radius.circular(2.2 * u)),
        Paint()..color = cream);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(15 * u, 4 * u, 2.6 * u, 14 * u),
            Radius.circular(1.3 * u)),
        Paint()..color = orange);
  }

  @override
  bool shouldRepaint(_) => false;
}

// ---- Home motion graphics (After Effects style, demo approved) ----
// No logo, no seal, nothing above the title. The title plays as a
// sequence: "Read any" slides in behind an orange wipe bar, then
// "Medium article," slides in from the other side, then the accent
// line lands and keeps rotating phrases with a hand-drawn underline.
class _RiseIn extends StatefulWidget {
  final int delayMs;
  final Widget child;
  const _RiseIn({required this.delayMs, required this.child});
  @override
  State<_RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<_RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.delayMs + 620));
  @override
  void initState() {
    super.initState();
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      c.value = 1;
    } else {
      c.forward();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.delayMs + 620;
    final anim = CurvedAnimation(
        parent: c,
        curve: Interval(widget.delayMs / total, 1, curve: springSoft));
    return AnimatedBuilder(
        animation: anim,
        builder: (_, child) {
          final t = anim.value;
          return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                  offset: Offset(0, 34 * (1 - t)),
                  child: Transform.scale(
                      scale: .965 + .035 * t, child: child)));
        },
        child: widget.child);
  }
}

double _textWidth(BuildContext context, String text, TextStyle style) {
  // Measure with the inherited style merged in: the rendered Text picks
  // up the theme/app font, so measuring the bare style clips the line.
  final merged = DefaultTextStyle.of(context).style.merge(style);
  final tp = TextPainter(
      text: TextSpan(text: text, style: merged),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1)
    ..layout();
  return tp.width + 2;
}

class _WipeLine extends StatelessWidget {
  final String text;
  final TextStyle style;
  final double t; // 0..1 reveal
  final bool fromRight;
  const _WipeLine(this.text, this.style, this.t, {this.fromRight = false});
  @override
  Widget build(BuildContext context) {
    final reveal = t.clamp(0.0, 1.0);
    final tw = _textWidth(context, text, style);
    final lh = (style.fontSize ?? 16) * (style.height ?? 1.1);
    final barX = fromRight ? tw * (1 - reveal) - 3 : tw * reveal - 3;
    return SizedBox(
        width: tw,
        height: lh,
        child: Stack(clipBehavior: Clip.none, children: [
          ClipRect(
              child: Align(
                  alignment:
                      fromRight ? Alignment.centerRight : Alignment.centerLeft,
                  widthFactor: reveal == 0 ? 0.001 : reveal,
                  child: SizedBox(
                      width: tw,
                      child: Transform.translate(
                          offset: Offset(
                              (fromRight ? 46 : -46) * (1 - reveal), 0),
                          child: Text(text,
                              maxLines: 1,
                              softWrap: false,
                              style: style))))),
          if (reveal > 0 && reveal < 1)
            Positioned(
                left: barX,
                top: 3,
                bottom: 3,
                width: 6,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: orange,
                        borderRadius: BorderRadius.circular(3)))),
        ]));
  }
}

class _UnderlinePainter extends CustomPainter {
  final double t;
  _UnderlinePainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = orange
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final w = s.width * t.clamp(0.0, 1.0);
    final path = Path()..moveTo(1, s.height * .62);
    // gentle hand-drawn wave, drawn left to right
    for (double x = 1; x <= w; x += 4) {
      path.lineTo(x, s.height * .62 + math.sin(x / 26) * 1.6);
    }
    c.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.t != t;
}

class MotionTitle extends StatefulWidget {
  final int delayMs;
  const MotionTitle({super.key, this.delayMs = 0});
  @override
  State<MotionTitle> createState() => _MotionTitleState();
}

class _MotionTitleState extends State<MotionTitle>
    with SingleTickerProviderStateMixin {
  static const phrases = ['wall-free.', 'no paywall.', 'just the words.'];
  late final AnimationController intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1550));
  Timer? rotate;
  Timer? startDelay;
  int phrase = 0;
  bool get reduced => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    if (reduced) {
      intro.value = 1;
    } else {
      if (widget.delayMs > 0) {
        startDelay = Timer(Duration(milliseconds: widget.delayMs), () {
          if (mounted) intro.forward();
        });
      } else {
        intro.forward();
      }
      rotate = Timer.periodic(const Duration(milliseconds: 2600), (_) {
        if (mounted) setState(() => phrase = (phrase + 1) % phrases.length);
      });
    }
  }

  @override
  void dispose() {
    rotate?.cancel();
    startDelay?.cancel();
    intro.dispose();
    super.dispose();
  }

  double _seg(double begin, double end) =>
      Interval(begin, end, curve: Curves.easeOutCubic)
          .transform(intro.value);

  @override
  Widget build(BuildContext context) {
    const titleStyle = TextStyle(
        fontSize: 40,
        height: 1.12,
        letterSpacing: -.9,
        fontWeight: FontWeight.w800,
        color: espresso);
    final accentStyle = TextStyle(
        fontSize: 40,
        height: 1.12,
        letterSpacing: -.9,
        fontWeight: FontWeight.w800,
        color: orange);
    return AnimatedBuilder(
        animation: intro,
        builder: (_, __) {
          final accentT = _seg(.52, .86);
          return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _WipeLine('Read any', titleStyle, _seg(0, .38)),
                _WipeLine('Medium article,', titleStyle, _seg(.26, .64),
                    fromRight: true),
                Opacity(
                    opacity: accentT.clamp(0.0, 1.0),
                    child: Transform.translate(
                        offset: Offset(0, 26 * (1 - accentT)),
                        child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 460),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (cur, prev) => Stack(
                                alignment: Alignment.centerLeft,
                                children: [...prev, if (cur != null) cur]),
                            transitionBuilder: (child, anim) =>
                                AnimatedBuilder(
                                    animation: anim,
                                    builder: (_, ch) {
                                      final v = anim.value;
                                      final incoming =
                                          (child.key as ValueKey).value ==
                                              phrase;
                                      // Outgoing leaves first, incoming
                                      // arrives after: no readable overlap.
                                      final op = incoming
                                          ? ((v - .45) / .55).clamp(0.0, 1.0)
                                          : ((v - .45) / .55).clamp(0.0, 1.0);
                                      return Opacity(
                                          opacity: op,
                                          child: Transform.translate(
                                              offset: Offset(
                                                  0,
                                                  incoming
                                                      ? 30 * (1 - v)
                                                      : -30 * (1 - v)),
                                              child: ch));
                                    },
                                    child: child),
                            child: _AccentPhrase(phrases[phrase],
                                accentStyle,
                                key: ValueKey(phrase))))),
              ]));
        });
  }
}

class _AccentPhrase extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _AccentPhrase(this.text, this.style, {super.key});
  @override
  Widget build(BuildContext context) {
    final tw = _textWidth(context, text, style);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(text, maxLines: 1, softWrap: false, style: style),
      TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => CustomPaint(
              size: Size(tw, 9), painter: _UnderlinePainter(t))),
    ]);
  }
}

// "Today's reading" card: springs in, title letters pop one by one,
// the moon spins in and sways, numbers roll up, labels track in.
class TodayCard extends StatefulWidget {
  const TodayCard({super.key});
  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard>
    with TickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1750));
  late final AnimationController sway = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  bool get reduced => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    if (reduced) {
      c.value = 1;
    } else {
      c.forward();
      sway.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    c.dispose();
    sway.dispose();
    super.dispose();
  }

  double _seg(double begin, double end, [Curve curve = Curves.easeOutCubic]) =>
      Interval(begin.clamp(0.0, 1.0), end.clamp(0.0, 1.0), curve: curve)
          .transform(c.value);

  Widget _stat(int value, String label, double start) {
    final roll = _seg(start, start + .34);
    final shown = (value * roll).round();
    return Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$shown',
          style: const TextStyle(
              fontSize: 27, fontWeight: FontWeight.w800, color: cream)),
      const SizedBox(height: 2),
      Opacity(
          opacity: roll.clamp(0.0, 1.0),
          child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 3.2 - 1.8 * roll,
                      fontWeight: FontWeight.w700,
                      color: orange)))),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final saved = Store.list('bookmarks').length;
    final notes = Store.list('notes').length;
    final hls = Store.list('highlights').length;
    const title = "Today's reading";
    return AnimatedBuilder(
        animation: Listenable.merge([c, sway]),
        builder: (_, __) {
          final cardT = _seg(.42, .82, springSoft);
          final moonT = _seg(.55, .9, spring);
          return Opacity(
              opacity: cardT.clamp(0.0, 1.0),
              child: Transform.translate(
                  offset: Offset(0, 42 * (1 - cardT)),
                  child: Transform.scale(
                      scale: .95 + .05 * cardT,
                      child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                          decoration: BoxDecoration(
                              color: espresso,
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                    color: espresso.withValues(alpha: .22),
                                    blurRadius: 30,
                                    offset: const Offset(0, 14))
                              ]),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Transform.rotate(
                                      angle: -1.5 * (1 - moonT) +
                                          (reduced
                                              ? 0
                                              : math.sin(sway.value *
                                                      math.pi *
                                                      2) *
                                                  .14),
                                      child: Transform.scale(
                                          scale: moonT.clamp(0.0, 1.2),
                                          child: Icon(
                                              Icons.nightlight_round,
                                              color: orange,
                                              size: 21))),
                                  const SizedBox(width: 9),
                                  // letters pop in one by one
                                  Expanded(child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                    for (int i = 0; i < title.length; i++)
                                      Builder(builder: (_) {
                                        final lt = _seg(
                                            .56 + i * .018,
                                            .56 + i * .018 + .16,
                                            spring);
                                        return Opacity(
                                            opacity: lt.clamp(0.0, 1.0),
                                            child: Transform.translate(
                                                offset:
                                                    Offset(0, 9 * (1 - lt)),
                                                child: Transform.scale(
                                                    scale: .4 + .6 * lt,
                                                    child: Text(title[i],
                                                        style: const TextStyle(
                                                            fontSize: 17,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: cream)))));
                                      })
                                          ]))),
                                  Container(
                                      width: 9,
                                      height: 9,
                                      decoration: BoxDecoration(
                                          color: orange,
                                          shape: BoxShape.circle)),
                                ]),
                                const SizedBox(height: 16),
                                Row(children: [
                                  _stat(saved, 'SAVED', .62),
                                  _stat(hls, 'HIGHLIGHTS', .68),
                                  _stat(notes, 'NOTES', .74),
                                ]),
                              ])))));
        });
  }
}

// Paste card: the hint types itself with a blinking caret until the
// field has text or focus; the Read button jelly-pops in and
// squashes under the finger.
class PasteCard extends StatefulWidget {
  final TextEditingController ctrl;
  final bool loading;
  final VoidCallback onPaste;
  final VoidCallback onRead;
  const PasteCard(
      {super.key,
      required this.ctrl,
      required this.loading,
      required this.onPaste,
      required this.onRead});
  @override
  State<PasteCard> createState() => _PasteCardState();
}

class _PasteCardState extends State<PasteCard>
    with SingleTickerProviderStateMixin {
  static const hint = 'https://medium.com/...';
  final focus = FocusNode();
  Timer? typer;
  int chars = 0;
  int hold = 0;
  late final AnimationController caret = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 530));
  bool get reduced => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    focus.addListener(_refresh);
    widget.ctrl.addListener(_refresh);
    if (reduced) {
      chars = hint.length;
      caret.value = 1;
    } else {
      caret.repeat(reverse: true);
      typer = Timer.periodic(const Duration(milliseconds: 95), (_) {
        if (!mounted) return;
        setState(() {
          if (chars < hint.length) {
            chars++;
          } else if (hold < 16) {
            hold++;
          } else {
            chars = 0;
            hold = 0;
          }
        });
      });
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    typer?.cancel();
    caret.dispose();
    focus.removeListener(_refresh);
    widget.ctrl.removeListener(_refresh);
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showHint = widget.ctrl.text.isEmpty && !focus.hasFocus;
    return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                  color: espresso.withValues(alpha: .10),
                  blurRadius: 28,
                  offset: const Offset(0, 12))
            ],
            border: Border.all(color: espresso.withValues(alpha: .12))),
        child: Column(children: [
          Stack(children: [
            TextField(
                controller: widget.ctrl,
                focusNode: focus,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                    hintText: '',
                    prefixIcon: Icon(Icons.link, color: orange),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14)),
                onSubmitted: (_) => widget.onRead()),
            if (showHint)
              Positioned(
                  left: 48,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                      child: Row(children: [
                    Text(hint.substring(0, chars),
                        style: TextStyle(
                            fontSize: 16,
                            color: muted.withValues(alpha: .75))),
                    AnimatedBuilder(
                        animation: caret,
                        builder: (_, __) => Opacity(
                            opacity: caret.value < .5 ? 0 : 1,
                            child: Container(
                                width: 2,
                                height: 19,
                                margin: const EdgeInsets.only(left: 1),
                                color: orange))),
                  ]))),
          ]),
          Row(children: [
            Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        onPressed: widget.onPaste,
                        icon: const Icon(Icons.content_paste,
                            size: 18, color: espresso),
                        label: const Text('Paste link',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(color: espresso))))),
            const Spacer(),
            _JellyReadButton(loading: widget.loading, onTap: widget.onRead),
          ]),
        ]));
  }
}

class _JellyReadButton extends StatefulWidget {
  final bool loading;
  final VoidCallback onTap;
  const _JellyReadButton({required this.loading, required this.onTap});
  @override
  State<_JellyReadButton> createState() => _JellyReadButtonState();
}

class _JellyReadButtonState extends State<_JellyReadButton>
    with SingleTickerProviderStateMixin {
  bool down = false;
  late final AnimationController pop = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1900));
  @override
  void initState() {
    super.initState();
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      pop.value = 1;
    } else {
      pop.forward();
    }
  }

  @override
  void dispose() {
    pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final popT = Interval(.68, 1, curve: Curves.elasticOut)
        .transform(pop.value);
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.loading
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap();
              },
        onTapDown: (_) => setState(() => down = true),
        onTapUp: (_) => setState(() => down = false),
        onTapCancel: () => setState(() => down = false),
        child: AnimatedBuilder(
            animation: pop,
            builder: (_, child) => Transform.scale(
                scale: .55 + .45 * popT, child: child),
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: spring,
                transformAlignment: Alignment.center,
                transform: Matrix4.identity()
                  ..scaleByDouble(
                      down ? 1.07 : 1.0, down ? .88 : 1.0, 1, 1),
                child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 26, vertical: 14),
                    decoration: BoxDecoration(
                        color: orange,
                        borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (widget.loading)
                        const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: cream))
                      else
                        const Icon(Icons.arrow_forward,
                            size: 18, color: cream),
                      const SizedBox(width: 8),
                      Text(widget.loading ? 'Opening…' : 'Read',
                          style: const TextStyle(
                              color: cream,
                              fontWeight: FontWeight.w700,
                              fontSize: 16)),
                    ])))));
  }
}
class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Press({super.key, required this.child, this.onTap});
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap == null ? null : () {
          HapticFeedback.selectionClick();
          widget.onTap!();
        },
        onTapDown: (_) => setState(() => down = true),
        onTapUp: (_) => setState(() => down = false),
        onTapCancel: () => setState(() => down = false),
        child: AnimatedContainer(
            duration: dMicro,
            curve: spring,
            transformAlignment: Alignment.center,
            transform: Matrix4.identity()
              ..scaleByDouble(down ? .97 : 1.0, down ? .97 : 1.0, 1, 1),
            child: widget.child),
      );
}


// ---- animate-ui style animated icons (style recreated in Flutter) ----
// Line icons that animate on select/tap: book opens, bookmark fills and
// drops, note lines draw in, gear rotates, marker sweeps, list staggers.
enum AnimIconKind { book, bookmark, note, gear, highlight, list, text, compass }

class AnimIcon extends StatelessWidget {
  final AnimIconKind kind;
  final Color color;
  final double size;
  final bool active;
  final int tick;
  const AnimIcon(this.kind,
      {super.key, required this.color, this.size = 24,
      this.active = false, this.tick = 0});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey('$kind-$active-$tick'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 480),
        curve: springSoft,
        builder: (_, t, __) {
          final pose = active ? t : 1 - t;
          return CustomPaint(
              size: Size.square(size),
              painter: _AnimIconPainter(kind, color, pose, t));
        },
      );
}

class _AnimIconPainter extends CustomPainter {
  final AnimIconKind kind;
  final Color color;
  final double pose; // 0 = rest/inactive, 1 = active (may overshoot)
  final double t;
  _AnimIconPainter(this.kind, this.color, this.pose, this.t);
  Paint get stroke => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint get fill => Paint()..color = color;

  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 24;
    c.save();
    c.scale(u);
    final p = pose.clamp(-.2, 1.2);
    switch (kind) {
      case AnimIconKind.book:
        // pages spread open as pose grows
        final spread = 3 + 5 * p;
        final lift = 2.5 * p;
        final left = Path()
          ..moveTo(12, 6 - lift)
          ..cubicTo(9, 4.5 - lift, 5.5, 4.5, 12 - spread - 1, 5.5)
          ..lineTo(12 - spread - 1, 18.5)
          ..cubicTo(6, 17.8, 9.5, 18, 12, 19.5 - lift)
          ..close();
        final right = Path()
          ..moveTo(12, 6 - lift)
          ..cubicTo(15, 4.5 - lift, 18.5, 4.5, 12 + spread + 1, 5.5)
          ..lineTo(12 + spread + 1, 18.5)
          ..cubicTo(18, 17.8, 14.5, 18, 12, 19.5 - lift)
          ..close();
        c.drawPath(left, stroke);
        c.drawPath(right, stroke);
        c.drawLine(Offset(12, 6 - lift), Offset(12, 19.5 - lift), stroke);
        if (p > .15) {
          final a = ((p - .15) / .85).clamp(0.0, 1.0);
          final lp = Paint()
            ..color = color.withValues(alpha: a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round;
          c.drawLine(const Offset(6.2, 9), Offset(6.2 + 3.4 * a, 9.4), lp);
          c.drawLine(const Offset(6.2, 12.4), Offset(6.2 + 3.4 * a, 12.8), lp);
          c.drawLine(Offset(17.8 - 3.4 * a, 9.4), const Offset(17.8, 9), lp);
          c.drawLine(Offset(17.8 - 3.4 * a, 12.8), const Offset(17.8, 12.4), lp);
        }
      case AnimIconKind.bookmark:
        final drop = (1 - p) * -2.2;
        final pop = 1 + .14 * math.sin(t * math.pi);
        c.translate(12, 12 + drop);
        c.scale(pop);
        c.translate(-12, -12);
        final ribbon = Path()
          ..moveTo(7, 4)
          ..lineTo(17, 4)
          ..lineTo(17, 20)
          ..lineTo(12, 15.8)
          ..lineTo(7, 20)
          ..close();
        if (p > 0) {
          c.drawPath(ribbon,
              Paint()..color = color.withValues(alpha: p.clamp(0.0, 1.0)));
        }
        c.drawPath(ribbon, stroke);
      case AnimIconKind.note:
        final page = Path()
          ..moveTo(6, 3.5)
          ..lineTo(14.5, 3.5)
          ..lineTo(18.5, 7.5)
          ..lineTo(18.5, 20.5)
          ..lineTo(6, 20.5)
          ..close();
        c.drawPath(page, stroke);
        final fold = Path()
          ..moveTo(14.5, 3.5)
          ..lineTo(14.5, 7.5)
          ..lineTo(18.5, 7.5);
        c.drawPath(fold, stroke);
        for (int i = 0; i < 3; i++) {
          final lp = ((p * 1.5) - i * .28).clamp(0.0, 1.0);
          if (lp <= 0) continue;
          final y = 11.5 + i * 3.4;
          c.drawLine(Offset(9, y), Offset(9 + (i == 2 ? 4.2 : 6.4) * lp, y),
              stroke..strokeWidth = 1.8);
        }
      case AnimIconKind.gear:
        c.translate(12, 12);
        c.rotate(p * math.pi / 2);
        c.translate(-12, -12);
        for (int i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final inner = Offset(12 + 5.6 * math.cos(a), 12 + 5.6 * math.sin(a));
          final outer = Offset(12 + 8.4 * math.cos(a), 12 + 8.4 * math.sin(a));
          c.drawLine(inner, outer, stroke..strokeWidth = 2.6);
        }
        c.drawCircle(const Offset(12, 12), 5.4, stroke);
        c.drawCircle(const Offset(12, 12), 1.9,
            Paint()..color = color.withValues(alpha: .25 + .75 * p.clamp(0.0, 1.0)));
      case AnimIconKind.compass:
        // ring + needle swings to north-east as pose grows
        c.drawCircle(const Offset(12, 12), 8.6, stroke);
        final ang = -math.pi / 2 + p * math.pi / 2.6;
        final tip = Offset(12 + 6.2 * math.cos(ang), 12 + 6.2 * math.sin(ang));
        final tail = Offset(12 - 6.2 * math.cos(ang), 12 - 6.2 * math.sin(ang));
        final side = Offset(-math.sin(ang), math.cos(ang));
        final needle = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(12 + side.dx * 2.4, 12 + side.dy * 2.4)
          ..lineTo(tail.dx, tail.dy)
          ..lineTo(12 - side.dx * 2.4, 12 - side.dy * 2.4)
          ..close();
        c.drawPath(needle,
            Paint()..color = color.withValues(alpha: .3 + .7 * p.clamp(0.0, 1.0)));
        c.drawPath(needle, stroke..strokeWidth = 1.6);
        c.drawCircle(const Offset(12, 12), 1.6, fill);
      case AnimIconKind.highlight:
        // marker tip + sweeping underline
        final sweep = p.clamp(0.0, 1.0);
        final marker = Path()
          ..moveTo(14.5, 3.5)
          ..lineTo(20, 9)
          ..lineTo(11, 18)
          ..lineTo(6.5, 17.5)
          ..lineTo(6, 13)
          ..close();
        c.drawPath(marker, stroke);
        c.drawLine(const Offset(12.8, 6.2), const Offset(17.8, 11.2), stroke);
        final hl = Paint()
          ..color = color
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        c.drawLine(const Offset(4, 21), Offset(4 + 16 * sweep, 21), hl);
      case AnimIconKind.list:
        for (int i = 0; i < 3; i++) {
          final lp = ((p * 1.5) - i * .28).clamp(0.0, 1.0);
          final y = 6.5 + i * 5.5;
          final dx = (1 - lp) * 5;
          c.drawCircle(Offset(5.5 + dx, y), 1.5, fill);
          c.drawLine(Offset(9.5 + dx, y),
              Offset(9.5 + dx + (i == 1 ? 7 : 10) * lp, y),
              stroke..strokeWidth = 2.1);
        }
      case AnimIconKind.text:
        final pop = .88 + .12 * p;
        c.translate(12, 11);
        c.scale(pop);
        c.translate(-12, -11);
        final a = Path()
          ..moveTo(7, 18)
          ..lineTo(12, 5)
          ..lineTo(17, 18);
        c.drawPath(a, stroke);
        c.drawLine(const Offset(9.2, 13.8), const Offset(14.8, 13.8), stroke);
        final sweep = p.clamp(0.0, 1.0);
        c.drawLine(const Offset(5, 21.4), Offset(5 + 14 * sweep, 21.4),
            stroke..strokeWidth = 2.4);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_AnimIconPainter old) =>
      old.pose != pose || old.color != color || old.kind != kind;
}

// Spring switch (animate-ui style): thumb stretches while it travels.
class SpringSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const SpringSwitch({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Press(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: dStd,
          curve: easeOut,
          width: 54,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
              color: value ? orange : espresso.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(999)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 380),
            curve: spring,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle)),
          ),
        ),
      );
}

// Animated check draw-in (checkbox primitive).
class AnimCheck extends StatelessWidget {
  final bool value;
  final Color color;
  final double size;
  const AnimCheck(this.value, {super.key, this.color = cream, this.size = 17});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(value),
        tween: Tween(begin: 0, end: value ? 1 : 0),
        duration: const Duration(milliseconds: 340),
        curve: springSoft,
        builder: (_, t, __) => CustomPaint(
            size: Size.square(size),
            painter: _CheckPainter(color, t.clamp(0.0, 1.0))),
      );
}

class _CheckPainter extends CustomPainter {
  final Color color;
  final double t;
  _CheckPainter(this.color, this.t);
  @override
  void paint(Canvas c, Size s) {
    if (t <= 0) return;
    final u = s.width / 24;
    c.scale(u);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(4.5, 12.5)
      ..lineTo(9.8, 17.8)
      ..lineTo(19.5, 6.5);
    for (final m in path.computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length * t), p);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}

// Sliding number (animate-ui style): digits roll vertically on change.
class SlidingNumber extends StatelessWidget {
  final int value;
  final TextStyle? style;
  const SlidingNumber(this.value, {super.key, this.style});
  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: springSoft,
          switchOutCurve: easeIn,
          transitionBuilder: (child, anim) => SlideTransition(
            position: Tween<Offset>(
                    begin: const Offset(0, .9), end: Offset.zero)
                .animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: Text('$value', key: ValueKey(value), style: style),
        ),
      );
}

// Accordion (animate-ui style): spring height + rotating chevron.
class SpringAccordion extends StatefulWidget {
  final String title;
  final Widget child;
  const SpringAccordion({super.key, required this.title, required this.child});
  @override
  State<SpringAccordion> createState() => _AccordionState();
}

class _AccordionState extends State<SpringAccordion> {
  bool open = false;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: espresso.withValues(alpha: .08))),
        child: Column(children: [
          Press(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => open = !open);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Row(children: [
                Expanded(
                    child: Text(widget.title,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: espresso))),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 380),
                  curve: springSoft,
                  child: Icon(Icons.keyboard_arrow_down, color: orange),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 420),
            curve: springSoft,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: widget.child)
                : const SizedBox(width: double.infinity),
          ),
        ]),
      );
}


class CornerMarks extends StatelessWidget {
  final Widget child;
  const CornerMarks({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(children: [
        child,
        const IgnorePointer(child: SizedBox.expand()),
        for (final a in [
          Alignment.topLeft,
          Alignment.topRight,
          Alignment.bottomLeft,
          Alignment.bottomRight
        ])
          Positioned.fill(
              child: Align(
                  alignment: a,
                  child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: SizedBox(
                          width: 14,
                          height: 14,
                          child: IgnorePointer(child: CustomPaint(painter: _CornerPainter(a))))))),
      ]);
}

class _CornerPainter extends CustomPainter {
  final Alignment a;
  _CornerPainter(this.a);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = orange
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final x = a.x < 0 ? 0.0 : s.width;
    final y = a.y < 0 ? 0.0 : s.height;
    final dx = a.x < 0 ? s.width : -s.width;
    final dy = a.y < 0 ? s.height : -s.height;
    c.drawLine(Offset(x, y), Offset(x + dx, y), p);
    c.drawLine(Offset(x, y), Offset(x, y + dy), p);
  }

  @override
  bool shouldRepaint(_) => false;
}


class _MorphTabBar extends StatelessWidget{
  final int tab; final ValueChanged<int> onTap;
  const _MorphTabBar({required this.tab,required this.onTap});
  @override Widget build(BuildContext context){
    const items=[(AnimIconKind.compass,'Discover'),
      (AnimIconKind.book,'Read'),
      (AnimIconKind.bookmark,'Saved'),
      (AnimIconKind.note,'Notes'),
      (AnimIconKind.gear,'Settings')];
    // Icon-only pill: no labels under the icons, just the glyphs.
    return _RiseIn(delayMs:260,child:SafeArea(top:false,child:Container(height:64,margin:const EdgeInsets.fromLTRB(16,0,16,12),
      decoration:BoxDecoration(color:paper,borderRadius:BorderRadius.circular(999),
        border:Border.all(color:espresso.withValues(alpha:.08)),
        boxShadow:[BoxShadow(color:espresso.withValues(alpha:.08),blurRadius:24,offset:const Offset(0,8))]),
      child:LayoutBuilder(builder:(_,box){
        final w=box.maxWidth/5;
        return Stack(children:[
          AnimatedPositioned(duration:const Duration(milliseconds:340),curve:Curves.easeOutCubic,left:tab*w+6,top:7,width:w-12,height:50,
            child:Container(decoration:BoxDecoration(color:orange.withValues(alpha:.16),borderRadius:BorderRadius.circular(999)))),
          Row(children:[for(int i=0;i<5;i++) Expanded(child:Press(onTap:()=>onTap(i),
            child:Semantics(label:items[i].$2,button:true,selected:tab==i,
              child:SizedBox(height:64,width:double.infinity,child:Center(
                child:AnimIcon(items[i].$1,active:tab==i,
                    color:tab==i?orange:muted,size:26))))))]),
        ]);}))));
  }
}

// ---- Onboarding: welcome swipe, progress steps, checklist, setup, permission ask ----
class OnboardingPage extends StatefulWidget{
  final VoidCallback onDone; const OnboardingPage({super.key,required this.onDone});
  @override State<OnboardingPage> createState()=>_OnboardingState();}
class _OnboardingState extends State<OnboardingPage>{
  Color get ink => themePick==2 ? cream : espresso;
  Color get sub => themePick==2 ? cream.withValues(alpha:.65) : muted;
  final page=PageController(); int step=0;
  final nameCtrl=TextEditingController();
  int themePick=0; bool checked1=false,checked2=false,checked3=false,permCheck=false;
  static const total=5;
  void next(){ HapticFeedback.lightImpact(); if(step<total-1){page.animateToPage(step+1,duration:const Duration(milliseconds:420),curve:Curves.easeOutCubic);} else finish(); }
  @override void dispose(){page.dispose();nameCtrl.dispose();super.dispose();}
  void finish(){ Store.p.setBool('onboarded',true);
    if(nameCtrl.text.trim().isNotEmpty) Store.p.setString('name',nameCtrl.text.trim());
    Store.p.setInt('theme',themePick); widget.onDone(); }
  Widget checkRow(bool v,String t,VoidCallback onTap)=>Material(color:Colors.transparent,child:InkWell(
    onTap:(){HapticFeedback.selectionClick();onTap();},borderRadius:BorderRadius.circular(18),
    child:Container(
    margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(15),
    decoration:BoxDecoration(color:themePick==2?darkPaper:paper,borderRadius:BorderRadius.circular(18),
      border:Border.all(color:v?orange:espresso.withValues(alpha:.1),width:v?2:1)),
    child:Row(children:[
      AnimatedContainer(duration:dStd,curve:spring,width:28,height:28,
        decoration:BoxDecoration(color:v?orange:Colors.transparent,shape:BoxShape.circle,
          border:Border.all(color:v?orange:muted,width:2)),
        child:AnimCheck(v)),
      const SizedBox(width:12),
      Expanded(child:Text(t,style:TextStyle(fontSize:15,height:1.45,color:ink,
        fontWeight:v?FontWeight.w700:FontWeight.w500)))]))));
  Widget pageWrap(int i,IconData icon,String title,String body,Widget extra)=>Padding(
    padding:const EdgeInsets.fromLTRB(28,24,28,12),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      StaggerIn(index:0,child:Container(width:76,height:76,
        decoration:BoxDecoration(color:espresso,borderRadius:BorderRadius.circular(24)),
        child:Icon(icon,color:orange,size:36))),
      const SizedBox(height:28),
      StaggerIn(index:1,child:Text(title,style:TextStyle(fontSize:34,height:1.15,fontWeight:FontWeight.w800,color:ink))),
      const SizedBox(height:12),
      StaggerIn(index:2,child:Text(body,style:TextStyle(fontSize:16,height:1.6,color:sub))),
      const SizedBox(height:24),
      StaggerIn(index:3,child:extra),
    ]));
  @override Widget build(BuildContext context)=>AnimatedContainer(duration:dStd,curve:easeOut,color:[cream,sepiaBg,darkBg][themePick],child:Scaffold(backgroundColor:Colors.transparent,body:CornerMarks(child:SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(24,18,24,6),child:Row(children:[
      const LogoMark(size:36),const SizedBox(width:10),
      Text('Path',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:ink)),
      const Spacer(),
      if(step<total-1) TextButton(onPressed:finish,child:Text('Skip',style:TextStyle(color:sub))),
    ])),
    // progress steps morph
    Padding(padding:const EdgeInsets.symmetric(horizontal:24,vertical:10),
      child:Row(children:[for(int i=0;i<total;i++) Expanded(child:AnimatedContainer(
        duration:dStd,curve:spring,height:5,margin:EdgeInsets.only(right:i<total-1?7:0),
        decoration:BoxDecoration(color:i<=step?orange:espresso.withValues(alpha:.12),
          borderRadius:BorderRadius.circular(999))))])),
    Expanded(child:PageView(controller:page,physics:const PageScrollPhysics(),
      onPageChanged:(i)=>setState(()=>step=i),children:[
      pageWrap(0,Icons.menu_book,'Read wall-free.','Paste any Medium link. Path opens the whole story — no paywall, no clutter, just the words.',
        Text('Swipe to see how it works →',style:TextStyle(color:orange,fontWeight:FontWeight.w700))),
      pageWrap(1,Icons.link,'Paste. Tap Read. Done.','Copy a link from Medium, come back, tap Paste link, then Read. That is the whole flow.',
        Column(children:[checkRow(checked1,'I copied an article link',()=>setState(()=>checked1=!checked1)),
          checkRow(checked2,'I know where Paste link is',()=>setState(()=>checked2=!checked2)),
          checkRow(checked3,'Reading should be wall-free',()=>setState(()=>checked3=!checked3))])),
      pageWrap(2,Icons.tune,'Make it yours.','Your name and reading theme. You can change everything later in Settings and the reader.',
        Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          TextField(controller:nameCtrl,decoration:InputDecoration(labelText:'Your name (optional)',
            filled:true,fillColor:themePick==2?darkPaper:paper,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16)))),
          const SizedBox(height:18),
          Row(children:[for(final (label,c) in [('Light',paper),('Sepia',sepiaBg),('Dark',darkBg)])
            Padding(padding:const EdgeInsets.only(right:14),child:Press(
              onTap:()=>setState(()=>themePick=['Light','Sepia','Dark'].indexOf(label)),
              child:Column(children:[
                AnimatedContainer(duration:dStd,curve:spring,width:52,height:52,
                  decoration:BoxDecoration(color:c,shape:BoxShape.circle,
                    border:Border.all(color:themePick==['Light','Sepia','Dark'].indexOf(label)?orange:espresso.withValues(alpha:.2),
                      width:themePick==['Light','Sepia','Dark'].indexOf(label)?3:1))),
                const SizedBox(height:5),Text(label,style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:ink))])))]),
        ])),
      pageWrap(3,Icons.lock_outline,'One permission, honestly.','Path needs internet to fetch the article you paste. Clipboard is read only when you tap Paste link — never in the background. No account, no tracking, your library stays on this phone.',
        checkRow(permCheck,'Internet for fetching articles',()=>setState(()=>permCheck=!permCheck))),
      pageWrap(4,Icons.check_circle,'You are ready.','Saved articles, notes, PDF export and reading themes are inside. Happy reading, wall-free.',
        const SuccessToast('Setup complete')),
    ])),
    Padding(padding:const EdgeInsets.fromLTRB(24,8,24,26),child:Row(children:[
      // morph dots
      Row(children:[for(int i=0;i<total;i++) GestureDetector(behavior:HitTestBehavior.opaque,
        onTap:()=>page.animateToPage(i,duration:const Duration(milliseconds:420),curve:Curves.easeOutCubic),
        child:Padding(padding:const EdgeInsets.symmetric(vertical:14,horizontal:3),
        child:AnimatedContainer(duration:dStd,curve:spring,
        width:i==step?26:8,height:8,
        decoration:BoxDecoration(color:i==step?orange:espresso.withValues(alpha:.18),
          borderRadius:BorderRadius.circular(999)))))]),
      const Spacer(),
      Press(onTap:next,child:AnimatedContainer(duration:dStd,curve:spring,
        padding:const EdgeInsets.symmetric(horizontal:28,vertical:15),
        decoration:BoxDecoration(color:orange,borderRadius:BorderRadius.circular(999)),
        child:Row(mainAxisSize:MainAxisSize.min,children:[
          AnimatedSwitcher(duration:dMicro,child:Text(step==total-1?'Start reading':'Continue',
            key:ValueKey(step),style:const TextStyle(color:cream,fontWeight:FontWeight.w800,fontSize:16))),
          const SizedBox(width:8),
          Icon(step==total-1?Icons.menu_book:Icons.arrow_forward,color:cream,size:18)]))),
    ])),
  ])))));
}

class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}
class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  final ctrl = TextEditingController();
  bool loading = false;
  String route = '';
  String? error;
  int tab = 0;
  final pageCtrl = PageController();
  bool _programmatic = false;
  @override void dispose(){ctrl.dispose();pageCtrl.dispose();super.dispose();}
  void goTab(int i) {
    if (i == tab) return;
    HapticFeedback.selectionClick();
    setState(() => tab = i);
    _programmatic = true;
    pageCtrl.animateToPage(i,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic).whenComplete(() => _programmatic = false);
  }

  Future<void> open(Article a) async {
    final h = Store.list('history').where((e) => e['url'] != a.url).toList();
    h.insert(0, {
      'url': a.url,
      'title': a.title,
      'author': a.author,
      'heroImage': a.heroImage,
      'readAt': DateTime.now().toIso8601String(),
      'article': a.toJson(),
    });
    await Store.setList('history', h.take(50).toList());
    if (!mounted) return;
    await Navigator.push(context, springRoute(ReaderPage(article: a)));
    setState(() {});
  }

  Future<void> read() async {
    var url = ctrl.text.trim();
    if (url.isEmpty) return;
    if (!url.contains('.')) {
      setState(() => error = 'That does not look like a link. Paste the full article URL.');
      HapticFeedback.heavyImpact();
      return;
    }
    if (!url.startsWith('http')) url = 'https://$url';
    setState(() {
      loading = true;
      error = null;
      route = 'crawler';
    });
    try {
      final a = await fetchArticle(url, onRoute: (r) {
        if (mounted) setState(() => route = r);
      });
      if (!mounted) return;
      setState(() => loading = false);
      open(a);
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> paste() async {
    final d = await Clipboard.getData('text/plain');
    final t = d?.text?.trim() ?? '';
    if (t.isEmpty) {
      if (mounted) showSuccess(context, 'Clipboard is empty');
      return;
    }
    setState(() => ctrl.text = t);
    if (t.contains('medium.com') || t.startsWith('http')) read();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [DiscoverPage(onOpen: open), _home(), _savedPage(), _notesPage(), const SettingsPage()];
    return Scaffold(
      body: CornerMarks(child: Stack(children: [
        const Positioned.fill(child: SwissBackdrop()),
        SafeArea(child: PageView(
          controller: pageCtrl,
          physics: const PageScrollPhysics(),
          onPageChanged: (i) {
            if (!_programmatic && i != tab) {
              HapticFeedback.selectionClick();
              setState(() => tab = i);
            }
          },
          children: [for (final pg in pages) _KeepAlive(child: pg)],
        )),
      ])),
      bottomNavigationBar: _MorphTabBar(tab: tab, onTap: goTab),
    );
  }

  Widget _home() {
    final h = Store.list('history');
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.only(top: 34, bottom: 32), children: [
      Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const MotionTitle(),
      const SizedBox(height: 16),
      const _RiseIn(delayMs: 980, child: Text(
          'Paste a link. Read the whole story — just the words.',
          style: TextStyle(fontSize: 16, height: 1.6, color: muted))),
      const SizedBox(height: 22),
      const TodayCard(),
      const SizedBox(height: 22),
      _RiseIn(delayMs: 1180,
          child: PasteCard(ctrl: ctrl, loading: loading,
              onPaste: paste, onRead: read)),
      if (loading) ...[
        const SizedBox(height: 18),
        const ShimmerBox(h: 84), const ShimmerBox(h: 64),
        Text('Trying route: $route …', style: const TextStyle(color: muted, fontSize: 13)),
      ],
      if (error != null)
        Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(error!,
                style: const TextStyle(color: Color(0xFFA8321F), height: 1.5))),
      const SizedBox(height: 36),
      if (h.isNotEmpty) ...[
        SectionHead('01', 'Recent reads', trailing:
          TextButton(
              onPressed: () async {
                await Store.setList('history', []);
                setState(() {});
              },
              child: Text('Clear', style: TextStyle(color: orange)))),
        const SizedBox(height: 2),
        for (final e in h.take(10))
          _ArticleRow(
              title: e['title'] ?? '',
              sub: e['author'] ?? '',
              hero: e['heroImage'],
              onTap: () => open(
                  Article.fromJson(Map<String, dynamic>.from(e['article'])))),
        const SizedBox(height: 28),
      ],
        ])),
    ]);
  }

  Widget _savedPage() {
    final b = Store.list('bookmarks');
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 32), children: [
      const PageHead('YOUR LIBRARY', 'Saved',
          'Bookmarked articles, kept on this phone.'),
      const SizedBox(height: 28),
      if (b.isEmpty)
        const EmptyState(Icons.bookmark_border, 'Nothing saved yet',
            'Tap the bookmark in the reader and the article will live here.'),
      for (final e in b)
        Dismissible(
          key: ValueKey('saved-${e['url']}'),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.only(right: 22),
            alignment: Alignment.centerRight,
            decoration: BoxDecoration(color: const Color(0xFFA8321F),
                borderRadius: BorderRadius.circular(20)),
            child: const Icon(Icons.delete_outline, color: cream, size: 26)),
          onDismissed: (_) async {
            final all = Store.list('bookmarks');
            final removed = all.where((x) => x['url'] == e['url']).toList();
            await Store.setList('bookmarks',
                all.where((x) => x['url'] != e['url']).toList());
            setState(() {});
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: const Text('Removed from Saved'),
                behavior: SnackBarBehavior.floating,
                action: SnackBarAction(label: 'Undo', onPressed: () async {
                  final cur = Store.list('bookmarks')..insertAll(0, removed);
                  await Store.setList('bookmarks', cur);
                  setState(() {});
                })));
            }
          },
          child: _ArticleRow(
              title: e['title'] ?? '',
              sub: e['author'] ?? '',
              hero: e['heroImage'],
              onTap: () =>
                  open(Article.fromJson(Map<String, dynamic>.from(e['article'])))),
        ),
    ]);
  }

  Widget _notesPage() {
    final notes = Store.list('notes');
    final hls = Store.list('highlights');
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 32), children: [
      const PageHead('YOUR MARGINS', 'Notes',
          'Highlights and notes from articles you read.'),
      const SizedBox(height: 28),
      if (notes.isEmpty && hls.isEmpty)
        const EmptyState(Icons.sticky_note_2_outlined, 'No notes yet',
            'Add one from the reader, or long-press a line to highlight it.'),
      if (hls.isNotEmpty) ...[
        const SectionHead('01', 'Highlights'),
        for (final h in hls.take(30))
          Container(margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: paper,
                borderRadius: BorderRadius.circular(14),
                border: const Border(left: BorderSide(color: Color(0xFFFFD54F), width: 4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h['text'] ?? '', style: const TextStyle(height: 1.55, color: espresso)),
              const SizedBox(height: 5),
              Text(h['title'] ?? '', style: const TextStyle(fontSize: 12, color: muted)),
            ])),
        const SizedBox(height: 18),
        const SectionHead('02', 'Notes'),
      ],
      for (final n in notes)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border(left: BorderSide(color: orange, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n['title'] ?? '',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: espresso)),
            const SizedBox(height: 6),
            Text(n['text'] ?? '',
                style: const TextStyle(height: 1.6, color: espresso)),
          ]),
        ),
    ]);
  }
}

class _ArticleRow extends StatelessWidget {
  final String title, sub;
  final String? hero;
  final VoidCallback onTap;
  const _ArticleRow(
      {required this.title, required this.sub, this.hero, required this.onTap});
  Widget _thumb() => Container(width: 62, height: 62,
      decoration: BoxDecoration(color: espresso,
          borderRadius: BorderRadius.circular(14)),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(right: -8, top: -8, child: Container(width: 30, height: 30,
          decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: orange.withValues(alpha: .7), width: 2)))),
        Text(title.isEmpty ? 'P' : title.characters.first,
            style: const TextStyle(color: cream, fontSize: 24,
                fontWeight: FontWeight.w800)),
      ]));
  @override
  Widget build(BuildContext context) => StaggerIn(index: title.hashCode.abs() % 6, child: Press(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: espresso.withValues(alpha: .05),
                  blurRadius: 16, offset: const Offset(0, 6))],
              border: Border.all(color: espresso.withValues(alpha: .08))),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          height: 1.32,
                          letterSpacing: -.25,
                          color: espresso)),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(sub,
                        style: const TextStyle(fontSize: 13, color: muted)),
                  ],
                ])),
            const SizedBox(width: 12),
            if (hero != null && hero!.startsWith('http'))
              ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(hero!,
                      width: 62,
                      height: 62,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _thumb()))
            else
              _thumb(),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward_ios, size: 14,
                color: espresso.withValues(alpha: .3)),
          ]),
        ),
      ));
}

// ---- Discover: pick interests, get a Medium-like feed ----
// Inbuilt interests + custom ones the user adds. Selected interests are
// saved in prefs; the feed merges Medium's public tag RSS feeds
// (medium.com/feed/tag/<slug>) and tapping a card opens the reader.
const builtinInterests = <(String, String)>[
  ('Technology', 'technology'),
  ('AI', 'artificial-intelligence'),
  ('Programming', 'programming'),
  ('Flutter', 'flutter'),
  ('Android', 'android'),
  ('Web Dev', 'web-development'),
  ('Data Science', 'data-science'),
  ('Design', 'design'),
  ('UI/UX', 'ux-design'),
  ('Productivity', 'productivity'),
  ('Self Improvement', 'self-improvement'),
  ('Business', 'business'),
  ('Startups', 'startups'),
  ('Entrepreneurship', 'entrepreneurship'),
  ('Marketing', 'marketing'),
  ('Money', 'money'),
  ('Science', 'science'),
  ('Psychology', 'psychology'),
  ('Philosophy', 'philosophy'),
  ('History', 'history'),
  ('Books', 'books'),
  ('Writing', 'writing'),
  ('Movies', 'movies'),
  ('Music', 'music'),
  ('Anime', 'anime'),
  ('Gaming', 'gaming'),
  ('Health', 'health'),
  ('Fitness', 'fitness'),
  ('Travel', 'travel'),
  ('Food', 'food'),
  ('Photography', 'photography'),
  ('Relationships', 'relationships'),
  ('Education', 'education'),
  ('Leadership', 'leadership'),
];

String slugifyInterest(String raw) => raw
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// True when the search field holds a link (paste a Medium link ->
/// reader) rather than search words.
bool looksLikeLink(String raw) {
  final v = raw.trim();
  if (v.isEmpty || v.contains(RegExp(r'\s'))) return false;
  if (v.startsWith('http://') || v.startsWith('https://')) return true;
  if (v.contains('medium.com/')) return true;
  // bare domain with a path, e.g. example.com/story-123
  return RegExp(r'^[\w-]+(\.[\w-]+)+/.+').hasMatch(v);
}

class DiscoverPage extends StatefulWidget {
  final Future<void> Function(Article) onOpen;
  const DiscoverPage({super.key, required this.onOpen});
  @override
  State<DiscoverPage> createState() => _DiscoverState();
}

class _DiscoverState extends State<DiscoverPage> {
  final searchCtrl = TextEditingController();
  final selected = <String>{};
  final custom = <(String, String)>[]; // (label, slug)
  List<FeedItem> items = [];
  String? filterSlug; // null = All
  bool loading = true;
  String? error;
  String? openingUrl;
  String? savingUrl;
  Timer? _debounce;
  // Search: query non-empty swaps the feed for search results.
  String query = '';
  List<FeedItem> searchResults = [];
  bool searching = false;
  String? searchError;
  bool openingLink = false;
  int _lastSearchLen = 0;

  List<(String, String)> get allInterests => [...builtinInterests, ...custom];
  String labelOf(String slug) => allInterests
      .firstWhere((i) => i.$2 == slug, orElse: () => (slug, slug)).$1;
  List<({String label, String slug})> get selectedRecords => [
        for (final s in selected) (label: labelOf(s), slug: s),
      ];
  List<FeedItem> get visible => filterSlug == null
      ? items
      : items.where((i) => i.interestSlug == filterSlug).toList();

  @override
  void initState() {
    super.initState();
    for (final s in Store.p.getStringList('customInterests') ?? []) {
      final parts = s.split('|');
      if (parts.length == 2) custom.add((parts[0], parts[1]));
    }
    final saved = Store.p.getStringList('interests');
    if (saved == null) {
      // First time: start with a small set; the feed shows straight
      // away. Interests are tuned from the separate Tune page.
      selected.addAll(['technology', 'artificial-intelligence', 'design']);
      _saveInterests();
    } else {
      selected.addAll(saved);
    }
    // Show the cached feed instantly, then refresh in the background.
    items = Store.list('discoverCache').map(FeedItem.fromJson).toList();
    if (items.isNotEmpty) loading = false;
    refresh();
  }

  @override
  void dispose() {
    searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _saveInterests() =>
      Store.p.setStringList('interests', selected.toList());
  void _saveCustom() => Store.p.setStringList(
      'customInterests', [for (final c in custom) '${c.$1}|${c.$2}']);

  Future<void> refresh() async {
    if (selected.isEmpty) {
      setState(() { items = []; loading = false; error = null; });
      return;
    }
    setState(() { loading = true; error = null; });
    try {
      final feed = await fetchDiscoverFeed(selectedRecords);
      if (!mounted) return;
      setState(() { items = feed; loading = false; });
      await Store.setList(
          'discoverCache', feed.take(60).map((e) => e.toJson()).toList());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = items.isEmpty
            ? e.toString().replaceFirst('Exception: ', '')
            : null;
      });
      if (items.isNotEmpty) showSuccess(context, 'Feed refresh holo na');
    }
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 650), refresh);
  }

  void toggleInterest(String slug) {
    HapticFeedback.selectionClick();
    setState(() {
      if (selected.contains(slug)) {
        selected.remove(slug);
        if (filterSlug == slug) filterSlug = null;
      } else {
        selected.add(slug);
      }
    });
    _saveInterests();
    _scheduleRefresh();
  }

  /// Returns (ok, message) for the Tune page to toast.
  Future<(bool, String)> addCustom(String rawLabel) async {
    final label = rawLabel.trim();
    final slug = slugifyInterest(label);
    if (slug.length < 2) {
      return (false, 'Interest er nam ta likho age');
    }
    if (allInterests.any((i) => i.$2 == slug)) {
      if (!selected.contains(slug)) toggleInterest(slug);
      return (true, '${labelOf(slug)} already ache, select kore dilam');
    }
    try {
      // Validate against Medium first so a made-up tag does not leave
      // the user staring at an empty feed.
      await fetchTagFeed(label, slug);
      if (!mounted) return (false, '');
      setState(() {
        custom.add((label, slug));
        selected.add(slug);
      });
      _saveCustom();
      _saveInterests();
      refresh();
      return (true, '$label add hoise');
    } catch (_) {
      return (false, 'Medium e "$label" name e tag pelam na');
    }
  }

  void removeCustom(String slug) {
    HapticFeedback.selectionClick();
    setState(() {
      custom.removeWhere((c) => c.$2 == slug);
      selected.remove(slug);
      if (filterSlug == slug) filterSlug = null;
    });
    _saveCustom();
    _saveInterests();
    _scheduleRefresh();
  }

  /// The algorithm/interest picker lives on its own page, opened
  /// from the Tune button — never inline at the top of Discover.
  void openTune() {
    Navigator.push(context, springRoute(InterestTunePage(
      selected: selected,
      custom: custom,
      onToggle: toggleInterest,
      onAddCustom: addCustom,
      onRemoveCustom: removeCustom,
    ))).then((_) { if (mounted) setState(() {}); });
  }

  void clearSearch() => setState(() {
        query = '';
        searchCtrl.clear();
        _lastSearchLen = 0;
        searchResults = [];
        searchError = null;
        searching = false;
      });

  /// One field, two jobs: a pasted Medium link opens in the reader,
  /// anything else searches.
  void submitSearch(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return;
    if (looksLikeLink(v)) {
      openLink(v);
    } else {
      runSearch(v);
    }
  }

  Future<void> openLink(String raw) async {
    if (openingLink) return;
    var url = raw.trim();
    if (!url.startsWith('http')) url = 'https://$url';
    FocusScope.of(context).unfocus();
    setState(() => openingLink = true);
    try {
      final a = await fetchArticle(url);
      if (!mounted) return;
      setState(() => openingLink = false);
      clearSearch();
      await widget.onOpen(a);
    } catch (e) {
      if (!mounted) return;
      setState(() => openingLink = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceFirst('Exception: ', '')),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  /// Article search: Medium tag feeds for the query (full phrase,
  /// then its words) merged with matches from the current feed.
  Future<void> runSearch(String raw) async {
    final q = raw.trim();
    if (q.length < 2) {
      showSuccess(context, 'Search er word ta likho age');
      return;
    }
    setState(() {
      query = q;
      searching = true;
      searchError = null;
      searchResults = [];
    });
    final lower = q.toLowerCase();
    final local = items.where((i) =>
        i.title.toLowerCase().contains(lower) ||
        (i.excerpt ?? '').toLowerCase().contains(lower) ||
        (i.author ?? '').toLowerCase().contains(lower)).toList();
    final slugs = <String>{slugifyInterest(q)};
    for (final w in lower.split(RegExp(r'[^a-z0-9]+'))) {
      if (w.length > 3) slugs.add(w);
      if (slugs.length >= 3) break;
    }
    final fetched = await Future.wait(slugs.map((slug) async {
      try {
        return await fetchTagFeed(q, slug);
      } catch (_) {
        return <FeedItem>[];
      }
    }));
    if (!mounted || query != q) return;
    final seen = <String>{};
    final merged = <FeedItem>[];
    for (final list in [...fetched, local]) {
      for (final item in list) {
        if (seen.add(item.url)) merged.add(item);
      }
    }
    // Title matches first, then newest.
    merged.sort((a, b) {
      final at = a.title.toLowerCase().contains(lower) ? 0 : 1;
      final bt = b.title.toLowerCase().contains(lower) ? 0 : 1;
      if (at != bt) return at - bt;
      final da = a.publishedAt, db = b.publishedAt;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    setState(() {
      searching = false;
      searchResults = merged;
      searchError = merged.isEmpty
          ? '"$q" diye kichu pelam na. Onno word ba topic try koro.'
          : null;
    });
  }

  Future<void> openItem(FeedItem item) async {
    if (openingUrl != null) return;
    setState(() => openingUrl = item.url);
    try {
      final a = await fetchArticle(item.url);
      if (!mounted) return;
      setState(() => openingUrl = null);
      await widget.onOpen(a);
    } catch (e) {
      if (!mounted) return;
      setState(() => openingUrl = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceFirst('Exception: ', '')),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  bool isSaved(FeedItem item) =>
      Store.list('bookmarks').any((e) => e['url'] == item.url);

  Future<void> saveItem(FeedItem item) async {
    if (savingUrl != null) return;
    if (isSaved(item)) {
      showSuccess(context, 'Already Saved e ache');
      return;
    }
    setState(() => savingUrl = item.url);
    try {
      final a = await fetchArticle(item.url);
      final b = Store.list('bookmarks');
      if (!b.any((e) => e['url'] == a.url)) {
        b.insert(0, {
          'url': a.url,
          'title': a.title,
          'author': a.author,
          'heroImage': a.heroImage,
          'article': a.toJson(),
        });
        await Store.setList('bookmarks', b);
      }
      if (!mounted) return;
      setState(() => savingUrl = null);
      showSuccess(context, 'Saved to your library');
    } catch (_) {
      if (!mounted) return;
      setState(() => savingUrl = null);
      showSuccess(context, 'Save holo na, abar try koro');
    }
  }

  String _when(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d.toLocal());
    if (diff.inMinutes < 60) return '${diff.inMinutes.clamp(1, 59)}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _chip(String label, bool on, VoidCallback onTap,
      {VoidCallback? onRemove}) {
    return Press(
      onTap: onTap,
      child: AnimatedContainer(
        duration: dStd,
        curve: springSoft,
        padding: EdgeInsets.fromLTRB(14, 9, onRemove != null ? 8 : 14, 9),
        decoration: BoxDecoration(
          color: on ? espresso : paper,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: on ? espresso : espresso.withValues(alpha: .14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (on) ...[
            Icon(Icons.check, size: 14, color: orange),
            const SizedBox(width: 5),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: on ? cream : espresso)),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.close,
                    size: 14, color: on ? cream : muted),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  /// Search / paste-link bar. [t] is 0 in flow under the title and
  /// 1 once scrolled up and pinned: the bar expands wider, lifts
  /// with a deeper shadow and floats at the top, and the Tune
  /// button folds down to its icon so the field gets the room.
  Widget _searchBar(double t) {
    final hPad = 24 - 12 * t;
    return Container(
      // Fill the header extent exactly (92 in flow -> 72 floating).
      height: 92 - 20 * t,
      padding: EdgeInsets.symmetric(horizontal: hPad),
      decoration: BoxDecoration(
        color: cream.withValues(alpha: .94 * t),
        border: Border(
            bottom: BorderSide(
                color: espresso.withValues(alpha: .08 * t))),
      ),
      child: Center(child: Row(children: [
        Expanded(
          child: Container(
            height: 52 + 4 * t,
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: espresso.withValues(alpha: .1 + .06 * t)),
                boxShadow: [BoxShadow(
                    color: espresso.withValues(alpha: .05 + .09 * t),
                    blurRadius: 14 + 16 * t,
                    offset: Offset(0, 5 + 7 * t))]),
            padding: const EdgeInsets.only(left: 16, right: 6),
            child: Row(children: [
              Icon(Icons.search, size: 21, color: orange),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: submitSearch,
                  onChanged: (v) {
                    // A pasted link arrives in one jump: open it
                    // straight in the reader, no extra tap.
                    final pasted = v.length - _lastSearchLen > 12;
                    _lastSearchLen = v.length;
                    if (pasted && looksLikeLink(v)) submitSearch(v);
                    setState(() {});
                  },
                  decoration: const InputDecoration(
                    hintText: 'Search or paste a Medium link',
                    hintStyle: TextStyle(color: muted, fontSize: 14.5),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  style: const TextStyle(color: espresso, fontSize: 15),
                ),
              ),
              if (openingLink)
                Padding(
                  padding: const EdgeInsets.all(9),
                  child: SizedBox(
                      width: 19, height: 19,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: orange)),
                )
              else if (query.isNotEmpty || searchCtrl.text.isNotEmpty)
                Press(
                  onTap: clearSearch,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.close, size: 19, color: muted),
                  ),
                ),
            ]),
          ),
        ),
        SizedBox(width: 10 - 2 * t),
        // Separate button: opens the algorithm/interest page.
        // Folds to icon-only while the bar floats.
        Press(
          onTap: openTune,
          child: Container(
            height: 52 + 4 * t,
            padding: EdgeInsets.symmetric(horizontal: 16 - 3 * t),
            decoration: BoxDecoration(
                color: espresso,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [BoxShadow(
                    color: espresso.withValues(alpha: .10 + .12 * t),
                    blurRadius: 14 + 16 * t,
                    offset: Offset(0, 5 + 7 * t))]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.tune, size: 19, color: orange),
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: (1 - t).clamp(0.0, 1.0),
                  child: Opacity(
                    opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                    child: const Row(
                        mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 7),
                      Text('Tune feed',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                              color: cream,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ])),
    );
  }

  /// Full-screen-width editorial card: edge-to-edge image, kicker,
  /// big title, excerpt, author row, hairline divider. No boxed
  /// border/shadow — the cheap look Salman called out.
  Widget _feedCard(FeedItem item, int index) {
    final opening = openingUrl == item.url;
    final saving = savingUrl == item.url;
    final when = _when(item.publishedAt);
    final kicker = [
      item.interest.toUpperCase(),
      if (when.isNotEmpty) when.toUpperCase(),
    ].join('  ·  ');
    return StaggerIn(
      index: index,
      delayMs: 620,
      child: Press(
        onTap: () => openItem(item),
        child: Container(
          width: double.infinity,
          color: paper,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (item.image != null)
              Image.network(item.image!,
                  height: index == 0 ? 240 : 205,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 22, height: 2.5, color: orange),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(kicker,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2.2,
                            fontWeight: FontWeight.w800,
                            color: orange)),
                  ),
                  if (opening)
                    SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: orange)),
                ]),
                const SizedBox(height: 12),
                Text(item.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: index == 0 ? 27 : 23,
                        height: 1.22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                        color: espresso)),
                if ((item.excerpt ?? '').isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Text(item.excerpt!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5, height: 1.55, color: muted)),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  Container(
                    width: 30, height: 30,
                    decoration: const BoxDecoration(
                        color: espresso, shape: BoxShape.circle),
                    child: Center(
                      child: Text(
                          (item.author?.isNotEmpty == true
                                  ? item.author![0]
                                  : 'M')
                              .toUpperCase(),
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: orange)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        (item.author ?? '').isNotEmpty
                            ? item.author!
                            : 'Medium writer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5,
                            color: espresso,
                            fontWeight: FontWeight.w700)),
                  ),
                  Press(
                    onTap: () => saveItem(item),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: saving
                          ? SizedBox(
                              width: 19, height: 19,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: orange))
                          : Icon(
                              isSaved(item)
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              size: 22,
                              color: isSaved(item) ? orange : muted),
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
              ]),
            ),
            Container(height: 1, color: espresso.withValues(alpha: .09)),
            const SizedBox(height: 10),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inSearch = query.isNotEmpty;
    final feed = inSearch ? searchResults : visible;
    return Stack(children: [
      RefreshIndicator(
        color: orange,
        onRefresh: inSearch ? () => runSearch(query) : refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          slivers: [
            // Homepage motion-graphics title (no Discover heading):
            // plays as the opening reveal lifts.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const MotionTitle(delayMs: 620),
                      const SizedBox(height: 14),
                      const _RiseIn(
                          delayMs: 1500,
                          child: Text(
                              'Search, or paste a link. Read the whole story — just the words.',
                              style: TextStyle(
                                  fontSize: 16, height: 1.6, color: muted))),
                    ]),
              ),
            ),
            // Scroll korle search bar expand hoye upore float kore.
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickySearchDelegate(_searchBar),
            ),
            SliverToBoxAdapter(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    if (inSearch)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SectionHead('01', 'Results for "$query"',
                            trailing: TextButton(
                              onPressed: clearSearch,
                              child: Text('Feed e firo',
                                  style: TextStyle(
                                      color: orange,
                                      fontWeight: FontWeight.w800)),
                            )),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SectionHead('01', 'For you', trailing: Press(
                          onTap: refresh,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child:
                                Icon(Icons.refresh, size: 20, color: orange),
                          ),
                        )),
                      ),
                      if (selected.length > 1) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(children: [
                            _chip('All', filterSlug == null,
                                () => setState(() => filterSlug = null)),
                            for (final slug in selected) ...[
                              const SizedBox(width: 8),
                              _chip(labelOf(slug), filterSlug == slug,
                                  () => setState(() => filterSlug = slug)),
                            ],
                          ]),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ]),
            ),
            if (inSearch && searching)
              const SliverToBoxAdapter(
                  child: Column(children: [
                ShimmerBox(h: 240),
                ShimmerBox(h: 180),
                ShimmerBox(h: 180),
              ]))
            else if (inSearch && searchError != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: EmptyState(Icons.search_off_outlined,
                      'Kichu pelam na', searchError!),
                ),
              )
            else if (!inSearch && selected.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(children: [
                    const EmptyState(Icons.explore_outlined, 'Feed khali',
                        'Tune feed theke interest select korlei ekhane Medium er golpo ashbe.'),
                    const SizedBox(height: 14),
                    Press(
                      onTap: openTune,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 14),
                        decoration: BoxDecoration(
                            color: orange,
                            borderRadius: BorderRadius.circular(999)),
                        child: const Text('Tune feed',
                            style: TextStyle(
                                color: cream,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                      ),
                    ),
                  ]),
                ),
              )
            else if (!inSearch && loading && items.isEmpty)
              const SliverToBoxAdapter(
                  child: Column(children: [
                ShimmerBox(h: 240),
                ShimmerBox(h: 180),
                ShimmerBox(h: 180),
                ShimmerBox(h: 180),
              ]))
            else if (!inSearch && error != null && items.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: EmptyState(
                      Icons.wifi_off_outlined, 'Feed ashe nai', error!),
                ),
              )
            else if (feed.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: EmptyState(Icons.explore_outlined,
                      'Ekhane kichu nai',
                      'Ei interest e ekhon kono golpo pelam na. Onno topic try koro.'),
                ),
              )
            else
              // Full screen width cards, cascading in.
              SliverList.builder(
                itemCount: feed.length,
                itemBuilder: (_, i) => _feedCard(feed[i], i),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 32),
                child: (!inSearch && loading && items.isNotEmpty)
                    ? Center(
                        child: SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.4, color: orange)))
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
      // App opening animation over the homepage, once.
      const Positioned.fill(child: _OpeningReveal()),
    ]);
  }
}

/// Pinned search header: hands the bar a 0..1 progress as it
/// shrinks into its floating state at the top.
class _StickySearchDelegate extends SliverPersistentHeaderDelegate {
  final Widget Function(double t) builder;
  const _StickySearchDelegate(this.builder);
  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 92;
  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    return builder(Curves.easeOutCubic.transform(t));
  }

  @override
  bool shouldRebuild(_StickySearchDelegate old) => true;
}

/// App opening sequence (After Effects style): the mark springs in
/// inside a sweeping orange ring, "Path" tracks in letter by
/// letter, then the whole sheet wipes up and the homepage title
/// sequence takes over underneath.
class _OpeningReveal extends StatefulWidget {
  const _OpeningReveal();
  @override
  State<_OpeningReveal> createState() => _OpeningRevealState();
}

class _OpeningRevealState extends State<_OpeningReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));
  bool done = false;
  bool get reduced => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    if (reduced) {
      done = true;
    } else {
      c.addStatusListener((st) {
        if (st == AnimationStatus.completed && mounted) {
          setState(() => done = true);
        }
      });
      c.forward();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  double _seg(double begin, double end, [Curve curve = Curves.easeOutCubic]) =>
      Interval(begin, end, curve: curve).transform(c.value);

  @override
  Widget build(BuildContext context) {
    if (done) return const SizedBox.shrink();
    final h = MediaQuery.sizeOf(context).height;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final lift = _seg(.62, 1, const Cubic(.7, 0, .2, 1));
          final markT = _seg(.02, .34, spring);
          final ringT = _seg(.08, .52);
          final wordT = _seg(.3, .58);
          return Transform.translate(
            offset: Offset(0, -h * lift),
            child: Container(
              color: cream,
              child: Stack(children: [
                Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 150, height: 150,
                      child: Stack(alignment: Alignment.center, children: [
                        CustomPaint(
                          size: const Size(150, 150),
                          painter: _RingPainter(ringT),
                        ),
                        Transform.scale(
                          scale: markT.clamp(0.0, 1.15),
                          child: Transform.rotate(
                            angle: -.22 * (1 - markT),
                            child: const LogoMark(size: 84),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: wordT.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - wordT)),
                        child: Text('Path',
                            style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 14 - 10 * wordT,
                                color: espresso)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Opacity(
                      opacity: _seg(.42, .62).clamp(0.0, 1.0),
                      child: Text('READ ANY MEDIUM ARTICLE',
                          style: TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 3.4,
                              fontWeight: FontWeight.w800,
                              color: orange)),
                    ),
                  ]),
                ),
                // orange edge riding the wipe
                Positioned(
                  left: 0, right: 0, bottom: 0, height: 5,
                  child: ColoredBox(color: orange),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double t;
  const _RingPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final rect = Rect.fromCircle(
        center: Offset(s.width / 2, s.height / 2), radius: s.width / 2 - 4);
    c.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * t.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = orange
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke);
    // dot riding the ring head
    final a = -math.pi / 2 + math.pi * 2 * t.clamp(0.0, 1.0);
    c.drawCircle(
        Offset(s.width / 2 + math.cos(a) * (s.width / 2 - 4),
            s.height / 2 + math.sin(a) * (s.height / 2 - 4)),
        5,
        Paint()..color = orange);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}


/// Algorithm page: pick interests (inbuilt + custom) that drive the
/// Discover feed. Opened only from the Tune feed button.
class InterestTunePage extends StatefulWidget {
  final Set<String> selected;
  final List<(String, String)> custom;
  final void Function(String slug) onToggle;
  final Future<(bool, String)> Function(String label) onAddCustom;
  final void Function(String slug) onRemoveCustom;
  const InterestTunePage({
    super.key,
    required this.selected,
    required this.custom,
    required this.onToggle,
    required this.onAddCustom,
    required this.onRemoveCustom,
  });
  @override
  State<InterestTunePage> createState() => _InterestTuneState();
}

class _InterestTuneState extends State<InterestTunePage> {
  final customCtrl = TextEditingController();
  bool adding = false;

  @override
  void dispose() {
    customCtrl.dispose();
    super.dispose();
  }

  List<(String, String)> get allInterests =>
      [...builtinInterests, ...widget.custom];

  Future<void> _add() async {
    if (adding) return;
    setState(() => adding = true);
    final (ok, msg) = await widget.onAddCustom(customCtrl.text);
    if (!mounted) return;
    setState(() => adding = false);
    if (ok) customCtrl.clear();
    if (msg.isNotEmpty) showSuccess(context, msg);
  }

  Widget _chip(String label, bool on, VoidCallback onTap,
      {VoidCallback? onRemove}) {
    return Press(
      onTap: onTap,
      child: AnimatedContainer(
        duration: dStd,
        curve: springSoft,
        padding: EdgeInsets.fromLTRB(14, 9, onRemove != null ? 8 : 14, 9),
        decoration: BoxDecoration(
          color: on ? espresso : paper,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: on ? espresso : espresso.withValues(alpha: .14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (on) ...[
            Icon(Icons.check, size: 14, color: orange),
            const SizedBox(width: 5),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: on ? cream : espresso)),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.close,
                    size: 14, color: on ? cream : muted),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      body: Stack(children: [
        const Positioned.fill(child: SwissBackdrop(ghost: 'Tune')),
        SafeArea(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
            children: [
              Row(children: [
                Press(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                        color: paper,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: espresso.withValues(alpha: .1))),
                    child: const Icon(Icons.arrow_back, color: espresso),
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text('Tune your feed',
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: espresso)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: orange.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(999)),
                  child: Text('${widget.selected.length} on',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: orange)),
                ),
              ]),
              const SizedBox(height: 14),
              const Text(
                  'Je topic gula select korba, Discover feed e Medium theke oi topic er golpoi ashbe.',
                  style: TextStyle(color: muted, height: 1.55, fontSize: 14.5)),
              const SizedBox(height: 28),
              const SectionHead('01', 'Your interests'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (label, slug) in allInterests)
                  _chip(label, widget.selected.contains(slug), () {
                    widget.onToggle(slug);
                    setState(() {});
                  },
                      onRemove: widget.custom.any((c) => c.$2 == slug)
                          ? () {
                              widget.onRemoveCustom(slug);
                              setState(() {});
                            }
                          : null),
              ]),
              const SizedBox(height: 30),
              const SectionHead('02', 'Nijer interest'),
              Row(children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(999),
                        border:
                            Border.all(color: espresso.withValues(alpha: .1))),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: customCtrl,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _add(),
                      decoration: const InputDecoration(
                        hintText: 'Nijer interest add koro…',
                        hintStyle: TextStyle(color: muted, fontSize: 14),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 13),
                      ),
                      style:
                          const TextStyle(color: espresso, fontSize: 14.5),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Press(
                  onTap: adding ? null : _add,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                        color: orange,
                        borderRadius: BorderRadius.circular(999)),
                    child: Center(
                      child: adding
                          ? const SizedBox(
                              width: 18, height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: cream))
                          : const Text('Add',
                              style: TextStyle(
                                  color: cream,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5)),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              const Text('Custom interest Medium er tag onujayi feed anbe.',
                  style: TextStyle(color: muted, fontSize: 12.5)),
              const SizedBox(height: 34),
              Press(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                      color: espresso,
                      borderRadius: BorderRadius.circular(999)),
                  child: const Center(
                    child: Text('Done — feed dekho',
                        style: TextStyle(
                            color: cream,
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class ReaderPage extends StatefulWidget {
  final Article article;
  const ReaderPage({super.key, required this.article});
  @override
  State<ReaderPage> createState() => _ReaderState();
}

class _ReaderState extends State<ReaderPage> {
  double fontSize = 19;
  double lineHeight = 1.8;
  ReadTheme theme = ReadTheme.light;
  String fontName = 'Serif';
  double margin = 26;
  bool justify = false;
  final scroll = ScrollController();
  double progress = 0;
  String selectedText = '';
  int tickHl = 0, tickNote = 0, tickToc = 0, tickText = 0;
  final headingKeys = <int, GlobalKey>{};
  double _lastSaved = -1;
  List<Map<String, dynamic>> get highlights => Store.list('highlights')
      .where((e) => e['url'] == widget.article.url).toList();
  static const hlColors = <String, Color>{
    'yellow': Color(0xFFFFD54F), 'orange': Color(0xFFFFAB6B),
    'pink': Color(0xFFF48FB1), 'green': Color(0xFFA5D6A7),
  };

  Future<void> addHighlight(String color) async {
    final t = selectedText.trim();
    if (t.isEmpty) return;
    final all = Store.list('highlights');
    if (!all.any((e) => e['url'] == widget.article.url && e['text'] == t)) {
      all.insert(0, {'url': widget.article.url, 'title': widget.article.title,
        'text': t, 'color': color, 'at': DateTime.now().toIso8601String()});
      await Store.setList('highlights', all);
    }
    if (mounted) { setState(() {}); showSuccess(context, 'Highlighted'); }
  }

  void highlightsSheet() {
    showModalBottomSheet(context: context, isScrollControlled: true,
      showDragHandle: true, backgroundColor: paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => StatefulBuilder(builder: (context, setS) {
        final hs = highlights;
        return Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
          child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Highlights (${hs.length})', style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: espresso)),
            const SizedBox(height: 6),
            const Text('Long-press any line in the article, then tap a colour.',
                style: TextStyle(color: muted, height: 1.5)),
            const SizedBox(height: 16),
            if (hs.isEmpty) const Text('No highlights yet in this article.',
                style: TextStyle(color: muted)),
            Flexible(child: ListView(shrinkWrap: true, children: [
              for (final h in hs) Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(left: BorderSide(width: 4,
                        color: hlColors[h['color']] ?? hlColors['yellow']!))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(h['text'] ?? '',
                      style: const TextStyle(height: 1.55, color: espresso))),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () async {
                      final all = Store.list('highlights')
                        ..removeWhere((e) => e['url'] == h['url'] &&
                            e['text'] == h['text'] && e['at'] == h['at']);
                      await Store.setList('highlights', all);
                      setS(() {}); setState(() {});
                    }),
                ])),
            ])),
          ]));
      }));
  }

  // Paint saved highlights inside the article text.
  TextSpan richSpan(String text, TextStyle style) {
    final hs = highlights.where((h) =>
        (h['text'] as String? ?? '').isNotEmpty && text.contains(h['text'])).toList()
      ..sort((a, b) => (b['text'] as String).length.compareTo((a['text'] as String).length));
    if (hs.isEmpty) return TextSpan(text: text, style: style);
    var spans = <TextSpan>[TextSpan(text: text, style: style)];
    for (final h in hs) {
      final needle = h['text'] as String;
      final bg = (hlColors[h['color']] ?? hlColors['yellow']!)
          .withValues(alpha: theme == ReadTheme.dark ? .38 : .55);
      final next = <TextSpan>[];
      for (final sp in spans) {
        final t = sp.text ?? '';
        if (sp.style?.backgroundColor != null || !t.contains(needle)) {
          next.add(sp); continue;
        }
        var i = 0;
        while (true) {
          final j = t.indexOf(needle, i);
          if (j < 0) { if (i < t.length) next.add(TextSpan(text: t.substring(i), style: sp.style)); break; }
          if (j > i) next.add(TextSpan(text: t.substring(i, j), style: sp.style));
          next.add(TextSpan(text: needle,
              style: sp.style?.copyWith(backgroundColor: bg)));
          i = j + needle.length;
        }
      }
      spans = next;
    }
    return TextSpan(children: spans, style: style);
  }

  @override
  void initState() {
    super.initState();
    fontSize = Store.p.getDouble('fontSize') ?? 19;
    lineHeight = Store.p.getDouble('lineHeight') ?? 1.8;
    theme = ReadTheme.values[Store.p.getInt('theme') ?? 0];
fontName = Store.p.getString('readFont') ??
        ((Store.p.getBool('serif') ?? true) ? 'Serif' : 'Sans');
    margin = Store.p.getDouble('margin') ?? 26;
    justify = Store.p.getBool('justify') ?? false;
    scroll.addListener(() {
      if (scroll.hasClients && scroll.position.maxScrollExtent > 0) {
        final pr = (scroll.offset / scroll.position.maxScrollExtent).clamp(0.0, 1.0);
        setState(() => progress = pr);
        if ((pr - _lastSaved).abs() > .02) {
          _lastSaved = pr;
          Store.p.setDouble('pos:${widget.article.url}', pr);
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final savedPos = Store.p.getDouble('pos:${widget.article.url}') ?? 0;
      if (savedPos > .03 && savedPos < .97 && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent * savedPos);
        if (mounted) showSuccess(context, 'Back where you left off');
      }
    });
  }

  @override void dispose(){scroll.dispose();super.dispose();}
  void tocSheet() {
    final heads = <(int, Block)>[
      for (int i = 0; i < widget.article.blocks.length; i++)
        if (widget.article.blocks[i].kind.startsWith('h'))
          (i, widget.article.blocks[i])
    ];
    showModalBottomSheet(context: context, isScrollControlled: true,
      showDragHandle: true, backgroundColor: paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('In this article', style: TextStyle(fontSize: 20,
              fontWeight: FontWeight.w800, color: espresso)),
          const SizedBox(height: 14),
          if (heads.isEmpty)
            const Text('No headings in this article.', style: TextStyle(color: muted)),
          Flexible(child: ListView(shrinkWrap: true, children: [
            for (final (i, b) in heads)
              ListTile(
                contentPadding: EdgeInsets.only(
                    left: b.kind == 'h2' ? 0 : 18, right: 0),
                leading: Container(width: 8, height: 8,
                    decoration: BoxDecoration(color: orange, shape: BoxShape.circle)),
                title: Text(b.text, style: TextStyle(
                    fontWeight: b.kind == 'h2' ? FontWeight.w800 : FontWeight.w600,
                    color: espresso, height: 1.35)),
                onTap: () {
                  Navigator.pop(context);
                  final ctx = headingKeys[i]?.currentContext;
                  if (ctx != null) {
                    Scrollable.ensureVisible(ctx,
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic, alignment: .05);
                  }
                }),
          ])),
        ])));
  }
  Color get bg => switch (theme) {
        ReadTheme.light => paper,
        ReadTheme.sepia => sepiaBg,
        ReadTheme.dark => darkBg,
      };
  Color get ink => theme == ReadTheme.dark ? cream : espresso;
  bool get saved =>
      Store.list('bookmarks').any((e) => e['url'] == widget.article.url);

  Future<void> toggleSave() async {
    var b = Store.list('bookmarks');
    if (saved) {
      b = b.where((e) => e['url'] != widget.article.url).toList();
    } else {
      b.insert(0, {
        'url': widget.article.url,
        'title': widget.article.title,
        'author': widget.article.author,
        'heroImage': widget.article.heroImage,
        'article': widget.article.toJson(),
      });
    }
    await Store.setList('bookmarks', b);
    setState(() {});
    if (mounted && saved) showSuccess(context, 'Saved to your library');
  }

  Future<void> addNote() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StaggerIn(child: AlertDialog(
        backgroundColor: paper,
        title: const Text('Note'),
        content: TextField(
            controller: c,
            maxLines: 5,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Write your note…')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: orange),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      )),
    );
    if (ok == true && c.text.trim().isNotEmpty) {
      final n = Store.list('notes');
      n.insert(0, {
        'url': widget.article.url,
        'title': widget.article.title,
        'text': c.text.trim(),
        'at': DateTime.now().toIso8601String(),
      });
      await Store.setList('notes', n);
      if (mounted) {
        showSuccess(context, 'Note saved');
      }
    }
  }

  Future<void> exportPdf() async {
    try { await _exportPdf(); }
    catch (_) { if (mounted) showSuccess(context, 'PDF export failed, try again'); }
  }
  Future<void> _exportPdf() async {
    final a = widget.article;
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      margin: const pw.EdgeInsets.all(48),
      build: (_) => [
        pw.Text(a.title,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
        if (a.subtitle != null)
          pw.Text(a.subtitle!, style: const pw.TextStyle(fontSize: 13)),
        pw.SizedBox(height: 8),
        pw.Text('${a.author ?? ''} · ${a.readTime} min read · via Path',
            style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 16),
        for (final b in a.blocks)
          if (b.kind != 'img')
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(b.kind == 'li' ? '-  ${b.text}' : b.text,
                  style: pw.TextStyle(
                    fontSize: b.kind.startsWith('h') ? 16 : 12,
                    fontWeight: b.kind.startsWith('h')
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                    fontStyle: b.kind == 'quote'
                        ? pw.FontStyle.italic
                        : pw.FontStyle.normal,
                    lineSpacing: 4,
                  )),
            ),
      ],
    ));
    final dir = await nativeCh.invokeMethod<String>('cacheDir');
    final file = File('$dir/muktopath-article.pdf');
    await file.writeAsBytes(await doc.save());
    await nativeCh.invokeMethod('shareFile', {'path': file.path, 'text': a.title});
  }

  void settingsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: true,
      showDragHandle: true,
      backgroundColor: paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Reading',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: espresso)),
                const SizedBox(height: 18),
                Row(children: [
                  const Text('Text size', style: TextStyle(color: espresso)),
                  const Spacer(),
                  IconButton(
                      onPressed: () => setS(() => setState(() {
                            fontSize = (fontSize - 1).clamp(15, 26);
                            Store.p.setDouble('fontSize', fontSize);
                          })),
                      icon: const Icon(Icons.text_decrease)),
                  SlidingNumber(fontSize.round(),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(
                      onPressed: () => setS(() => setState(() {
                            fontSize = (fontSize + 1).clamp(15, 26);
                            Store.p.setDouble('fontSize', fontSize);
                          })),
                      icon: const Icon(Icons.text_increase)),
                ]),
                Slider(value: fontSize, min: 15, max: 26, divisions: 11,
                    activeColor: orange,
                    onChanged: (v) => setS(() => setState(() {
                          fontSize = v;
                          Store.p.setDouble('fontSize', v);
                        }))),
                Row(children: [
                  const Text('Line height', style: TextStyle(color: espresso)),
                  const Spacer(),
                  for (final (label, v) in [
                    ('Cozy', 1.65),
                    ('Relaxed', 1.8),
                    ('Loose', 2.0)
                  ])
                    Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                            label: Text(label),
                            selected: lineHeight == v,
                            selectedColor: orange.withValues(alpha: .25),
                            onSelected: (_) => setS(() => setState(() {
                                  lineHeight = v;
                                  Store.p.setDouble('lineHeight', v);
                                })))),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  const Text('Theme', style: TextStyle(color: espresso)),
                  const Spacer(),
                  for (final (label, t, c) in [
                    ('Light', ReadTheme.light, paper),
                    ('Sepia', ReadTheme.sepia, sepiaBg),
                    ('Dark', ReadTheme.dark, darkBg),
                  ])
                    Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: Press(
                            onTap: () => setS(() => setState(() {
                                  theme = t;
                                  Store.p.setInt('theme', t.index);
                                })),
                            child: Column(children: [
                              Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                      color: c,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: theme == t
                                              ? orange
                                              : espresso.withValues(alpha: .2),
                                          width: theme == t ? 3 : 1))),
                              const SizedBox(height: 4),
                              Text(label,
                                  style: const TextStyle(fontSize: 12)),
                            ]))),
                ]),
                const SizedBox(height: 14),
                const Text('Font', style: TextStyle(color: espresso)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in readFonts)
                    ChoiceChip(
                        label: Text(f.$1,
                            style: TextStyle(fontFamily: f.$2, fontSize: 15)),
                        selected: fontName == f.$1,
                        selectedColor: orange.withValues(alpha: .25),
                        onSelected: (_) => setS(() => setState(() {
                              fontName = f.$1;
                              Store.p.setString('readFont', f.$1);
                            }))),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  const Text('Margins', style: TextStyle(color: espresso)),
                  const Spacer(),
                  for (final (label, v) in [
                    ('Wide', 18.0),
                    ('Normal', 26.0),
                    ('Narrow', 38.0)
                  ])
                    Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                            label: Text(label),
                            selected: margin == v,
                            selectedColor: orange.withValues(alpha: .25),
                            onSelected: (_) => setS(() => setState(() {
                                  margin = v;
                                  Store.p.setDouble('margin', v);
                                })))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  const Text('Justify text', style: TextStyle(color: espresso)),
                  const Spacer(),
                  SpringSwitch(
                      value: justify,
                      onChanged: (v) => setS(() => setState(() {
                            justify = v;
                            Store.p.setBool('justify', v);
                          }))),
                ]),
                const SizedBox(height: 8),
                const Text('Accent', style: TextStyle(color: espresso)),
                const SizedBox(height: 10),
                Wrap(spacing: 12, children: [
                  for (int i = 0; i < accentChoices.length; i++)
                    Press(
                        onTap: () => setS(() {
                              accentNotifier.value = accentChoices[i].$2;
                              Store.p.setInt('accent', i);
                            }),
                        child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                                color: accentChoices[i].$2,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: accentNotifier.value ==
                                            accentChoices[i].$2
                                        ? espresso
                                        : Colors.transparent,
                                    width: 3)))),
                ]),
              ]),
        ),
      ),
    );
  }

  Widget block(Block b, {bool dropCap = false, int index = -1}) {
    final base = TextStyle(
        fontSize: fontSize,
        height: lineHeight,
        letterSpacing: .1,
        color: ink,
        fontFamily: fontFamilyOf(fontName));
    switch (b.kind) {
      case 'h2':
        return Padding(key: headingKeys.putIfAbsent(index, () => GlobalKey()),
            padding: const EdgeInsets.only(top: 28, bottom: 10),
            child: Text.rich(richSpan(b.text, base.copyWith(
                    fontSize: fontSize + 7,
                    fontWeight: FontWeight.w800,
                    height: 1.3))));
      case 'h3':
        return Padding(key: headingKeys.putIfAbsent(index, () => GlobalKey()),
            padding: const EdgeInsets.only(top: 22, bottom: 8),
            child: Text.rich(richSpan(b.text, base.copyWith(
                    fontSize: fontSize + 4,
                    fontWeight: FontWeight.w800,
                    height: 1.35))));
      case 'h4':
        return Padding(key: headingKeys.putIfAbsent(index, () => GlobalKey()),
            padding: const EdgeInsets.only(top: 18, bottom: 6),
            child:
                Text.rich(richSpan(b.text, base.copyWith(fontWeight: FontWeight.w800))));
      case 'quote':
        return Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
                border: Border(left: BorderSide(color: orange, width: 3))),
            child: Text.rich(richSpan(b.text, base.copyWith(fontStyle: FontStyle.italic))));
      case 'li':
      case 'oli':
        return Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.kind == 'li' ? '•  ' : '–  ',
                  style:
                      base.copyWith(color: orange, fontWeight: FontWeight.w800)),
              Expanded(child: Text.rich(richSpan(b.text, base))),
            ]));
      case 'pre':
        return Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: theme == ReadTheme.dark ? darkPaper : cream,
                borderRadius: BorderRadius.circular(12)),
            child: Text(b.text,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: fontSize - 4,
                    height: 1.5,
                    color: ink)));
      case 'img':
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(b.src!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink())));
      case 'caption':
        return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(b.text,
                textAlign: TextAlign.center,
                style: base.copyWith(
                    fontSize: fontSize - 5,
                    color: ink.withValues(alpha: .6))));
      default:
        if (dropCap && b.text.length > 40) {
          return Padding(padding: const EdgeInsets.only(bottom: 18),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: b.text[0], style: base.copyWith(
                  fontSize: fontSize * 2.6, height: 1.0, color: orange,
                  fontWeight: FontWeight.w800)),
              richSpan(b.text.substring(1), base),
            ])));
        }
        return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Text.rich(richSpan(b.text, base),
                textAlign: justify ? TextAlign.justify : TextAlign.start));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.article;
    return AnimatedContainer(duration: dStd, curve: easeOut, color: bg, child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: ink,
        elevation: 0,
        title:
            const Text('Path', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
              icon: AnimIcon(AnimIconKind.bookmark, active: saved,
                  color: saved ? orange : ink),
              onPressed: toggleSave),
          IconButton(
              icon: Badge(isLabelVisible: highlights.isNotEmpty,
                  label: Text('${highlights.length}'),
                  child: AnimIcon(AnimIconKind.highlight,
                      active: tickHl > 0, tick: tickHl, color: ink)),
              onPressed: () { setState(() => tickHl++); highlightsSheet(); }),
          IconButton(
              icon: AnimIcon(AnimIconKind.note,
                  active: tickNote > 0, tick: tickNote, color: ink),
              onPressed: () { setState(() => tickNote++); addNote(); }),
          IconButton(
              icon: AnimIcon(AnimIconKind.list,
                  active: tickToc > 0, tick: tickToc, color: ink),
              onPressed: () { setState(() => tickToc++); tocSheet(); }),
          IconButton(
              icon: AnimIcon(AnimIconKind.text,
                  active: tickText > 0, tick: tickText, color: ink),
              onPressed: () { setState(() => tickText++); settingsSheet(); }),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'share') nativeCh.invokeMethod('shareText', {'text': '${a.title}\n${a.url}'});
              if (v == 'original' && a.url.startsWith('http')) {
nativeCh.invokeMethod('openUrl', {'url': a.url});
              }
              if (v == 'pdf') exportPdf();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'share', child: Text('Share link')),
              PopupMenuItem(value: 'original', child: Text('Open original')),
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
            ],
          ),
        ],
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: TweenAnimationBuilder<double>(tween: Tween(end: progress), duration: dMicro, curve: easeOut, builder: (_,v,__)=>LinearProgressIndicator(
                value: v,
                minHeight: 3,
                backgroundColor: ink.withValues(alpha: .08),
                color: orange))),
      ),
      body: Stack(children: [
      SelectionArea(
        onSelectionChanged: (c) => selectedText = c?.plainText ?? '',
        contextMenuBuilder: (context, editableTextState) {
          Widget dot(String name) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () { addHighlight(name); editableTextState.hideToolbar(); },
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
              child: Container(width: 26, height: 26, decoration: BoxDecoration(
                  color: hlColors[name], shape: BoxShape.circle,
                  border: Border.all(color: espresso.withValues(alpha: .25))))));
          return AdaptiveTextSelectionToolbar(
            anchors: editableTextState.contextMenuAnchors,
            children: [
              dot('yellow'), dot('orange'), dot('pink'), dot('green'),
              TextButton(onPressed: () {
                  Clipboard.setData(ClipboardData(text: selectedText));
                  editableTextState.hideToolbar();
                  showSuccess(context, 'Copied');
                }, child: const Text('Copy')),
              TextButton(onPressed: () {
                  editableTextState.hideToolbar(); addNote();
                }, child: const Text('Note')),
            ]);
        },
        child: ListView(
        physics: const BouncingScrollPhysics(),
        controller: scroll,
        padding: EdgeInsets.fromLTRB(margin, 22, margin, 96),
        children: [
          Text(a.title,
              style: TextStyle(
                  fontSize: 34,
                  height: 1.16,
                  letterSpacing: -.6,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  fontFamily: fontFamilyOf(fontName))),
          if (a.subtitle != null && a.subtitle!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(a.subtitle!,
                style: TextStyle(
                    fontSize: 18, height: 1.5, color: ink.withValues(alpha: .65))),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Container(width: 36, height: 3, color: orange),
            const SizedBox(width: 12),
            Expanded(
                child: Text(
                    '${a.author ?? 'Unknown author'} · ${a.readTime} min read · ${a.wordCount} words · via ${a.source}',
                    style: TextStyle(
                        fontSize: 13, color: ink.withValues(alpha: .6)))),
          ]),
          if (a.heroImage != null && a.heroImage!.startsWith('http')) ...[
            const SizedBox(height: 22),
            ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(a.heroImage!,
                    fit: BoxFit.cover,
                    frameBuilder: (_, child, frame, __) => AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: dStd, curve: easeOut, child: child),
                    loadingBuilder: (_, child, pr) => pr == null
                        ? child
                        : const ShimmerBox(h: 210),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          ],
          const SizedBox(height: 24),
          Row(children: [
            Container(width: 44, height: 2, color: orange),
            const SizedBox(width: 8),
            Container(width: 8, height: 8,
                decoration: BoxDecoration(color: orange, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Container(height: 1, color: ink.withValues(alpha: .14))),
          ]),
          const SizedBox(height: 26),
          for (int i = 0; i < a.blocks.length; i++)
            block(a.blocks[i], index: i,
                dropCap: a.blocks[i].kind == 'p' &&
                    a.blocks.take(i).every((e) => e.kind != 'p')),
          const SizedBox(height: 32),
          const Center(child: LogoMark(size: 36)),
          const SizedBox(height: 10),
          Text('Read wall-free with Path',
              textAlign: TextAlign.center,
              style: TextStyle(color: ink.withValues(alpha: .55), fontSize: 13)),
        ],
      )),
      Positioned(left: 0, right: 0, bottom: 18,
        child: Center(child: IgnorePointer(child: AnimatedContainer(
          duration: dStd, curve: spring,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(color: espresso.withValues(alpha: .92),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [BoxShadow(color: espresso.withValues(alpha: .25),
                  blurRadius: 18, offset: const Offset(0, 6))]),
          child: Text('${(progress * 100).round()}%  ·  '
              '${((1 - progress) * a.readTime).ceil()} min left  ·  long-press to highlight',
              style: const TextStyle(color: cream, fontSize: 12.5,
                  fontWeight: FontWeight.w700)))))),
      ]),
    ));
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 32), children: [
      const PageHead('MAKE IT YOURS', 'Settings',
          'Your name, your look, your data.'),
      const SizedBox(height: 28),
      TextFormField(
        initialValue: Store.p.getString('name') ?? '',
        decoration: const InputDecoration(
            labelText: 'Your name', border: OutlineInputBorder()),
        onChanged: (v) => Store.p.setString('name', v),
      ),
      const SizedBox(height: 28),
      // Customize opens its own page: app font, reading font,
      // accent, theme and reading comfort all live there.
      Press(
        onTap: () => Navigator.of(context)
            .push(springRoute(const CustomizePage())),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: espresso, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                  color: orange, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.tune, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Customize',
                        style: TextStyle(
                            color: cream,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 3),
                    Text('App font, reading font, accent, theme',
                        style: TextStyle(color: Color(0xFFCBBBA9), height: 1.4)),
                  ]),
            ),
            const Icon(Icons.arrow_forward_ios, color: cream, size: 18),
          ]),
        ),
      ),
      const SizedBox(height: 36),
      const SectionHead('01', 'Your data'),
      OutlinedButton.icon(
        onPressed: () async {
          await Store.setList('history', []);
          await Store.setList('bookmarks', []);
          await Store.setList('notes', []);
          await Store.setList('highlights', []);
          await Store.setList('discoverCache', []);
          if (mounted) {
            showSuccess(context, 'All reading data cleared');
          }
        },
        icon: const Icon(Icons.delete_outline, color: Color(0xFFA8321F)),
        label: const Text('Clear all reading data',
            style: TextStyle(color: Color(0xFFA8321F))),
      ),
      const SizedBox(height: 36),
      const Row(children: [
        LogoMark(size: 36),
        SizedBox(width: 12),
        Expanded(child: Text('Path v2.7\nRead freely, every time.',
            style: TextStyle(color: muted, height: 1.5))),
      ]),
    ]);
  }
}

// All customization in one place, opened from Settings > Customize.
class CustomizePage extends StatefulWidget {
  const CustomizePage({super.key});
  @override
  State<CustomizePage> createState() => _CustomizeState();
}

class _CustomizeState extends State<CustomizePage> {
  @override
  Widget build(BuildContext context) {
    final appFontName = Store.p.getString('appFont') ?? 'Serif';
    final fontName = Store.p.getString('readFont') ?? 'Serif';
    final themeIdx = Store.p.getInt('theme') ?? 0;
    final accentIdx = Store.p.getInt('accent') ?? 0;
    final fontSize = Store.p.getDouble('fontSize') ?? 19;
    return Scaffold(
      backgroundColor: cream,
      body: Stack(children: [
        const Positioned.fill(child: SwissBackdrop(ghost: 'Aa')),
        SafeArea(
          child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
              children: [
                Row(children: [
                  Press(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                          color: paper,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: espresso.withValues(alpha: .1))),
                      child: const Icon(Icons.arrow_back, color: espresso),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Text('Customize',
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: espresso)),
                ]),
                const SizedBox(height: 28),
                const SectionHead('01', 'App font'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in appFonts)
                    ChoiceChip(
                        label: Text(f.$1,
                            style: TextStyle(fontFamily: f.$2, fontSize: 16)),
                        selected: appFontName == f.$1,
                        selectedColor: orange.withValues(alpha: .25),
                        onSelected: (_) => setState(() {
                              Store.p.setString('appFont', f.$1);
                              appFontNotifier.value = f.$2;
                            })),
                ]),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: espresso.withValues(alpha: .08))),
                  child: const Text(
                      'Path — Read any Medium article, wall-free.',
                      style: TextStyle(
                          fontSize: 18, height: 1.5, color: espresso)),
                ),
                const SizedBox(height: 28),
                const SectionHead('02', 'Reading font'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in readFonts)
                    ChoiceChip(
                        label: Text(f.$1,
                            style: TextStyle(fontFamily: f.$2, fontSize: 16)),
                        selected: fontName == f.$1,
                        selectedColor: orange.withValues(alpha: .25),
                        onSelected: (_) => setState(
                            () => Store.p.setString('readFont', f.$1))),
                ]),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: espresso.withValues(alpha: .08))),
                  child: Text('The quick brown fox reads at dawn, wall-free.',
                      style: TextStyle(
                          fontFamily: fontFamilyOf(fontName),
                          fontSize: fontSize,
                          height: 1.6,
                          color: espresso)),
                ),
                const SizedBox(height: 28),
                const SectionHead('03', 'Accent colour'),
                Wrap(spacing: 14, runSpacing: 10, children: [
                  for (int i = 0; i < accentChoices.length; i++)
                    Press(
                        onTap: () => setState(() {
                              accentNotifier.value = accentChoices[i].$2;
                              Store.p.setInt('accent', i);
                            }),
                        child: Column(children: [
                          Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                  color: accentChoices[i].$2,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: accentIdx == i
                                          ? espresso
                                          : Colors.transparent,
                                      width: 3))),
                          const SizedBox(height: 5),
                          Text(accentChoices[i].$1,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: espresso)),
                        ])),
                ]),
                const SizedBox(height: 28),
                const SectionHead('04', 'Reading theme'),
                Row(children: [
                  for (final (label, idx, c) in [
                    ('Light', 0, paper),
                    ('Sepia', 1, sepiaBg),
                    ('Dark', 2, darkBg),
                  ])
                    Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Press(
                            onTap: () =>
                                setState(() => Store.p.setInt('theme', idx)),
                            child: Column(children: [
                              Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                      color: c,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: themeIdx == idx
                                              ? orange
                                              : espresso.withValues(alpha: .2),
                                          width: themeIdx == idx ? 3 : 1))),
                              const SizedBox(height: 5),
                              Text(label,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: espresso)),
                            ]))),
                ]),
                const SizedBox(height: 28),
                const SectionHead('05', 'Text size'),
                Row(children: [
                  const Icon(Icons.text_decrease, color: muted),
                  Expanded(
                      child: Slider(
                          value: fontSize,
                          min: 15,
                          max: 26,
                          divisions: 11,
                          activeColor: orange,
                          onChanged: (v) => setState(
                              () => Store.p.setDouble('fontSize', v)))),
                  const Icon(Icons.text_increase, color: muted),
                  const SizedBox(width: 8),
                  SlidingNumber(fontSize.round(),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 28),
                SpringAccordion(
                  title: 'Reading comfort',
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Line height',
                            style: TextStyle(color: espresso)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, children: [
                          for (final (label, v) in [
                            ('Cozy', 1.65),
                            ('Relaxed', 1.8),
                            ('Loose', 2.0)
                          ])
                            ChoiceChip(
                                label: Text(label),
                                selected:
                                    (Store.p.getDouble('lineHeight') ?? 1.8) ==
                                        v,
                                selectedColor: orange.withValues(alpha: .25),
                                onSelected: (_) => setState(() =>
                                    Store.p.setDouble('lineHeight', v))),
                        ]),
                        const SizedBox(height: 16),
                        const Text('Margins',
                            style: TextStyle(color: espresso)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, children: [
                          for (final (label, v) in [
                            ('Wide', 18.0),
                            ('Normal', 26.0),
                            ('Narrow', 38.0)
                          ])
                            ChoiceChip(
                                label: Text(label),
                                selected:
                                    (Store.p.getDouble('margin') ?? 26) == v,
                                selectedColor: orange.withValues(alpha: .25),
                                onSelected: (_) => setState(
                                    () => Store.p.setDouble('margin', v))),
                        ]),
                        const SizedBox(height: 14),
                        Row(children: [
                          const Text('Justify text',
                              style: TextStyle(color: espresso)),
                          const Spacer(),
                          SpringSwitch(
                              value: Store.p.getBool('justify') ?? false,
                              onChanged: (v) => setState(
                                  () => Store.p.setBool('justify', v))),
                        ]),
                      ]),
                ),
              ]),
        ),
      ]),
    );
  }
}
