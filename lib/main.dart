import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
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

const sepiaBg = Color(0xFFF1E4C8);
const darkBg = Color(0xFF171310);
const darkPaper = Color(0xFF221A14);

// ---- App style system (Customize: theme, buttons, cards, sizing) ----
// cream/paper/espresso/muted are palette getters, so picking a theme
// in Customize repaints the whole app, not just the reader.
class AppPalette {
  final String name;
  final Color bg, surface, ink, mutedInk;
  const AppPalette(this.name, this.bg, this.surface, this.ink, this.mutedInk);
}
const appPalettes = <AppPalette>[
  AppPalette('Cream', Color(0xFFF6F1E7), Color(0xFFFBF7EE),
      Color(0xFF2A1D13), Color(0xFF6E5A4E)),
  AppPalette('Porcelain', Color(0xFFF3F3F1), Color(0xFFFFFFFF),
      Color(0xFF191919), Color(0xFF6E6E6E)),
  AppPalette('Sepia', Color(0xFFF1E4C8), Color(0xFFF8EED6),
      Color(0xFF3B2A17), Color(0xFF7D6750)),
  AppPalette('Midnight', Color(0xFF161210), Color(0xFF221A15),
      Color(0xFFF2E8D8), Color(0xFFA8937C)),
  AppPalette('Forest', Color(0xFFE8EFE4), Color(0xFFF4F8EF),
      Color(0xFF1D2B1D), Color(0xFF5E705E)),
  AppPalette('Rose', Color(0xFFF7E9E2), Color(0xFFFDF4EE),
      Color(0xFF35201A), Color(0xFF87665A)),
];

class StyleState {
  int palette = 0; // appPalettes index
  int button = 0; // 0 pill, 1 rounded, 2 sharp, 3 outline pill
  int card = 0; // 0 editorial, 1 boxed, 2 compact
  int size = 1; // 0 small, 1 medium, 2 large
}
final styleState = StyleState();
final styleNotifier = ValueNotifier<int>(0);
void bumpStyle() => styleNotifier.value++;

AppPalette get palette => appPalettes[styleState.palette.clamp(0, appPalettes.length - 1)];
Color get cream => palette.bg;
Color get paper => palette.surface;
Color get espresso => palette.ink;
Color get muted => palette.mutedInk;

double get uiScale => const [0.92, 1.0, 1.12][styleState.size.clamp(0, 2)];
double get btnRadius => const [999.0, 18.0, 7.0, 999.0][styleState.button.clamp(0, 3)];
bool get btnOutline => styleState.button == 3;
const buttonStyleNames = ['Pill', 'Rounded', 'Sharp', 'Outline'];
const cardStyleNames = ['Editorial', 'Boxed', 'Compact'];
const sizeNames = ['Small', 'Medium', 'Large'];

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
        Flexible(child:Text(text,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:cream,fontWeight:FontWeight.w700))),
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

// ---- Visual elements: ghost type, shapes (no dot grid) ----
class SwissBackdrop extends StatelessWidget {
  final String ghost;
  SwissBackdrop({super.key, this.ghost = 'Path'});
  @override
  Widget build(BuildContext context) => IgnorePointer(child: Stack(children: [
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
      ]));
}

class SectionHead extends StatelessWidget {
  final String no, title;
  final Widget? trailing;
  SectionHead(this.no, this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14, top: 4),
        child: Row(children: [
          Text(no, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
              color: orange, letterSpacing: 1.5)),
          const SizedBox(width: 10),
          Flexible(child: Text(title, maxLines: 1, softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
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
  EmptyState(this.icon, this.title, this.body, {super.key});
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
              decoration: BoxDecoration(color: espresso, shape: BoxShape.circle),
              child: Icon(icon, color: orange, size: 27)),
          ])),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800,
                  color: espresso, letterSpacing: -.3)),
          const SizedBox(height: 7),
          Text(body, textAlign: TextAlign.center,
              style: TextStyle(color: muted, height: 1.55, fontSize: 14)),
        ]),
      ));
}

class PageHead extends StatelessWidget {
  final String eyebrow, title, sub;
  PageHead(this.eyebrow, this.title, this.sub, {super.key});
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
          Text(title, style: TextStyle(fontSize: 38, height: 1.05,
              fontWeight: FontWeight.w800, color: espresso, letterSpacing: -1)),
          const SizedBox(height: 8),
          Text(sub, style: TextStyle(color: muted, height: 1.55, fontSize: 15)),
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
    styleNotifier.addListener(() { if (mounted) setState(() {}); });
    Store.init().then((_) {
      final ai = Store.p.getInt('accent') ?? 0;
      if (ai >= 0 && ai < accentChoices.length) {
        accentNotifier.value = accentChoices[ai].$2;
      }
      styleState.palette = (Store.p.getInt('palette') ?? 0).clamp(0, appPalettes.length - 1);
      styleState.button = (Store.p.getInt('btnStyle') ?? 0).clamp(0, 3);
      styleState.card = (Store.p.getInt('cardStyle') ?? 0).clamp(0, 2);
      styleState.size = (Store.p.getInt('uiSize') ?? 1).clamp(0, 2);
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
          colorScheme: ColorScheme.fromSeed(
              seedColor: orange, surface: paper,
              brightness: cream.computeLuminance() < .25
                  ? Brightness.dark : Brightness.light),
          fontFamily: appFontNotifier.value,
          pageTransitionsTheme: const PageTransitionsTheme(builders: {
            TargetPlatform.android: SwipeTransitionsBuilder(),
            TargetPlatform.iOS: SwipeTransitionsBuilder(),
          }),
        ),
        home: ready
            ? (onboarded ? HomePage() : OnboardingPage(onDone: () => setState(() => onboarded = true)))
            : Scaffold(
                body: Center(child: CircularProgressIndicator(color: orange))),
      );
}

class LogoMark extends StatelessWidget {
  final double size;
  LogoMark({super.key, this.size = 40});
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
  MotionTitle({super.key, this.delayMs = 0});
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
    final titleStyle = TextStyle(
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
enum AnimIconKind { book, bookmark, note, gear, highlight, list, text, discover, search, sliders, refresh, close, back }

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

/// Premium line icons, drawn by hand: one consistent 1.8 stroke,
/// round caps/joins, optical sizing on a 24 grid, a soft accent
/// fill that fades in when active. No stock Material glyphs.
class _AnimIconPainter extends CustomPainter {
  final AnimIconKind kind;
  final Color color;
  final double pose; // 0 = rest/inactive, 1 = active (may overshoot)
  final double t;
  _AnimIconPainter(this.kind, this.color, this.pose, this.t);
  Paint get stroke => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint get thin => stroke..strokeWidth = 1.4;
  Paint get fill => Paint()..color = color;
  Paint soft(double a) => Paint()..color = color.withValues(alpha: a);

  @override
  void paint(Canvas c, Size s) {
    final u = s.width / 24;
    c.save();
    c.scale(u);
    final p = pose.clamp(-.2, 1.2);
    final pc = p.clamp(0.0, 1.0);
    switch (kind) {
      case AnimIconKind.discover:
        // Story stack: two feed cards fanned apart, front card
        // carrying an image dot and headline lines. Active fans
        // wider and the front card fills in — same 1.8 stroke,
        // round joins and soft fill as the rest of the set.
        final fan = .10 + .16 * pc; // radians of fan
        // Back card, rotated left.
        c.save();
        c.translate(12, 12);
        c.rotate(-fan);
        c.translate(-12, -12);
        final back = RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.4, 4.2, 13.2, 15.6),
            const Radius.circular(3.4));
        c.drawRRect(back, soft(.05 + .07 * pc));
        c.drawRRect(back, stroke);
        c.restore();
        // Front card, rotated right, lifted when active.
        c.save();
        c.translate(12, 12 - 1.1 * pc);
        c.rotate(fan * .72);
        c.translate(-12, -12);
        final front = RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.4, 4.2, 13.2, 15.6),
            const Radius.circular(3.4));
        c.drawRRect(front, Paint()..color = paper);
        c.drawRRect(front, soft(.10 + .22 * pc));
        c.drawRRect(front, stroke);
        // Image dot + headline lines inside the front card.
        c.drawCircle(const Offset(9.3, 8.6), 1.9, soft(.35 + .65 * pc));
        c.drawCircle(const Offset(9.3, 8.6), 1.9, thin);
        final lp = Paint()
          ..color = color.withValues(alpha: .65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        c.drawLine(const Offset(8.2, 13.4), const Offset(15.8, 13.4), lp);
        c.drawLine(const Offset(8.2, 16.6),
            Offset(8.2 + 5.2 * (.45 + .55 * pc), 16.6), lp);
        c.restore();
        // Spark at the top-right corner, grows in when active.
        if (pc > .05) {
          final r = 2.5 * pc;
          final spark = Path()
            ..moveTo(19.6, 2.8 - r * .4)
            ..quadraticBezierTo(19.6, 4.6, 19.6 + r, 4.6)
            ..quadraticBezierTo(19.6, 4.6, 19.6, 4.6 + r)
            ..quadraticBezierTo(19.6, 4.6, 19.6 - r, 4.6)
            ..quadraticBezierTo(19.6, 4.6, 19.6, 4.6 - r)
            ..close();
          c.drawPath(spark, soft(.25 + .75 * pc));
        }
      case AnimIconKind.bookmark:
        // Rounded-shoulder ribbon; fills and drops in when saved.
        final drop = (1 - p) * -1.8;
        final pop = 1 + .12 * math.sin(t * math.pi);
        c.translate(12, 12 + drop);
        c.scale(pop);
        c.translate(-12, -12);
        final ribbon = Path()
          ..moveTo(6.8, 20.4)
          ..lineTo(6.8, 5.6)
          ..quadraticBezierTo(6.8, 3.6, 8.8, 3.6)
          ..lineTo(15.2, 3.6)
          ..quadraticBezierTo(17.2, 3.6, 17.2, 5.6)
          ..lineTo(17.2, 20.4)
          ..lineTo(12, 16.2)
          ..close();
        if (pc > 0) c.drawPath(ribbon, soft(.22 + .78 * pc));
        c.drawPath(ribbon, stroke);
        // inner fold line, fades as the fill takes over
        if (pc < .9) {
          c.drawLine(const Offset(9.6, 6.6), const Offset(9.6, 15.4),
              Paint()
                ..color = color.withValues(alpha: .35 * (1 - pc))
                ..strokeWidth = 1.4
                ..strokeCap = StrokeCap.round);
        }
      case AnimIconKind.note:
        // Rounded page, folded corner, lines draw in staggered.
        final page = Path()
          ..moveTo(6.2, 20.6)
          ..lineTo(6.2, 5.4)
          ..quadraticBezierTo(6.2, 3.4, 8.2, 3.4)
          ..lineTo(14.2, 3.4)
          ..lineTo(18.4, 7.6)
          ..lineTo(18.4, 18.6)
          ..quadraticBezierTo(18.4, 20.6, 16.4, 20.6)
          ..close();
        c.drawPath(page, soft(.06 + .1 * pc));
        c.drawPath(page, stroke);
        final fold = Path()
          ..moveTo(14.2, 3.4)
          ..lineTo(14.2, 6.8)
          ..quadraticBezierTo(14.2, 7.6, 15, 7.6)
          ..lineTo(18.4, 7.6)
          ..close();
        c.drawPath(fold, soft(.25 + .35 * pc));
        c.drawPath(fold, thin);
        for (int i = 0; i < 3; i++) {
          final lp = ((p * 1.5) - i * .28).clamp(0.0, 1.0);
          if (lp <= 0) continue;
          final y = 11.6 + i * 3.3;
          c.drawLine(Offset(9.2, y),
              Offset(9.2 + (i == 2 ? 3.8 : 6.2) * lp, y),
              stroke..strokeWidth = 1.6);
        }
      case AnimIconKind.gear:
        // Real gear: eight rounded teeth on a ring, hub in middle.
        c.translate(12, 12);
        c.rotate(p * math.pi / 2.4);
        c.translate(-12, -12);
        final gear = Path();
        for (int i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          Offset pt(double r, double da) =>
              Offset(12 + r * math.cos(a + da), 12 + r * math.sin(a + da));
          if (i == 0) gear.moveTo(pt(6.4, -.30).dx, pt(6.4, -.30).dy);
          gear.lineTo(pt(8.9, -.17).dx, pt(8.9, -.17).dy);
          gear.quadraticBezierTo(pt(9.4, 0).dx, pt(9.4, 0).dy,
              pt(8.9, .17).dx, pt(8.9, .17).dy);
          gear.lineTo(pt(6.4, .30).dx, pt(6.4, .30).dy);
          gear.arcToPoint(pt(6.4, math.pi / 4 - .30),
              radius: const Radius.circular(6.4));
        }
        gear.close();
        c.drawPath(gear, soft(.07 + .13 * pc));
        c.drawPath(gear, stroke);
        c.drawCircle(const Offset(12, 12), 3.1, stroke);
        c.drawCircle(const Offset(12, 12), 1.4, soft(.35 + .65 * pc));
      case AnimIconKind.book:
        final spread = 4.6 + 3.6 * p;
        final lift = 1.6 * p;
        final left = Path()
          ..moveTo(12, 6.4 - lift)
          ..cubicTo(9.4, 5.2 - lift, 6.4, 5, 12 - spread, 5.8)
          ..lineTo(12 - spread, 18.4)
          ..cubicTo(7, 17.8, 9.8, 18.2, 12, 19.4 - lift)
          ..close();
        final right = Path()
          ..moveTo(12, 6.4 - lift)
          ..cubicTo(14.6, 5.2 - lift, 17.6, 5, 12 + spread, 5.8)
          ..lineTo(12 + spread, 18.4)
          ..cubicTo(17, 17.8, 14.2, 18.2, 12, 19.4 - lift)
          ..close();
        c.drawPath(left, soft(.05 + .09 * pc));
        c.drawPath(right, soft(.05 + .09 * pc));
        c.drawPath(left, stroke);
        c.drawPath(right, stroke);
        c.drawLine(Offset(12, 6.4 - lift), Offset(12, 19.4 - lift), thin);
        if (pc > .15) {
          final a = ((pc - .15) / .85).clamp(0.0, 1.0);
          final lp = Paint()
            ..color = color.withValues(alpha: .55 * a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round;
          c.drawLine(const Offset(6, 9.4), Offset(6 + 3.2 * a, 9.7), lp);
          c.drawLine(const Offset(6, 12.6), Offset(6 + 3.2 * a, 12.9), lp);
          c.drawLine(Offset(18 - 3.2 * a, 9.7), const Offset(18, 9.4), lp);
          c.drawLine(Offset(18 - 3.2 * a, 12.9), const Offset(18, 12.6), lp);
        }
      case AnimIconKind.highlight:
        final marker = Path()
          ..moveTo(14.6, 3.4)
          ..lineTo(20.2, 9)
          ..lineTo(11.4, 17.8)
          ..lineTo(6.8, 17.2)
          ..lineTo(6.2, 12.6)
          ..close();
        c.drawPath(marker, soft(.08 + .14 * pc));
        c.drawPath(marker, stroke);
        c.drawLine(const Offset(12.9, 6.1), const Offset(17.9, 11.1), thin);
        final hl = Paint()
          ..color = color
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        c.drawLine(const Offset(4, 21), Offset(4 + 16 * pc, 21), hl);
      case AnimIconKind.list:
        for (int i = 0; i < 3; i++) {
          final lp = ((p * 1.5) - i * .28).clamp(0.0, 1.0);
          final y = 6.5 + i * 5.5;
          final dx = (1 - lp) * 4;
          c.drawCircle(Offset(5.2 + dx, y), 1.6, soft(.4 + .6 * lp));
          c.drawLine(Offset(9.6 + dx, y),
              Offset(9.6 + dx + (i == 1 ? 6.6 : 9.6) * lp, y),
              stroke..strokeWidth = 1.9);
        }
      case AnimIconKind.text:
        final pop = .9 + .1 * p;
        c.translate(12, 11);
        c.scale(pop);
        c.translate(-12, -11);
        final a = Path()
          ..moveTo(6.8, 18)
          ..lineTo(12, 4.8)
          ..lineTo(17.2, 18);
        c.drawPath(a, stroke);
        c.drawLine(const Offset(9.1, 13.6), const Offset(14.9, 13.6), thin);
        c.drawLine(const Offset(5, 21.4), Offset(5 + 14 * pc, 21.4),
            stroke..strokeWidth = 2.2);
      case AnimIconKind.search:
        c.drawCircle(const Offset(10.8, 10.8), 6.6, stroke);
        c.drawCircle(const Offset(10.8, 10.8), 6.6, soft(.05));
        c.drawLine(const Offset(15.8, 15.8), const Offset(20.4, 20.4),
            stroke..strokeWidth = 2.1);
        // glass glint
        c.drawArc(Rect.fromCircle(center: const Offset(10.8, 10.8), radius: 4.4),
            -2.4, 1.1, false,
            Paint()
              ..color = color.withValues(alpha: .45)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..strokeCap = StrokeCap.round);
      case AnimIconKind.sliders:
        // Three rails, knobs slide to their tuned spots.
        const ys = [7.0, 12.0, 17.0];
        const rest = [8.5, 15.5, 10.5];
        const tuned = [15.5, 8.5, 14.5];
        for (int i = 0; i < 3; i++) {
          c.drawLine(Offset(4, ys[i]), Offset(20, ys[i]),
              Paint()
                ..color = color.withValues(alpha: .4)
                ..strokeWidth = 1.8
                ..strokeCap = StrokeCap.round);
          final x = rest[i] + (tuned[i] - rest[i]) * pc;
          c.drawCircle(Offset(x, ys[i]), 2.7, fill);
          c.drawCircle(Offset(x, ys[i]), 1.1,
              Paint()..color = Colors.white.withValues(alpha: .92));
        }
      case AnimIconKind.refresh:
        c.translate(12, 12);
        c.rotate(p * math.pi * 1.5);
        c.translate(-12, -12);
        c.drawArc(Rect.fromCircle(center: const Offset(12, 12), radius: 7.6),
            -.5, 4.6, false, stroke);
        final tipA = -.5 + 4.6;
        final tip = Offset(12 + 7.6 * math.cos(tipA), 12 + 7.6 * math.sin(tipA));
        final head = Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - 4.4, tip.dy - .6)
          ..lineTo(tip.dx - .8, tip.dy + 4.2)
          ..close();
        c.drawPath(head, fill);
      case AnimIconKind.close:
        final d = 5.4 * (.7 + .3 * pc);
        c.drawLine(Offset(12 - d, 12 - d), Offset(12 + d, 12 + d), stroke);
        c.drawLine(Offset(12 + d, 12 - d), Offset(12 - d, 12 + d), stroke);
      case AnimIconKind.back:
        final dx = (1 - pc) * 2;
        c.drawLine(Offset(19 - dx, 12), Offset(5.6 - dx, 12),
            stroke..strokeWidth = 2);
        final head = Path()
          ..moveTo(11 - dx, 5.8)
          ..lineTo(5.2 - dx, 12)
          ..lineTo(11 - dx, 18.2);
        c.drawPath(head, stroke..strokeWidth = 2);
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
  const AnimCheck(this.value, {super.key, this.color = const Color(0xFFF6F1E7), this.size = 17});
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
                        style: TextStyle(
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
  CornerMarks({super.key, required this.child});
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


/// iOS liquid-glass pill nav (demo approved): one static backdrop
/// blur layer, translucent frosted fill, specular rim highlight.
/// Performance on the Helio 150: exactly one BackdropFilter, the
/// blur itself never animates, and the active pill moves by
/// transform only — no layout animation, no extra blur layers.
class _MorphTabBar extends StatelessWidget{
  final int tab; final ValueChanged<int> onTap;
  const _MorphTabBar({required this.tab,required this.onTap});
  @override Widget build(BuildContext context){
    const items=[(AnimIconKind.discover,'Discover'),
      (AnimIconKind.search,'Search'),
      (AnimIconKind.bookmark,'Saved'),
      (AnimIconKind.note,'Notes'),
      (AnimIconKind.gear,'Settings')];
    // Icon-only pill: no labels under the icons, just the glyphs.
    final navH = 78 * uiScale;
    final dark = cream.computeLuminance() < .25;
    final rim = Colors.white.withValues(alpha: dark ? .22 : .65);
    return _RiseIn(delayMs:2300,child:SafeArea(top:false,child:Container(
      height:navH,margin:const EdgeInsets.fromLTRB(14,0,14,14),
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(999),
        boxShadow:[BoxShadow(color:espresso.withValues(alpha:.14),
          blurRadius:28,offset:const Offset(0,10))]),
      child:RepaintBoundary(child:ClipRRect(
        borderRadius:BorderRadius.circular(999),
        child:BackdropFilter(
          // The single blur layer. Static sigma, never animated.
          filter:ui.ImageFilter.blur(sigmaX:16,sigmaY:16),
          child:Container(
            decoration:BoxDecoration(
              borderRadius:BorderRadius.circular(999),
              gradient:LinearGradient(
                begin:Alignment.topCenter,end:Alignment.bottomCenter,
                colors:[
                  paper.withValues(alpha:dark ? .42:.58),
                  paper.withValues(alpha:dark ? .30:.40),
                ]),
              border:Border.all(color:rim,width:1),
            ),
            child:LayoutBuilder(builder:(_,box){
              final w=box.maxWidth/items.length;
              return Stack(children:[
                // Specular highlight along the top rim.
                Positioned(left:18,right:18,top:1,height:navH*.42,
                  child:IgnorePointer(child:DecoratedBox(
                    decoration:BoxDecoration(
                      borderRadius:BorderRadius.circular(999),
                      gradient:LinearGradient(
                        begin:Alignment.topCenter,
                        end:Alignment.bottomCenter,
                        colors:[
                          Colors.white.withValues(alpha:dark ? .14:.38),
                          Colors.white.withValues(alpha:0),
                        ]))))),
                // Active glass pill: transform-only slide.
                TweenAnimationBuilder<double>(
                  tween:Tween(end:tab*w+6),
                  duration:const Duration(milliseconds:340),
                  curve:Curves.easeOutCubic,
                  builder:(_,x,child)=>Transform.translate(
                    offset:Offset(x,8),child:child),
                  child:Container(width:w-12,height:navH-16,
                    decoration:BoxDecoration(
                      borderRadius:BorderRadius.circular(999),
                      gradient:LinearGradient(
                        begin:Alignment.topCenter,
                        end:Alignment.bottomCenter,
                        colors:[
                          orange.withValues(alpha:.26),
                          orange.withValues(alpha:.15),
                        ]),
                      border:Border.all(
                        color:Colors.white.withValues(alpha:dark ? .28:.55),
                        width:1),
                      boxShadow:[BoxShadow(
                        color:orange.withValues(alpha:.18),
                        blurRadius:14,offset:const Offset(0,4))],
                    ))),
                Row(children:[for(int i=0;i<items.length;i++)
                  Expanded(child:Press(onTap:()=>onTap(i),
                    child:Semantics(label:items[i].$2,button:true,
                      selected:tab==i,
                      child:SizedBox(height:navH,width:double.infinity,
                        child:Center(child:AnimIcon(items[i].$1,
                          active:tab==i,
                          color:tab==i?orange:muted,
                          size:32*uiScale))))))]),
              ]);}),
          )))))));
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
      LogoMark(size:36),const SizedBox(width:10),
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
      pageWrap(1,Icons.link,'Search. Paste. Read.','Discover is home. Tap the search icon in the pill below: ask in plain words, or paste a Medium link and it opens straight in the reader.',
        Column(children:[checkRow(checked1,'I copied an article link',()=>setState(()=>checked1=!checked1)),
          checkRow(checked2,'I know where the search icon is',()=>setState(()=>checked2=!checked2)),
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
      pageWrap(3,Icons.lock_outline,'One permission, honestly.','Path needs internet to fetch the article you paste. Nothing is read in the background. No account, no tracking, your library stays on this phone.',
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
            key:ValueKey(step),style:TextStyle(color:cream,fontWeight:FontWeight.w800,fontSize:16))),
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
  int tab = 0;
  final pageCtrl = PageController();
  bool _programmatic = false;
  @override void dispose(){pageCtrl.dispose();super.dispose();}
  void goTab(int i) {
    if (i == tab) return;
    HapticFeedback.selectionClick();
    setState(() => tab = i);
    _programmatic = true;
    pageCtrl.animateToPage(i,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic).whenComplete(() => _programmatic = false);
  }

  Future<void> open(Article a,
      {String? jumpText, int? jumpBlock, double? jumpPos}) async {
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
    await Navigator.push(context, springRoute(ReaderPage(
        article: a, jumpText: jumpText, jumpBlock: jumpBlock,
        jumpPos: jumpPos)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [DiscoverPage(onOpen: open), SearchPage(onOpen: open), _savedPage(), _notesPage(), const SettingsPage()];
    return Scaffold(
      // No bottomNavigationBar: the pill floats over the content with a
      // transparent surround, and pages scroll underneath it.
      body: CornerMarks(child: Stack(children: [
        Positioned.fill(child: SwissBackdrop()),
        SafeArea(bottom: false, child: PageView(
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
        Positioned(
          left: 0, right: 0, bottom: 0,
          child: _MorphTabBar(tab: tab, onTap: goTab),
        ),
        // Opening splash sits above everything, pill nav included,
        // so the nav is never visible while it plays.
        const Positioned.fill(child: _OpeningReveal()),
      ])),
    );
  }

  /// Highlight/note tap: open its article (cached copy if we have
  /// one, else fetch) and land exactly where it was made.
  Future<void> openAnchor(Map<String, dynamic> e,
      {required bool isNote}) async {
    final url = e['url'] as String? ?? '';
    if (url.isEmpty) return;
    Article? a;
    for (final list in [Store.list('history'), Store.list('bookmarks')]) {
      for (final x in list) {
        if (x['url'] == url && x['article'] is Map) {
          a = Article.fromJson(Map<String, dynamic>.from(x['article']));
          break;
        }
      }
      if (a != null) break;
    }
    if (a == null) {
      showSuccess(context, 'Opening article…');
      try {
        a = await fetchArticle(url);
      } catch (_) {
        if (mounted) showSuccess(context, 'Could not open that article');
        return;
      }
    }
    if (!mounted) return;
    await open(a,
        jumpText: isNote
            ? (e['anchor'] as String?)
            : (e['text'] as String?),
        jumpBlock: (e['block'] as num?)?.toInt(),
        jumpPos: (e['pos'] as num?)?.toDouble());
  }

  Widget _savedPage() {
    final b = Store.list('bookmarks');
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 136), children: [
      PageHead('YOUR LIBRARY', 'Saved',
          'Bookmarked articles, kept on this phone.'),
      const SizedBox(height: 28),
      if (b.isEmpty)
        EmptyState(Icons.bookmark_border, 'Nothing saved yet',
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
            child: Icon(Icons.delete_outline, color: cream, size: 26)),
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
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 136), children: [
      PageHead('YOUR MARGINS', 'Notes',
          'Highlights and notes from articles you read.'),
      const SizedBox(height: 28),
      if (notes.isEmpty && hls.isEmpty)
        EmptyState(Icons.sticky_note_2_outlined, 'No notes yet',
            'Add one from the reader, or long-press a line to highlight it.'),
      if (hls.isNotEmpty) ...[
        SectionHead('01', 'Highlights'),
        for (final h in hls.take(30))
          Press(onTap: () => openAnchor(h, isNote: false),
          child: Container(margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: paper,
                borderRadius: BorderRadius.circular(14),
                border: const Border(left: BorderSide(color: Color(0xFFFFD54F), width: 4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h['text'] ?? '', style: TextStyle(height: 1.55, color: espresso)),
              const SizedBox(height: 5),
              Text(h['title'] ?? '', style: TextStyle(fontSize: 12, color: muted)),
            ]))),
        const SizedBox(height: 18),
        SectionHead('02', 'Notes'),
      ],
      for (final n in notes)
        Press(onTap: () => openAnchor(n, isNote: true),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border(left: BorderSide(color: orange, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n['title'] ?? '',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: espresso)),
            const SizedBox(height: 6),
            Text(n['text'] ?? '',
                style: TextStyle(height: 1.6, color: espresso)),
            if ((n['anchor'] as String? ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('“${n['anchor']}”',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      height: 1.5, color: muted,
                      fontStyle: FontStyle.italic)),
            ],
          ]),
        )),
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
            style: TextStyle(color: cream, fontSize: 24,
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
                      style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          height: 1.32,
                          letterSpacing: -.25,
                          color: espresso)),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(sub,
                        style: TextStyle(fontSize: 13, color: muted)),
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

String feedWhen(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d.toLocal());
  if (diff.inMinutes < 60) return '${diff.inMinutes.clamp(1, 59)}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 30) return '${diff.inDays}d ago';
  return '${d.day}/${d.month}/${d.year}';
}


/// Shared feed card for Discover and Search.
class FeedCard extends StatelessWidget {
  final FeedItem item;
  final int index;
  final bool opening, saving, saved;
  final VoidCallback onTap, onSave;
  const FeedCard({super.key, required this.item, required this.index,
      this.opening = false, this.saving = false, this.saved = false,
      required this.onTap, required this.onSave});
  @override
  /// Feed card, three styles from Customize:
  /// 0 Editorial — full-bleed image, kicker, big title (default).
  /// 1 Boxed — inset rounded card, border + soft shadow.
  /// 2 Compact — small thumb right, dense text, more stories/screen.
  /// Image height and type scale with the UI size setting.
  Widget build(BuildContext context) {
  
  
    final when = feedWhen(item.publishedAt);
    final kicker = [
      item.interest.toUpperCase(),
      if (when.isNotEmpty) when.toUpperCase(),
    ].join('  ·  ');
  
    final style = styleState.card;
    final hero = index == 0 && style != 2;

    Widget kickerRow() => Row(children: [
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
        ]);

    Widget authorRow() => Row(children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
                color: espresso, shape: BoxShape.circle),
            child: Center(
              child: Text(
                  (item.author?.isNotEmpty == true ? item.author![0] : 'M')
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
                style: TextStyle(
                    fontSize: 13.5,
                    color: espresso,
                    fontWeight: FontWeight.w700)),
          ),
          Press(
            onTap: onSave,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: saving
                  ? SizedBox(
                      width: 19, height: 19,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: orange))
                  : AnimIcon(AnimIconKind.bookmark,
                      size: 23,
                      active: saved,
                      color: saved ? orange : muted),
            ),
          ),
        ]);

    Widget titleText(double size, int lines) => Text(item.title,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: size * uiScale,
            height: 1.22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.5,
            color: espresso));

    Widget excerptText(int lines) => (item.excerpt ?? '').isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Text(item.excerpt!,
                maxLines: lines,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14.5 * uiScale, height: 1.55, color: muted)));

    Widget image(double h, {double radius = 0}) => item.image == null
        ? const SizedBox.shrink()
        : ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(children: [
              Image.network(item.image!,
                  height: h,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  frameBuilder: (_, child, frame, __) => AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: dStd, curve: easeOut, child: child),
                  loadingBuilder: (_, child, pr) =>
                      pr == null ? child : ShimmerBox(h: h),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              // soft floor gradient so the image settles into the page
              Positioned(
                  left: 0, right: 0, bottom: 0, height: 56,
                  child: IgnorePointer(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                            Colors.black.withValues(alpha: 0),
                            Colors.black.withValues(alpha: .18),
                          ]))))),
              if (hero)
                Positioned(
                    left: 24, bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                          color: espresso.withValues(alpha: .82),
                          borderRadius: BorderRadius.circular(999)),
                      child: Text('TOP STORY',
                          style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w800,
                              color: cream)),
                    )),
            ]));

    Widget body;
    if (style == 2) {
      // Compact: thumb right, dense text left.
      body = Container(
        width: double.infinity,
        color: paper,
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              kickerRow(),
              const SizedBox(height: 9),
              titleText(18.5, 3),
              excerptText(2),
              const SizedBox(height: 12),
              authorRow(),
            ]),
          ),
          if (item.image != null) ...[
            const SizedBox(width: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(item.image!,
                  width: 92 * uiScale, height: 92 * uiScale,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          ],
        ]),
      );
    } else if (style == 1) {
      // Boxed: inset card, image clipped inside.
      body = Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: espresso.withValues(alpha: .08)),
          boxShadow: [BoxShadow(
              color: espresso.withValues(alpha: .07),
              blurRadius: 22, offset: const Offset(0, 10))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            image((hero ? 228 : 188) * uiScale),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                kickerRow(),
                const SizedBox(height: 11),
                titleText(hero ? 25 : 22, 3),
                excerptText(2),
                const SizedBox(height: 15),
                authorRow(),
              ]),
            ),
          ]),
        ),
      );
    } else {
      // Editorial: full screen width, edge to edge.
      body = Container(
        width: double.infinity,
        color: paper,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          image((hero ? 248 : 208) * uiScale),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              kickerRow(),
              const SizedBox(height: 12),
              titleText(hero ? 27 : 23, 3),
              excerptText(2),
              const SizedBox(height: 16),
              authorRow(),
            ]),
          ),
        ]),
      );
    }

    return StaggerIn(
      index: index,
      delayMs: 620,
      child: Press(
        onTap: onTap,
        child: Column(children: [
          body,
          if (style != 1) ...[
            Container(height: 1, color: espresso.withValues(alpha: .09)),
            const SizedBox(height: 10),
          ],
        ]),
      ),
    );
  }
}

class DiscoverPage extends StatefulWidget {
  final Future<void> Function(Article) onOpen;
  const DiscoverPage({super.key, required this.onOpen});
  @override
  State<DiscoverPage> createState() => _DiscoverState();
}

class _DiscoverState extends State<DiscoverPage> {
  final selected = <String>{};
  final custom = <(String, String)>[]; // (label, slug)
  List<FeedItem> items = [];
  String? filterSlug; // null = All
  bool loading = true;
  String? error;
  String? openingUrl;
  String? savingUrl;
  Timer? _debounce;
  int _refreshCount = 0;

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
      // Every refresh brings new content: fetchTagFeed cache-busts, and
      // ranking puts unseen/new stories first while already-shown or
      // read ones rotate below in a fresh shuffle.
      final seenBefore = <String>{
        ...(Store.p.getStringList('discoverSeen') ?? []),
        for (final e in Store.list('history')) e['url'] as String? ?? '',
      }..remove('');
      final seed = DateTime.now().microsecondsSinceEpoch +
          (++_refreshCount) * 1000003;
      final feed = await fetchDiscoverFeed(
        selectedRecords,
        seenUrls: seenBefore,
        seed: seed,
        previousTopUrl: items.isEmpty ? null : items.first.url,
      );
      if (!mounted) return;
      setState(() { items = feed; loading = false; });
      await Store.setList(
          'discoverCache', feed.take(60).map((e) => e.toJson()).toList());
      // Remember what was shown so the next refresh rotates it down.
      final shown = <String>[];
      for (final url in [
        ...feed.map((e) => e.url),
        ...(Store.p.getStringList('discoverSeen') ?? []),
      ]) {
        if (!shown.contains(url)) shown.add(url);
        if (shown.length >= 400) break;
      }
      await Store.p.setStringList('discoverSeen', shown);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = items.isEmpty
            ? e.toString().replaceFirst('Exception: ', '')
            : null;
      });
      if (items.isNotEmpty) showSuccess(context, 'Feed could not refresh');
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
      return (false, 'Type an interest name first');
    }
    if (allInterests.any((i) => i.$2 == slug)) {
      if (!selected.contains(slug)) toggleInterest(slug);
      return (true, '${labelOf(slug)} is already here — selected it for you');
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
      return (true, '$label added');
    } catch (_) {
      return (false, 'No Medium tag found for "$label"');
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
      showSuccess(context, 'Already in Saved');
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
      showSuccess(context, 'Could not save. Try again.');
    }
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
          borderRadius: BorderRadius.circular(btnRadius),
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
    final feed = visible;
    return Stack(children: [
      RefreshIndicator(
        color: orange,
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics()),
          slivers: [
            // Homepage motion-graphics title (no Discover heading,
            // no search bar — search lives in the pill nav):
            // plays as the opening reveal lifts.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MotionTitle(delayMs: 2180),
                    ]),
              ),
            ),
            SliverToBoxAdapter(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: SectionHead('01', 'For you', trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Separate button: opens the
                          // algorithm/interest page.
                          Press(
                            key: const ValueKey('tuneFeed'),
                            onTap: openTune,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                  color: btnOutline ? paper : espresso,
                                  borderRadius:
                                      BorderRadius.circular(btnRadius),
                                  border: btnOutline
                                      ? Border.all(
                                          color: espresso.withValues(
                                              alpha: .35),
                                          width: 1.4)
                                      : null),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimIcon(AnimIconKind.sliders,
                                        size: 18,
                                        color: orange,
                                        active: true),
                                    const SizedBox(width: 7),
                                    Text('Tune feed',
                                        style: TextStyle(
                                            color: btnOutline
                                                ? espresso
                                                : cream,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5)),
                                  ]),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Press(
                            onTap: refresh,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: AnimIcon(AnimIconKind.refresh,
                                  size: 21, color: orange, active: true,
                                  tick: _refreshCount),
                            ),
                          ),
                        ],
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
                  ]),
            ),
            if (selected.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(children: [
                    EmptyState(Icons.explore_outlined, 'Your feed is empty',
                        'Pick interests in Tune feed and Medium stories will show up here.'),
                    const SizedBox(height: 14),
                    Press(
                      onTap: openTune,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 14),
                        decoration: BoxDecoration(
                            color: orange,
                            borderRadius: BorderRadius.circular(999)),
                        child: Text('Tune feed',
                            style: TextStyle(
                                color: cream,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                      ),
                    ),
                  ]),
                ),
              )
            else if (loading && items.isEmpty)
              const SliverToBoxAdapter(
                  child: Column(children: [
                ShimmerBox(h: 240),
                ShimmerBox(h: 180),
                ShimmerBox(h: 180),
                ShimmerBox(h: 180),
              ]))
            else if (error != null && items.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: EmptyState(
                      Icons.wifi_off_outlined, 'Feed did not load', error!),
                ),
              )
            else if (feed.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: EmptyState(Icons.explore_outlined,
                      'Nothing here yet',
                      'No stories for this interest right now. Try another topic.'),
                ),
              )
            else
              // Full screen width cards, cascading in.
              SliverList.builder(
                itemCount: feed.length,
                itemBuilder: (_, i) => FeedCard(
                  item: feed[i],
                  index: i,
                  opening: openingUrl == feed[i].url,
                  saving: savingUrl == feed[i].url,
                  saved: isSaved(feed[i]),
                  onTap: () => openItem(feed[i]),
                  onSave: () => saveItem(feed[i]),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 136),
                child: (loading && items.isNotEmpty)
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
    ]);
  }
}

/// App opening (demo approved): opaque splash above everything,
/// floating nav included. A big orange circle opens a little left
/// of centre while "Path" types itself letter by letter in small
/// Comfortaa at the exact middle of the screen, caret blinking.
/// Then the circle shrinks to a ball and hops across P-a-t-h, each
/// letter dipping and flashing orange as it lands; on the last
/// letter the ball expands and the screen opens into the homepage
/// motion. Reduced motion skips straight to the app.
class _OpeningReveal extends StatefulWidget {
  const _OpeningReveal();
  @override
  State<_OpeningReveal> createState() => _OpeningRevealState();
}

class _OpeningRevealState extends State<_OpeningReveal>
    with SingleTickerProviderStateMixin {
  static const _letters = ['P', 'a', 't', 'h'];
  static const _wordStyle = TextStyle(
      fontFamily: 'Comfortaa',
      fontSize: 42,
      height: 1.1,
      fontWeight: FontWeight.w700);
  late final AnimationController c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2450));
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

  double _seg(double begin, double end,
          [Curve curve = Curves.easeOutCubic]) =>
      Interval(begin, end, curve: curve).transform(c.value.clamp(0.0, 1.0));

  double _measure(String text) {
    final tp = TextPainter(
        text: TextSpan(text: text, style: _wordStyle),
        textDirection: TextDirection.ltr)
      ..layout();
    return tp.width;
  }

  @override
  Widget build(BuildContext context) {
    if (done) return const SizedBox.shrink();
    final size = MediaQuery.sizeOf(context);
    final cx = size.width / 2;
    final cy = size.height / 2;
    // Word geometry: "Path" centred exactly, letters measured so the
    // ball lands on each one for real, whatever the font metrics.
    final widths = [for (final l in _letters) _measure(l)];
    final wordW = widths.fold(0.0, (a, b) => a + b);
    final wordLeft = cx - wordW / 2;
    final letterCx = <double>[];
    var acc = wordLeft;
    for (final w in widths) {
      letterCx.add(acc + w / 2);
      acc += w;
    }
    const wordH = 42 * 1.1;
    final wordTop = cy - wordH / 2;
    // Big circle sits a little left of the word.
    const bigD = 56.0;
    final bigCx = wordLeft - 18 - bigD / 2;
    final cover = size.longestSide * 1.6;

    return AbsorbPointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final t = c.value;
          // 1) Circle opens.
          final open = _seg(0, .16, const Cubic(.22, 1.35, .36, 1));
          // 2) Letters type in, one by one.
          final typed = [
            for (var i = 0; i < 4; i++)
              _seg(.15 + i * .07, .21 + i * .07)
          ];
          final typedCount =
              typed.where((v) => v > 0).length.clamp(0, 4);
          // Caret blinks while typing, gone before the hops.
          final caretOn = t > .13 &&
              t < .5 &&
              ((t * 2450) ~/ 260).isEven;
          // 3) Circle shrinks to a ball and moves over the P.
          final shrink = _seg(.5, .58, Curves.easeInOutCubic);
          // 4) Hops across the letters, .58 -> .9 (4 hops).
          final hopSpan = ((t - .58) / .32).clamp(0.0, 1.0);
          final hopFloat = hopSpan * 4;
          final hopIndex = hopFloat.floor().clamp(0, 3);
          final hopT = (hopFloat - hopIndex).clamp(0.0, 1.0);
          final fromX = hopIndex == 0
              ? letterCx[0]
              : letterCx[hopIndex - 1];
          final toX = letterCx[hopIndex];
          final hopX = t < .58
              ? letterCx[0]
              : fromX + (toX - fromX) * Curves.easeInOut.transform(hopT);
          final arc = t < .58 ? 0.0 : math.sin(hopT * math.pi) * 34;
          // Landing dip/flash per letter, right after the ball lands.
          double dip(int i) {
            final land = .58 + (i + 1) * .08;
            final d = (t - land) / .05;
            if (d < 0 || d > 1) return 0;
            return math.sin(d * math.pi);
          }

          // 5) On the last letter the ball expands and opens.
          final expand = _seg(.9, 1, const Cubic(.76, 0, .24, 1));
          final fade = 1 - _seg(.95, 1);

          final ballD = 16.0;
          final d = t < .5
              ? bigD * open.clamp(0.0, 1.15)
              : (bigD + (ballD - bigD) * shrink) +
                  (cover - ballD) * expand * expand;
          final ballCx = t < .5
              ? bigCx
              : bigCx + (hopX - bigCx) * shrink;
          final restY = wordTop - ballD / 2 + 2;
          final ballCy = t < .5
              ? cy
              : cy + (restY - cy) * shrink - arc * shrink;
          // Squash a touch on each landing.
          final squash = t >= .58 && t < .9
              ? 1 - .22 * math.pow(1 - hopT, 6).toDouble()
              : 1.0;

          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Container(
              color: cream,
              child: Stack(children: [
                // The word, exact middle, typed letter by letter.
                Positioned(
                  left: wordLeft,
                  top: wordTop,
                  child: Opacity(
                    opacity: (1 - expand * 1.6).clamp(0.0, 1.0),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < 4; i++)
                            SizedBox(
                              width: widths[i],
                              child: Opacity(
                                opacity: typed[i].clamp(0.0, 1.0),
                                child: Transform.translate(
                                  offset: Offset(
                                      0,
                                      6 * (1 - typed[i]) +
                                          4 * dip(i)),
                                  child: Text(_letters[i],
                                      style: _wordStyle.copyWith(
                                          color: Color.lerp(espresso,
                                              orange, dip(i)))),
                                ),
                              ),
                            ),
                        ]),
                  ),
                ),
                // Typing caret after the last typed letter.
                if (caretOn)
                  Positioned(
                    left: wordLeft +
                        widths.take(typedCount).fold(0.0, (a, b) => a + b) +
                        3,
                    top: wordTop + 7,
                    child: Container(
                        width: 3,
                        height: 32,
                        decoration: BoxDecoration(
                            color: orange,
                            borderRadius: BorderRadius.circular(2))),
                  ),
                // Circle, then ball, then the expanding open.
                Positioned(
                  left: ballCx - d / 2,
                  top: ballCy - d * squash / 2,
                  child: Container(
                    width: d,
                    height: d * squash,
                    decoration: BoxDecoration(
                        color: orange, shape: BoxShape.circle),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Search page, opened from the pill nav search icon. Natural
/// language in, understood topics shown, relevance-ranked Medium
/// stories out. A pasted link still opens straight in the reader.
class SearchPage extends StatefulWidget {
  final Future<void> Function(Article) onOpen;
  const SearchPage({super.key, required this.onOpen});
  @override
  State<SearchPage> createState() => _SearchState();
}

class _SearchState extends State<SearchPage> {
  final ctrl = TextEditingController();
  String query = '';
  SearchUnderstanding? understood;
  List<FeedItem> results = [];
  bool searching = false;
  String? error;
  bool openingLink = false;
  String? openingUrl;
  String? savingUrl;
  int _lastLen = 0;

  static const _examples = [
    'how to earn money online',
    'how to stop procrastinating',
    'flutter state management',
    'what to do when you feel low',
    'best books for beginners',
    'how to sleep better',
  ];

  List<String> get recent =>
      Store.p.getStringList('recentSearches') ?? [];

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _remember(String q) {
    final list = [q, ...recent.where((e) => e != q)].take(8).toList();
    Store.p.setStringList('recentSearches', list);
  }

  void submit(String raw) {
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
      ctrl.clear();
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

  Future<void> runSearch(String raw) async {
    final q = raw.trim();
    if (q.length < 2) {
      showSuccess(context, 'Type what you are looking for first');
      return;
    }
    FocusScope.of(context).unfocus();
    final u = understandSearchQuery(q);
    setState(() {
      query = q;
      understood = u;
      searching = true;
      error = null;
      results = [];
    });
    _remember(q);
    // Local matches from the cached feed join the fetched pool.
    final local = Store.list('discoverCache')
        .map(FeedItem.fromJson)
        .where((i) => u.keywords.any((k) =>
            i.title.toLowerCase().contains(k) ||
            (i.excerpt ?? '').toLowerCase().contains(k)))
        .toList();
    try {
      // fetchSmartSearch cache-busts every tag, so searching again
      // (or pull-to-refresh) always pulls fresh stories.
      final found = await fetchSmartSearch(u, local: local);
      if (!mounted || query != q) return;
      setState(() {
        searching = false;
        results = found;
        error = found.isEmpty
            ? 'Nothing found for "$q". Try saying it another way.'
            : null;
      });
    } catch (_) {
      if (!mounted || query != q) return;
      setState(() {
        searching = false;
        error = 'Search failed. Check your connection and try again.';
      });
    }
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
      showSuccess(context, 'Already in Saved');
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
      showSuccess(context, 'Could not save. Try again.');
    }
  }

  String _intentLabel(String? intent) => switch (intent) {
        'how-to' => 'how-to',
        'why' => 'why it happens',
        'list' => 'best list',
        'beginner' => 'beginner guide',
        'tips' => 'tips & tricks',
        _ => '',
      };

  Widget _suggestionChip(String text, {bool recentChip = false}) {
    return Press(
      onTap: () {
        ctrl.text = text;
        runSearch(text);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(btnRadius),
          border: Border.all(color: espresso.withValues(alpha: .14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimIcon(
              recentChip ? AnimIconKind.refresh : AnimIconKind.search,
              size: 16, color: orange, active: true),
          const SizedBox(width: 7),
          Flexible(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: espresso)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = understood;
    return RefreshIndicator(
      color: orange,
      onRefresh: () async {
        if (query.isNotEmpty) await runSearch(query);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PageHead('SMART SEARCH', 'Search',
                        'Ask in plain words and Path will find the topic. '
                        'Paste a Medium link and it opens in the reader.'),
                    const SizedBox(height: 20),
                    Container(
                      height: 58,
                      decoration: BoxDecoration(
                          color: paper,
                          borderRadius: BorderRadius.circular(
                              btnRadius > 60 ? 999 : btnRadius + 8),
                          border: Border.all(
                              color: espresso.withValues(alpha: .14)),
                          boxShadow: [BoxShadow(
                              color: espresso.withValues(alpha: .07),
                              blurRadius: 18,
                              offset: const Offset(0, 7))]),
                      padding: const EdgeInsets.only(left: 17, right: 7),
                      child: Row(children: [
                        AnimIcon(AnimIconKind.search,
                            size: 23, color: orange, active: true),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            textInputAction: TextInputAction.search,
                            onSubmitted: submit,
                            onChanged: (v) {
                              final pasted = v.length - _lastLen > 12;
                              _lastLen = v.length;
                              if (pasted && looksLikeLink(v)) submit(v);
                              setState(() {});
                            },
                            decoration: InputDecoration(
                              hintText:
                                  'Search or paste a Medium link',
                              hintStyle:
                                  TextStyle(color: muted, fontSize: 14.5),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            style:
                                TextStyle(color: espresso, fontSize: 15.5),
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
                        else if (ctrl.text.isNotEmpty)
                          Press(
                            onTap: () => setState(() {
                              ctrl.clear();
                              query = '';
                              understood = null;
                              results = [];
                              error = null;
                            }),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: AnimIcon(AnimIconKind.close,
                                  size: 19, color: muted, active: true),
                            ),
                          ),
                      ]),
                    ),
                    if (u != null && query.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8, runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Understood:',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: muted)),
                          for (final t in u.topics)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                  color: orange.withValues(alpha: .14),
                                  borderRadius:
                                      BorderRadius.circular(999)),
                              child: Text(t,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: orange)),
                            ),
                          if (_intentLabel(u.intent).isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                  color: espresso,
                                  borderRadius:
                                      BorderRadius.circular(999)),
                              child: Text(_intentLabel(u.intent),
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: cream)),
                            ),
                          for (final k in u.keywords.take(4))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                  color: paper,
                                  borderRadius:
                                      BorderRadius.circular(999),
                                  border: Border.all(
                                      color: espresso
                                          .withValues(alpha: .14))),
                              child: Text(k,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: espresso)),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (query.isEmpty) ...[
                      if (recent.isNotEmpty) ...[
                        SectionHead('01', 'Recent'),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final r in recent)
                            _suggestionChip(r, recentChip: true),
                        ]),
                        const SizedBox(height: 24),
                        SectionHead('02', 'Try one of these'),
                      ] else
                        SectionHead('01', 'Try one of these'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final e in _examples) _suggestionChip(e),
                      ]),
                    ] else
                      SectionHead(
                          '01',
                          searching
                              ? 'Searching…'
                              : 'Results for "$query"'),
                  ]),
            ),
          ),
          if (searching)
            const SliverToBoxAdapter(
                child: Column(children: [
              ShimmerBox(h: 240),
              ShimmerBox(h: 180),
              ShimmerBox(h: 180),
            ]))
          else if (error != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: EmptyState(
                    Icons.search_off_outlined, 'Nothing found', error!),
              ),
            )
          else if (results.isNotEmpty)
            SliverList.builder(
              itemCount: results.length,
              itemBuilder: (_, i) => FeedCard(
                item: results[i],
                index: i,
                opening: openingUrl == results[i].url,
                saving: savingUrl == results[i].url,
                saved: isSaved(results[i]),
                onTap: () => openItem(results[i]),
                onSave: () => saveItem(results[i]),
              ),
            ),
          const SliverToBoxAdapter(
              child: SizedBox(height: 136)),
        ],
      ),
    );
  }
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
        Positioned.fill(child: SwissBackdrop(ghost: 'Tune')),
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
                    child: AnimIcon(AnimIconKind.back, color: espresso, size: 22, active: true),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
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
              Text(
                  'The topics you pick shape your Discover feed — Medium stories on those topics will show up there.',
                  style: TextStyle(color: muted, height: 1.55, fontSize: 14.5)),
              const SizedBox(height: 28),
              SectionHead('01', 'Your interests'),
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
              SectionHead('02', 'Your own interest'),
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
                      decoration: InputDecoration(
                        hintText: 'Add your own interest…',
                        hintStyle: TextStyle(color: muted, fontSize: 14),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 13),
                      ),
                      style:
                          TextStyle(color: espresso, fontSize: 14.5),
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
                          ? SizedBox(
                              width: 18, height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: cream))
                          : Text('Add',
                              style: TextStyle(
                                  color: cream,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5)),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Text('A custom interest pulls stories from its Medium tag.',
                  style: TextStyle(color: muted, fontSize: 12.5)),
              const SizedBox(height: 34),
              Press(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                      color: espresso,
                      borderRadius: BorderRadius.circular(999)),
                  child: Center(
                    child: Text('Done — see your feed',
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
  // Where to land on open: exact highlighted/noted line.
  final String? jumpText;
  final int? jumpBlock;
  final double? jumpPos;
  const ReaderPage({super.key, required this.article,
      this.jumpText, this.jumpBlock, this.jumpPos});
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
  final blockKeys = <int, GlobalKey>{};
  String? flashText;
  double _lastSaved = -1;
  List<Map<String, dynamic>> get highlights => Store.list('highlights')
      .where((e) => e['url'] == widget.article.url).toList();
  static const hlColors = <String, Color>{
    'yellow': Color(0xFFFFD54F), 'orange': Color(0xFFFFAB6B),
    'pink': Color(0xFFF48FB1), 'green': Color(0xFFA5D6A7),
  };

  /// Find (blockIndex, charOffset) for a piece of selected text.
  (int, int)? locate(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    final blocks = widget.article.blocks;
    for (int i = 0; i < blocks.length; i++) {
      final j = blocks[i].text.indexOf(t);
      if (j >= 0) return (i, j);
    }
    // Selection may span lines/blocks: match on a solid fragment.
    final frag = t.replaceAll(RegExp(r'\s+'), ' ');
    for (final len in [80, 48, 28]) {
      if (frag.length < len) continue;
      final head = frag.substring(0, len);
      for (int i = 0; i < blocks.length; i++) {
        final norm = blocks[i].text.replaceAll(RegExp(r'\s+'), ' ');
        final j = norm.indexOf(head);
        if (j >= 0) return (i, j);
      }
    }
    return null;
  }

  /// Scroll so the exact highlighted/noted line sits under the
  /// app bar, then flash it. Falls back to a saved scroll fraction.
  Future<void> jumpToAnchor({String? text, int? block, double? pos}) async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted || !scroll.hasClients) return;
    int? idx = block;
    var frac = 0.0;
    if (text != null && text.trim().isNotEmpty) {
      final found = locate(text);
      if (found != null) {
        idx = found.$1;
        final len = widget.article.blocks[idx].text.length;
        if (len > 0) frac = (found.$2 / len).clamp(0.0, 1.0);
      }
    }
    if (idx != null && idx >= 0 && idx < widget.article.blocks.length) {
      // Far blocks are not built yet (ListView cache): first jump to
      // the estimated spot by text-length fraction, let it build,
      // then settle exactly on the line.
      if (blockKeys[idx]?.currentContext == null &&
          scroll.position.maxScrollExtent > 0) {
        var before = 0, total = 0;
        for (int i = 0; i < widget.article.blocks.length; i++) {
          final len = widget.article.blocks[i].text.length + 40;
          total += len;
          if (i < idx) before += len;
        }
        final est = total == 0
            ? 0.0
            : (before + widget.article.blocks[idx].text.length * frac) /
                total;
        // maxScrollExtent is only an estimate until far children
        // build: hop to the estimate, then step toward the target
        // block (built range tells us the direction) until it exists.
        scroll.jumpTo((scroll.position.maxScrollExtent * est)
            .clamp(0.0, scroll.position.maxScrollExtent));
        await WidgetsBinding.instance.endOfFrame;
        for (int hop = 0; hop < 16; hop++) {
          if (!mounted || !scroll.hasClients) return;
          if (blockKeys[idx]?.currentContext != null) break;
          final built = [
            for (final e in blockKeys.entries)
              if (e.value.currentContext != null) e.key
          ];
          if (built.isEmpty) break;
          final step = scroll.position.viewportDimension * 1.6;
          final dir = idx > built.reduce(math.max) ? 1 : -1;
          scroll.jumpTo((scroll.offset + dir * step)
              .clamp(0.0, scroll.position.maxScrollExtent));
          await WidgetsBinding.instance.endOfFrame;
        }
      }
      final ctx = blockKeys[idx]?.currentContext;
      final box = ctx?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final top = box.localToGlobal(Offset.zero).dy;
        final target = (scroll.offset + top +
                box.size.height * frac - 150)
            .clamp(0.0, scroll.position.maxScrollExtent);
        await scroll.animateTo(target,
            duration: const Duration(milliseconds: 560),
            curve: Curves.easeOutCubic);
        if (text != null && text.trim().isNotEmpty && mounted) {
          setState(() => flashText = text.trim());
          Future<void>.delayed(const Duration(milliseconds: 1800), () {
            if (mounted) setState(() => flashText = null);
          });
        }
        return;
      }
    }
    if (pos != null && scroll.position.maxScrollExtent > 0) {
      await scroll.animateTo(
          scroll.position.maxScrollExtent * pos.clamp(0.0, 1.0),
          duration: const Duration(milliseconds: 560),
          curve: Curves.easeOutCubic);
    }
  }

  Future<void> addHighlight(String color) async {
    final t = selectedText.trim();
    if (t.isEmpty) return;
    final all = Store.list('highlights');
    if (!all.any((e) => e['url'] == widget.article.url && e['text'] == t)) {
      final loc = locate(t);
      all.insert(0, {'url': widget.article.url, 'title': widget.article.title,
        'text': t, 'color': color, 'at': DateTime.now().toIso8601String(),
        'block': loc?.$1, 'offset': loc?.$2});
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
            Text('Highlights (${hs.length})', style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: espresso)),
            const SizedBox(height: 6),
            Text('Tap a highlight to jump to that exact line. Long-press any line, then tap a colour.',
                style: TextStyle(color: muted, height: 1.5)),
            const SizedBox(height: 16),
            if (hs.isEmpty) Text('No highlights yet in this article.',
                style: TextStyle(color: muted)),
            Flexible(child: ListView(shrinkWrap: true, children: [
              for (final h in hs) Press(
                onTap: () {
                  Navigator.pop(context);
                  jumpToAnchor(
                      text: h['text'] as String?,
                      block: (h['block'] as num?)?.toInt());
                },
                child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(left: BorderSide(width: 4,
                        color: hlColors[h['color']] ?? hlColors['yellow']!))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(h['text'] ?? '',
                      style: TextStyle(height: 1.55, color: espresso))),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () async {
                      final all = Store.list('highlights')
                        ..removeWhere((e) => e['url'] == h['url'] &&
                            e['text'] == h['text'] && e['at'] == h['at']);
                      await Store.setList('highlights', all);
                      setS(() {}); setState(() {});
                    }),
                ]))),
            ])),
          ]));
      }));
  }

  // Paint saved highlights inside the article text.
  TextSpan richSpan(String text, TextStyle style) {
    final hs = <Map<String, dynamic>>[
      if (flashText != null && text.contains(flashText!))
        {'text': flashText, 'color': 'orange', 'flash': true},
      ...highlights.where((h) =>
        (h['text'] as String? ?? '').isNotEmpty && text.contains(h['text'])),
    ]..sort((a, b) {
        if ((a['flash'] == true) != (b['flash'] == true)) {
          return a['flash'] == true ? -1 : 1;
        }
        return (b['text'] as String).length
            .compareTo((a['text'] as String).length);
      });
    if (hs.isEmpty) return TextSpan(text: text, style: style);
    var spans = <TextSpan>[TextSpan(text: text, style: style)];
    for (final h in hs) {
      final needle = h['text'] as String;
      final bg = (hlColors[h['color']] ?? hlColors['yellow']!)
          .withValues(alpha: h['flash'] == true
              ? .9
              : (theme == ReadTheme.dark ? .38 : .55));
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
      if (widget.jumpText != null || widget.jumpBlock != null ||
          widget.jumpPos != null) {
        jumpToAnchor(text: widget.jumpText, block: widget.jumpBlock,
            pos: widget.jumpPos);
        return;
      }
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
          Text('In this article', style: TextStyle(fontSize: 20,
              fontWeight: FontWeight.w800, color: espresso)),
          const SizedBox(height: 14),
          if (heads.isEmpty)
            Text('No headings in this article.', style: TextStyle(color: muted)),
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
      final anchor = selectedText.trim();
      final loc = anchor.isEmpty ? null : locate(anchor);
      n.insert(0, {
        'url': widget.article.url,
        'title': widget.article.title,
        'text': c.text.trim(),
        'at': DateTime.now().toIso8601String(),
        'anchor': anchor.isEmpty ? null : anchor,
        'block': loc?.$1,
        'offset': loc?.$2,
        'pos': progress,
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
                Text('Reading',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: espresso)),
                const SizedBox(height: 18),
                Row(children: [
                  Text('Text size', style: TextStyle(color: espresso)),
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
                  Text('Line height', style: TextStyle(color: espresso)),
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
                  Text('Theme', style: TextStyle(color: espresso)),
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
                Text('Font', style: TextStyle(color: espresso)),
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
                  Text('Margins', style: TextStyle(color: espresso)),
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
                  Text('Justify text', style: TextStyle(color: espresso)),
                  const Spacer(),
                  SpringSwitch(
                      value: justify,
                      onChanged: (v) => setS(() => setState(() {
                            justify = v;
                            Store.p.setBool('justify', v);
                          }))),
                ]),
                const SizedBox(height: 8),
                Text('Accent', style: TextStyle(color: espresso)),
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
            KeyedSubtree(
                key: blockKeys.putIfAbsent(i, () => GlobalKey()),
                child: block(a.blocks[i], index: i,
                    dropCap: a.blocks[i].kind == 'p' &&
                        a.blocks.take(i).every((e) => e.kind != 'p'))),
          const SizedBox(height: 32),
          Center(child: LogoMark(size: 36)),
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
              style: TextStyle(color: cream, fontSize: 12.5,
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
    return ListView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(24, 28, 24, 136), children: [
      PageHead('MAKE IT YOURS', 'Settings',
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
              child: AnimIcon(AnimIconKind.sliders, color: Colors.white, size: 28, active: true),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Customize',
                        style: TextStyle(
                            color: cream,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 3),
                    Text('Theme, buttons, cards, size, fonts',
                        style: TextStyle(color: Color(0xFFCBBBA9), height: 1.4)),
                  ]),
            ),
            Icon(Icons.arrow_forward_ios, color: cream, size: 18),
          ]),
        ),
      ),
      const SizedBox(height: 36),
      SectionHead('01', 'Your data'),
      OutlinedButton.icon(
        onPressed: () async {
          await Store.setList('history', []);
          await Store.setList('bookmarks', []);
          await Store.setList('notes', []);
          await Store.setList('highlights', []);
          await Store.setList('discoverCache', []);
          await Store.p.setStringList('discoverSeen', []);
          if (mounted) {
            showSuccess(context, 'All reading data cleared');
          }
        },
        icon: const Icon(Icons.delete_outline, color: Color(0xFFA8321F)),
        label: const Text('Clear all reading data',
            style: TextStyle(color: Color(0xFFA8321F))),
      ),
      const SizedBox(height: 36),
      SectionHead('02', 'About'),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: espresso.withValues(alpha: .08)),
          boxShadow: [BoxShadow(color: espresso.withValues(alpha: .05),
              blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Row(children: [
          LogoMark(size: 54),
          const SizedBox(width: 16),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('MADE BY',
                  style: TextStyle(color: orange, fontSize: 11,
                      fontWeight: FontWeight.w800, letterSpacing: 2.4)),
              const SizedBox(height: 2),
              Text('Salman',
                  style: TextStyle(color: espresso, fontSize: 24,
                      fontWeight: FontWeight.w800, letterSpacing: -.3)),
              const SizedBox(height: 2),
              Text('Path — read freely, every time.',
                  style: TextStyle(color: muted, height: 1.4)),
            ],
          )),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
                color: orange.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(999)),
            child: Text('v3.2',
                style: TextStyle(color: orange, fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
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
  // Segmented option row used by button/card/size pickers.
  Widget _seg(List<String> labels, int value, ValueChanged<int> onPick) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (int i = 0; i < labels.length; i++)
          Press(
            onTap: () => setState(() => onPick(i)),
            child: AnimatedContainer(
              duration: dStd, curve: springSoft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: value == i ? espresso : paper,
                borderRadius: BorderRadius.circular(btnRadius),
                border: Border.all(
                    color: value == i
                        ? espresso
                        : espresso.withValues(alpha: .16)),
              ),
              child: Text(labels[i],
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: value == i ? cream : espresso)),
            ),
          ),
      ]);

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
        Positioned.fill(child: SwissBackdrop(ghost: 'Aa')),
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
                      child: AnimIcon(AnimIconKind.back, color: espresso, size: 22, active: true),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text('Customize',
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: espresso)),
                ]),
                const SizedBox(height: 28),
                SectionHead('01', 'App font'),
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
                  child: Text(
                      'Path — Read any Medium article, wall-free.',
                      style: TextStyle(
                          fontSize: 18, height: 1.5, color: espresso)),
                ),
                const SizedBox(height: 28),
                SectionHead('02', 'Reading font'),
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
                SectionHead('03', 'Accent colour'),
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
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: espresso)),
                        ])),
                ]),
                const SizedBox(height: 28),
                SectionHead('04', 'App theme'),
                Wrap(spacing: 14, runSpacing: 12, children: [
                  for (int i = 0; i < appPalettes.length; i++)
                    Press(
                        onTap: () => setState(() {
                              styleState.palette = i;
                              Store.p.setInt('palette', i);
                              bumpStyle();
                            }),
                        child: Column(children: [
                          Container(
                              width: 54, height: 54,
                              decoration: BoxDecoration(
                                  color: appPalettes[i].bg,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                      color: styleState.palette == i
                                          ? orange
                                          : espresso.withValues(alpha: .18),
                                      width: styleState.palette == i ? 3 : 1)),
                              child: Center(
                                  child: Container(
                                      width: 30, height: 30,
                                      decoration: BoxDecoration(
                                          color: appPalettes[i].surface,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: appPalettes[i].ink
                                                  .withValues(alpha: .25))),
                                      child: Center(
                                          child: Text('Aa',
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      appPalettes[i].ink)))))),
                          const SizedBox(height: 5),
                          Text(appPalettes[i].name,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: espresso)),
                        ])),
                ]),
                const SizedBox(height: 28),
                SectionHead('05', 'Buttons'),
                _seg(buttonStyleNames, styleState.button, (i) {
                  styleState.button = i;
                  Store.p.setInt('btnStyle', i);
                  bumpStyle();
                }),
                const SizedBox(height: 14),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 13),
                    decoration: BoxDecoration(
                        color: btnOutline ? paper : espresso,
                        borderRadius: BorderRadius.circular(btnRadius),
                        border: btnOutline
                            ? Border.all(
                                color: espresso.withValues(alpha: .35),
                                width: 1.4)
                            : null),
                    child: Text('Tune feed',
                        style: TextStyle(
                            color: btnOutline ? espresso : cream,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 13),
                    decoration: BoxDecoration(
                        color: orange,
                        borderRadius: BorderRadius.circular(btnRadius)),
                    child: Text('Read',
                        style: TextStyle(
                            color: cream, fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 28),
                SectionHead('06', 'Feed cards'),
                _seg(cardStyleNames, styleState.card, (i) {
                  styleState.card = i;
                  Store.p.setInt('cardStyle', i);
                  bumpStyle();
                }),
                const SizedBox(height: 28),
                SectionHead('07', 'Size'),
                _seg(sizeNames, styleState.size, (i) {
                  styleState.size = i;
                  Store.p.setInt('uiSize', i);
                  bumpStyle();
                }),
                const SizedBox(height: 8),
                Text('Cards, titles and the bottom pill grow or shrink.',
                    style: TextStyle(color: muted, height: 1.5)),
                const SizedBox(height: 28),
                SectionHead('08', 'Reading theme'),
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
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: espresso)),
                            ]))),
                ]),
                const SizedBox(height: 28),
                SectionHead('09', 'Text size'),
                Row(children: [
                  Icon(Icons.text_decrease, color: muted),
                  Expanded(
                      child: Slider(
                          value: fontSize,
                          min: 15,
                          max: 26,
                          divisions: 11,
                          activeColor: orange,
                          onChanged: (v) => setState(
                              () => Store.p.setDouble('fontSize', v)))),
                  Icon(Icons.text_increase, color: muted),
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
                        Text('Line height',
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
                        Text('Margins',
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
                          Text('Justify text',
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
