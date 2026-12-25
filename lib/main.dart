import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

void main() => runApp(const RongTuliApp());
const kBg = Color(0xFF171210), kSurface = Color(0xFF241B16), kSurface2 = Color(0xFF32261E);
const kCream = Color(0xFFFFF0E1), kMuted = Color(0xFFC9B4A3), kOrange = Color(0xFFFF7A1A);

class RongTuliApp extends StatelessWidget {
  const RongTuliApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'RongTuli', debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(scaffoldBackgroundColor: kBg,
      colorScheme: const ColorScheme.dark(primary: kOrange, surface: kSurface),
      sliderTheme: const SliderThemeData(activeTrackColor: kCream, thumbColor: kCream, inactiveTrackColor: Color(0xFF55453A))),
    home: const EditorPage());
}

enum Tool { move, brush, eraser, select, text, colour }
enum LayerType { scene, image, paint, text, adjustment }

class Stroke {
  Stroke({required this.points, required this.color, required this.size, this.erase = false, this.clip, this.clipEllipse = false});
  List<Offset> points; Color color; double size; bool erase; Rect? clip; bool clipEllipse;
  Map<String, dynamic> toJson() => {'p': points.map((e) => [e.dx, e.dy]).toList(), 'c': color.toARGB32(), 's': size, 'e': erase,
    'clip': clip == null ? null : [clip!.left, clip!.top, clip!.right, clip!.bottom], 'ce': clipEllipse};
  static Stroke fromJson(Map<String, dynamic> j) => Stroke(
    points: (j['p'] as List).map((e) => Offset((e[0] as num).toDouble(), (e[1] as num).toDouble())).toList(),
    color: Color(j['c'] as int), size: (j['s'] as num).toDouble(), erase: j['e'] == true,
    clip: j['clip'] == null ? null : Rect.fromLTRB((j['clip'][0] as num).toDouble(), (j['clip'][1] as num).toDouble(), (j['clip'][2] as num).toDouble(), (j['clip'][3] as num).toDouble()),
    clipEllipse: j['ce'] == true);
}

class Layer {
  Layer({required this.id, required this.name, required this.type, this.visible = true, this.opacity = 1, this.blend = BlendMode.srcOver,
    this.offset = Offset.zero, List<Stroke>? strokes, List<Stroke>? maskStrokes, this.text = 'Text', this.textSize = 72,
    this.textColor = Colors.white, this.brightness = 0, this.contrast = 0, this.saturation = 0, this.hue = 0, this.imageBytes, this.image})
    : strokes = strokes ?? [], maskStrokes = maskStrokes ?? [];
  String id, name; LayerType type; bool visible; double opacity; BlendMode blend; Offset offset;
  List<Stroke> strokes, maskStrokes; String text; double textSize; Color textColor;
  double brightness, contrast, saturation, hue; Uint8List? imageBytes; ui.Image? image;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'type': type.name, 'visible': visible, 'opacity': opacity, 'blend': blend.index,
    'offset': [offset.dx, offset.dy], 'strokes': strokes.map((e) => e.toJson()).toList(), 'mask': maskStrokes.map((e) => e.toJson()).toList(),
    'text': text, 'textSize': textSize, 'textColor': textColor.toARGB32(), 'b': brightness, 'c': contrast, 's': saturation, 'h': hue,
    'img': imageBytes == null ? null : base64Encode(imageBytes!)};
  static Future<Layer> fromJson(Map<String, dynamic> j) async {
    final bytes = j['img'] == null ? null : base64Decode(j['img'] as String);
    return Layer(id: j['id'], name: j['name'], type: LayerType.values.byName(j['type']), visible: j['visible'] != false,
      opacity: (j['opacity'] as num).toDouble(), blend: BlendMode.values[j['blend'] as int],
      offset: Offset((j['offset'][0] as num).toDouble(), (j['offset'][1] as num).toDouble()),
      strokes: (j['strokes'] as List).map((e) => Stroke.fromJson(Map<String, dynamic>.from(e))).toList(),
      maskStrokes: (j['mask'] as List).map((e) => Stroke.fromJson(Map<String, dynamic>.from(e))).toList(),
      text: j['text'] ?? 'Text', textSize: (j['textSize'] as num).toDouble(), textColor: Color(j['textColor'] as int),
      brightness: (j['b'] as num).toDouble(), contrast: (j['c'] as num).toDouble(), saturation: (j['s'] as num).toDouble(),
      hue: (j['h'] as num).toDouble(), imageBytes: bytes, image: bytes == null ? null : await decodeUiImage(bytes));
  }
}

Future<ui.Image> decodeUiImage(Uint8List bytes) async =>
    (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
Future<ui.Image> pixelsToImage(Uint8List rgba, int w, int h) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

List<double> adjustmentMatrix(double b, double c, double s, double hueDeg) {
  final br = b * 2.55, ct = (100 + c) / 100, sat = (100 + s) / 100;
  const lr = 0.213, lg = 0.715, lb = 0.072;
  final sr = (1 - sat) * lr, sg = (1 - sat) * lg, sb = (1 - sat) * lb;
  var m = <double>[(sr + sat) * ct, sg * ct, sb * ct, 0, br + 127.5 * (1 - ct),
    sr * ct, (sg + sat) * ct, sb * ct, 0, br + 127.5 * (1 - ct),
    sr * ct, sg * ct, (sb + sat) * ct, 0, br + 127.5 * (1 - ct), 0, 0, 0, 1, 0];
  if (hueDeg != 0) {
    final a = hueDeg * math.pi / 180, ca = math.cos(a), sa = math.sin(a);
    final h = <double>[lr + ca * (1 - lr) - sa * lr, lg - ca * lg - sa * lg, lb - ca * lb + sa * (1 - lb), 0, 0,
      lr - ca * lr + sa * 0.143, lg + ca * (1 - lg) + sa * 0.140, lb - ca * lb - sa * 0.283, 0, 0,
      lr - ca * lr - sa * (1 - lr), lg - ca * lg + sa * lg, lb + ca * (1 - lb) + sa * lb, 0, 0, 0, 0, 0, 1, 0];
    final out = List<double>.filled(20, 0);
    for (var r = 0; r < 4; r++) for (var col = 0; col < 5; col++) {
      var v = col == 4 ? h[r * 5 + 4] : 0.0;
      for (var k = 0; k < 4; k++) {
        v += h[r * 5 + k] * m[k * 5 + col];
      }
      out[r * 5 + col] = v;
    }
    m = out;
  }
  return m;
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  double canvasW = 1080, canvasH = 1080;
  List<Layer> layers = []; int selected = 0;
  Tool tool = Tool.brush; Color colour = const Color(0xFFFF5A3C);
  double brushSize = 36, brushOpacity = 1;
  bool maskMode = false, ellipseSelect = false;
  Rect? selection; Offset? selStart; Stroke? activeStroke;
  double viewScale = 1; Offset viewOffset = Offset.zero;
  int pointers = 0; double startScale = 1; Offset startFocal = Offset.zero, startOffset = Offset.zero;
  final List<String> undoStack = [], redoStack = [];
  String status = ''; int idCounter = 0;
  String nid() => 'l${DateTime.now().microsecondsSinceEpoch}_${idCounter++}';
  Layer get sel => layers[selected.clamp(0, layers.length - 1)];

  @override void initState() {
    super.initState();
    layers = [
      Layer(id: nid(), name: 'Photo', type: LayerType.scene),
      Layer(id: nid(), name: 'Paint', type: LayerType.paint),
      Layer(id: nid(), name: 'Text', type: LayerType.text, text: 'Nodipar Dawn', offset: const Offset(540, 940)),
      Layer(id: nid(), name: 'Adjustment', type: LayerType.adjustment, brightness: 8, saturation: 12),
    ];
    selected = 1;
  }
  String snapshot() => jsonEncode({'w': canvasW, 'h': canvasH, 'sel': selected, 'layers': layers.map((e) => e.toJson()).toList()});
  Future<void> restore(String s) async {
    final j = jsonDecode(s) as Map<String, dynamic>; final ls = <Layer>[];
    for (final e in j['layers'] as List) {
      ls.add(await Layer.fromJson(Map<String, dynamic>.from(e)));
    }
    setState(() { canvasW = (j['w'] as num).toDouble(); canvasH = (j['h'] as num).toDouble(); layers = ls; selected = (j['sel'] as int).clamp(0, ls.length - 1); });
  }
  void pushUndo() { undoStack.add(snapshot()); if (undoStack.length > 25) undoStack.removeAt(0); redoStack.clear(); }
  Future<void> undo() async { if (undoStack.isEmpty) return; redoStack.add(snapshot()); await restore(undoStack.removeLast()); }
  Future<void> redo() async { if (redoStack.isEmpty) return; undoStack.add(snapshot()); await restore(redoStack.removeLast()); }
  void say(String s) { setState(() => status = s); Future.delayed(const Duration(seconds: 3), () { if (mounted && status == s) setState(() => status = ''); }); }

  Future<void> openPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x != null) await loadImageBytes(await x.readAsBytes(), x.name);
  }
  Future<void> loadImageBytes(Uint8List bytes, String name) async {
    pushUndo();
    var im = await decodeUiImage(bytes); var outBytes = bytes;
    if (im.width > 2048 || im.height > 2048) {
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final resized = img.copyResize(decoded, width: im.width >= im.height ? 2048 : null, height: im.height > im.width ? 2048 : null);
        outBytes = Uint8List.fromList(img.encodePng(resized)); im = await decodeUiImage(outBytes);
        say('Boro photo 2048px e namano hoise, fast thakar jonno');
      }
    }
    setState(() { canvasW = im.width.toDouble(); canvasH = im.height.toDouble();
      layers = [Layer(id: nid(), name: name, type: LayerType.image, imageBytes: outBytes, image: im),
        Layer(id: nid(), name: 'Paint', type: LayerType.paint)];
      selected = 1; viewScale = 1; viewOffset = Offset.zero; selection = null; });
  }
  Future<void> openFile() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['psd', 'json', 'png', 'jpg', 'jpeg', 'webp']);
    if (files.isEmpty || files.single.path == null) return;
    final bytes = await File(files.single.path!).readAsBytes(); final name = files.single.name;
    if (name.toLowerCase().endsWith('.psd')) {
      try { await loadPsd(bytes); } catch (e) { say('PSD khula gelo na: $e'); }
    } else if (name.toLowerCase().endsWith('.json')) { pushUndo(); await restore(utf8.decode(bytes)); say('Project khula hoise'); }
    else { await loadImageBytes(bytes, name); }
  }
  Future<void> loadPsd(Uint8List b) async {
    final psd = PsdParser.parse(b); pushUndo(); final ls = <Layer>[];
    for (final pl in psd.layers) {
      final im = await pixelsToImage(pl.rgba, pl.w, pl.h);
      final png = await im.toByteData(format: ui.ImageByteFormat.png);
      ls.add(Layer(id: nid(), name: pl.name, type: LayerType.image, visible: pl.visible, opacity: pl.opacity, blend: pl.blend,
        offset: Offset(pl.left.toDouble(), pl.top.toDouble()), imageBytes: png!.buffer.asUint8List(), image: im));
    }
    if (ls.isEmpty) throw 'layer paoa jay nai';
    setState(() { canvasW = psd.w.toDouble(); canvasH = psd.h.toDouble(); layers = ls; selected = ls.length - 1; viewScale = 1; viewOffset = Offset.zero; });
    say('PSD: ${ls.length} layer khula hoise (basic)');
  }
  Future<Uint8List> renderPng() async {
    final rec = ui.PictureRecorder();
    CanvasPainter(layers, canvasW, canvasH, null, false).paint(Canvas(rec, Rect.fromLTWH(0, 0, canvasW, canvasH)), Size(canvasW, canvasH));
    final image = await rec.endRecording().toImage(canvasW.round(), canvasH.round());
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }
  Future<void> exportImage(bool jpg) async {
    final png = await renderPng(); Uint8List out = png; var ext = 'png';
    if (jpg) {
      final decoded = img.decodePng(png)!;
      final flat = img.Image(width: decoded.width, height: decoded.height);
      img.fill(flat, color: img.ColorRgb8(255, 255, 255)); img.compositeImage(flat, decoded);
      out = Uint8List.fromList(img.encodeJpg(flat, quality: 92)); ext = 'jpg';
    }
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/RongTuli-${DateTime.now().millisecondsSinceEpoch}.$ext');
    await f.writeAsBytes(out);
    await Share.shareXFiles([XFile(f.path)], text: 'RongTuli export');
  }
  Future<void> saveProject() async {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/RongTuli-project.json');
    await f.writeAsString(snapshot());
    await Share.shareXFiles([XFile(f.path)], text: 'RongTuli project');
    say('Project save hoise, layer shoho');
  }

  Offset toCanvas(Offset local, Size size) {
    final fit = math.min(size.width / canvasW, size.height / canvasH);
    final origin = Offset((size.width - canvasW * fit) / 2, (size.height - canvasH * fit) / 2) + viewOffset;
    return (local - origin) / (fit * viewScale);
  }
  void onDown(Offset p, Size size) {
    final c = toCanvas(p, size);
    if (maskMode) {
      pushUndo();
      if (tool == Tool.eraser) { _maskErase(c); }
      else { activeStroke = Stroke(points: [c], color: Colors.black, size: brushSize); sel.maskStrokes.add(activeStroke!); }
    } else if (tool == Tool.brush || tool == Tool.eraser) {
      pushUndo();
      if (sel.type != LayerType.paint) {
        layers.insert(selected + 1, Layer(id: nid(), name: 'Paint', type: LayerType.paint)); selected++;
      }
      activeStroke = Stroke(points: [c], color: colour.withValues(alpha: brushOpacity), size: brushSize,
          erase: tool == Tool.eraser, clip: selection, clipEllipse: ellipseSelect);
      sel.strokes.add(activeStroke!);
    } else if (tool == Tool.select) { selStart = c; selection = Rect.fromPoints(c, c); }
    else if (tool == Tool.text) {
      pushUndo();
      if (sel.type == LayerType.text) { sel.offset = c; }
      else { layers.add(Layer(id: nid(), name: 'Text', type: LayerType.text, text: 'Text', offset: c, textColor: colour)); selected = layers.length - 1; }
      editText();
    }
    setState(() {});
  }
  void _maskErase(Offset c) {
    sel.maskStrokes.removeWhere((s) => s.points.any((pt) => (pt - c).distance < brushSize));
  }
  void onMove(Offset p, Size size, Offset delta) {
    final c = toCanvas(p, size);
    if (maskMode && tool == Tool.eraser) {
      _maskErase(c);
    } else if (activeStroke != null) activeStroke!.points.add(c);
    else if (tool == Tool.select && selStart != null) selection = Rect.fromPoints(selStart!, c);
    else if (tool == Tool.move) {
      final fit = math.min(size.width / canvasW, size.height / canvasH) * viewScale;
      sel.offset += delta / fit;
    }
    setState(() {});
  }
  Future<void> editText() async {
    final ctrl = TextEditingController(text: sel.text);
    final v = await showDialog<String>(context: context, builder: (_) => AlertDialog(backgroundColor: kSurface,
      title: const Text('Text', style: TextStyle(color: kCream)),
      content: TextField(controller: ctrl, autofocus: true, style: const TextStyle(color: kCream, fontSize: 20)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Bad')),
        FilledButton(onPressed: () => Navigator.pop(context, ctrl.text), child: const Text('Thik ache'))]));
    if (v != null && v.isNotEmpty) setState(() { sel.text = v; sel.name = v; sel.textColor = colour; });
  }

  static const _blends = [BlendMode.srcOver, BlendMode.multiply, BlendMode.screen, BlendMode.overlay, BlendMode.darken, BlendMode.lighten, BlendMode.softLight, BlendMode.difference];
  static String _blendName(BlendMode b) => switch (b) { BlendMode.srcOver => 'Normal', BlendMode.multiply => 'Multiply',
    BlendMode.screen => 'Screen', BlendMode.overlay => 'Overlay', BlendMode.darken => 'Darken', BlendMode.lighten => 'Lighten',
    BlendMode.softLight => 'Soft Light', _ => 'Difference' };
  Widget _thumb(Layer l) {
    final Widget inner = (l.type == LayerType.image && l.imageBytes != null)
        ? Image.memory(l.imageBytes!, fit: BoxFit.cover)
        : Icon(switch (l.type) { LayerType.text => Icons.text_fields, LayerType.adjustment => Icons.tune,
            LayerType.scene => Icons.image, _ => Icons.brush }, color: kCream);
    return ClipRRect(borderRadius: BorderRadius.circular(8),
      child: Container(width: 44, height: 44, color: kSurface2, child: inner));
  }
  void _sheet(Widget Function(BuildContext, StateSetter) builder) => showModalBottomSheet(
    context: context, backgroundColor: kSurface, isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => StatefulBuilder(builder: builder));

  void showLayers() => _sheet((ctx, setSheet) {
    void refresh() { setSheet(() {}); setState(() {}); }
    return Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 44, height: 5, decoration: BoxDecoration(color: kMuted, borderRadius: BorderRadius.circular(3))),
      Row(children: [const Text('Layers', style: TextStyle(color: kCream, fontSize: 22, fontWeight: FontWeight.w800)), const Spacer(),
        IconButton(icon: const Icon(Icons.add_box_outlined, color: kCream), tooltip: 'Paint layer',
          onPressed: () { pushUndo(); layers.insert(selected + 1, Layer(id: nid(), name: 'Paint', type: LayerType.paint)); selected++; refresh(); }),
        IconButton(icon: const Icon(Icons.text_fields, color: kCream), tooltip: 'Text layer',
          onPressed: () { pushUndo(); layers.add(Layer(id: nid(), name: 'Text', type: LayerType.text, offset: Offset(canvasW / 2, canvasH / 2), textColor: colour)); selected = layers.length - 1; refresh(); }),
        IconButton(icon: const Icon(Icons.tune, color: kCream), tooltip: 'Adjustment layer',
          onPressed: () { pushUndo(); layers.add(Layer(id: nid(), name: 'Adjustment', type: LayerType.adjustment)); selected = layers.length - 1; refresh(); }),
      ]),
      ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.42),
        child: ListView.builder(shrinkWrap: true, itemCount: layers.length, itemBuilder: (_, i) {
          final idx = layers.length - 1 - i; final l = layers[idx]; final isSel = idx == selected;
          return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: isSel ? kSurface2 : Colors.transparent, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isSel ? kCream.withValues(alpha: .5) : Colors.transparent)),
            child: Row(children: [
              _thumb(l), const SizedBox(width: 10),
              Expanded(child: InkWell(onTap: () { selected = idx; refresh(); },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name, style: const TextStyle(color: kCream, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                  Text('${l.type.name} · ${(l.opacity * 100).round()}% · ${_blendName(l.blend)}${l.maskStrokes.isNotEmpty ? ' · mask' : ''}',
                    style: const TextStyle(color: kMuted, fontSize: 12))]))),
              IconButton(icon: Icon(l.visible ? Icons.visibility : Icons.visibility_off, color: kCream),
                onPressed: () { l.visible = !l.visible; refresh(); }),
              IconButton(icon: const Icon(Icons.keyboard_arrow_up, color: kCream),
                onPressed: idx < layers.length - 1 ? () { pushUndo(); layers.insert(idx + 1, layers.removeAt(idx)); selected = idx + 1; refresh(); } : null),
              IconButton(icon: const Icon(Icons.keyboard_arrow_down, color: kCream),
                onPressed: idx > 0 ? () { pushUndo(); layers.insert(idx - 1, layers.removeAt(idx)); selected = idx - 1; refresh(); } : null),
            ]));
        })),
      Row(children: [const Text('Opacity', style: TextStyle(color: kMuted)),
        Expanded(child: Slider(value: sel.opacity, onChanged: (v) { sel.opacity = v; refresh(); }))]),
      Row(children: [const Text('Blend', style: TextStyle(color: kMuted)), const SizedBox(width: 12),
        DropdownButton<BlendMode>(value: sel.blend, dropdownColor: kSurface2, style: const TextStyle(color: kCream),
          items: _blends.map((b) => DropdownMenuItem(value: b, child: Text(_blendName(b)))).toList(),
          onChanged: (v) { if (v != null) { pushUndo(); sel.blend = v; refresh(); } }),
        const Spacer(),
        TextButton.icon(icon: Icon(maskMode ? Icons.circle : Icons.circle_outlined, color: maskMode ? Colors.redAccent : kCream),
          label: Text(maskMode ? 'Mask on' : 'Mask', style: TextStyle(color: maskMode ? Colors.redAccent : kCream)),
          onPressed: () { maskMode = !maskMode; refresh(); if (maskMode) Navigator.pop(ctx); }),
        IconButton(icon: const Icon(Icons.copy, color: kCream), tooltip: 'Duplicate', onPressed: () async {
          pushUndo(); final copy = await Layer.fromJson(sel.toJson()); copy.id = nid(); copy.name = '${sel.name} copy';
          layers.insert(selected + 1, copy); selected++; refresh(); }),
        IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), tooltip: 'Delete',
          onPressed: layers.length > 1 ? () { pushUndo(); layers.removeAt(selected); selected = selected.clamp(0, layers.length - 1); refresh(); } : null),
      ]),
    ]));
  });

  void showAdjust() {
    if (sel.type != LayerType.adjustment) {
      pushUndo(); layers.add(Layer(id: nid(), name: 'Adjustment', type: LayerType.adjustment));
      selected = layers.length - 1; setState(() {});
    }
    _sheet((ctx, setSheet) {
      Widget row(String label, double v, double min, double max, ValueChanged<double> f) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: const TextStyle(color: kCream))),
        Expanded(child: Slider(value: v, min: min, max: max, onChanged: (x) { f(x); setSheet(() {}); setState(() {}); })),
        SizedBox(width: 44, child: Text(v.round().toString(), style: const TextStyle(color: kMuted), textAlign: TextAlign.right))]);
      return Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Adjustment layer', style: TextStyle(color: kCream, fontSize: 20, fontWeight: FontWeight.w800)),
        const Text('Original photo bodlabe na, layer off korlei ager moto', style: TextStyle(color: kMuted, fontSize: 12)),
        row('Brightness', sel.brightness, -100, 100, (v) => sel.brightness = v),
        row('Contrast', sel.contrast, -100, 100, (v) => sel.contrast = v),
        row('Saturation', sel.saturation, -100, 100, (v) => sel.saturation = v),
        row('Hue', sel.hue, -180, 180, (v) => sel.hue = v),
      ]));
    });
  }
  void showColour() {
    const palette = [0xFF000000, 0xFFFFFFFF, 0xFFFF5A3C, 0xFFFF7A1A, 0xFFFFC53C, 0xFF7AC74F, 0xFF2E9E6B, 0xFF1E90C7,
      0xFF2456C8, 0xFF7A4FC9, 0xFFE84FA0, 0xFF8A5A3B, 0xFFF2C9A0, 0xFF8B93A1, 0xFF3A3F47, 0xFF0E5A5A];
    _sheet((ctx, _) => Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Colour', style: TextStyle(color: kCream, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, children: palette.map((c) => InkWell(
          onTap: () { setState(() => colour = Color(c)); Navigator.pop(ctx); },
          child: Container(width: 52, height: 52, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle,
            border: Border.all(color: colour.toARGB32() == c ? kCream : Colors.white24, width: 3))))).toList()),
      ])));
  }
  void showExport() => _sheet((ctx, _) => Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Export / Save', style: TextStyle(color: kCream, fontSize: 20, fontWeight: FontWeight.w800)),
      ListTile(leading: const Icon(Icons.image, color: kCream), title: const Text('PNG export', style: TextStyle(color: kCream)),
        onTap: () { Navigator.pop(ctx); exportImage(false); }),
      ListTile(leading: const Icon(Icons.photo, color: kCream), title: const Text('JPG export', style: TextStyle(color: kCream)),
        onTap: () { Navigator.pop(ctx); exportImage(true); }),
      ListTile(leading: const Icon(Icons.layers, color: kCream), title: const Text('Project save (layer shoho)', style: TextStyle(color: kCream)),
        subtitle: const Text('Pore abar khule edit kora jabe', style: TextStyle(color: kMuted)),
        onTap: () { Navigator.pop(ctx); saveProject(); }),
    ])));
  void showOpen() => _sheet((ctx, _) => Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Open', style: TextStyle(color: kCream, fontSize: 20, fontWeight: FontWeight.w800)),
      ListTile(leading: const Icon(Icons.photo_library, color: kCream), title: const Text('Photo', style: TextStyle(color: kCream)),
        onTap: () { Navigator.pop(ctx); openPhoto(); }),
      ListTile(leading: const Icon(Icons.folder_open, color: kCream), title: const Text('PSD / Project / Image file', style: TextStyle(color: kCream)),
        subtitle: const Text('PSD basic layered import', style: TextStyle(color: kMuted)),
        onTap: () { Navigator.pop(ctx); openFile(); }),
    ])));

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 8, 4), child: Row(children: [
        const Text('RongTuli', style: TextStyle(color: kCream, fontSize: 24, fontWeight: FontWeight.w900)),
        const Spacer(),
        IconButton(icon: const Icon(Icons.folder_open, color: kCream), tooltip: 'Open', onPressed: showOpen),
        IconButton(icon: Icon(Icons.undo, color: undoStack.isEmpty ? kMuted : kCream), tooltip: 'Undo', onPressed: undo),
        IconButton(icon: Icon(Icons.redo, color: redoStack.isEmpty ? kMuted : kCream), tooltip: 'Redo', onPressed: redo),
        FilledButton(onPressed: showExport, style: FilledButton.styleFrom(backgroundColor: kOrange, foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Export')),
      ])),
      if (maskMode) Container(width: double.infinity, color: Colors.redAccent.withValues(alpha: .85),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: const Text('Mask edit hocche — paint korle lukabe, erase korle firbe',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
      if (status.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Text(status, style: const TextStyle(color: kMuted, fontSize: 12))),
      Expanded(child: LayoutBuilder(builder: (ctx, cons) {
        final size = Size(cons.maxWidth, cons.maxHeight);
        return Stack(children: [
          Listener(
            onPointerDown: (_) { pointers++; if (pointers == 2) activeStroke = null; },
            onPointerUp: (_) => pointers = math.max(0, pointers - 1),
            onPointerCancel: (_) => pointers = 0,
            child: GestureDetector(
              onScaleStart: (d) { startScale = viewScale; startFocal = d.focalPoint; startOffset = viewOffset;
                if (d.pointerCount == 1) onDown(d.localFocalPoint, size); },
              onScaleUpdate: (d) {
                if (d.pointerCount >= 2) {
                  setState(() { viewScale = (startScale * d.scale).clamp(0.5, 6); viewOffset = startOffset + (d.focalPoint - startFocal); });
                } else { onMove(d.localFocalPoint, size, d.focalPointDelta); }
              },
              onScaleEnd: (_) { activeStroke = null; selStart = null; setState(() {}); },
              onDoubleTap: () => setState(() { viewScale = viewScale > 1.1 ? 1 : 2; viewOffset = Offset.zero; }),
              child: CustomPaint(size: size, painter: CanvasPainter(layers, canvasW, canvasH, selection, ellipseSelect,
                  viewScale: viewScale, viewOffset: viewOffset)),
            ),
          ),
          Positioned(right: 12, top: 8, child: InkWell(
            onTap: () => setState(() { viewScale = 1; viewOffset = Offset.zero; }),
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: kSurface.withValues(alpha: .9), borderRadius: BorderRadius.circular(20)),
              child: Text(viewScale <= 1.01 ? 'Fit' : '${(viewScale * 100).round()}%',
                style: const TextStyle(color: kCream, fontWeight: FontWeight.w700))))),
          Positioned(left: 12, top: 8, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: kSurface.withValues(alpha: .9), borderRadius: BorderRadius.circular(20)),
            child: Text(sel.name, style: const TextStyle(color: kMuted, fontSize: 12)))),
        ]);
      })),
      Container(color: kSurface, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: _contextStrip()),
      Container(color: kBg, padding: const EdgeInsets.fromLTRB(8, 6, 8, 10), child: Row(children: [
        _toolBtn(Tool.move, Icons.open_with, 'Move'),
        _toolBtn(Tool.brush, Icons.brush, 'Brush'),
        _toolBtn(Tool.eraser, Icons.auto_fix_off, 'Erase'),
        _toolBtn(Tool.select, Icons.crop_square, 'Select'),
        _toolBtn(Tool.text, Icons.text_fields, 'Text'),
        _toolBtn(Tool.colour, Icons.colorize, 'Colour'),
        Container(width: 1, height: 44, color: kSurface2, margin: const EdgeInsets.symmetric(horizontal: 4)),
        _panelBtn(Icons.layers, 'Layers', showLayers),
        _panelBtn(Icons.tune, 'Adjust', showAdjust),
      ])),
    ])));
  }
  Widget _contextStrip() {
    if (tool == Tool.brush || tool == Tool.eraser || maskMode) {
      return Row(children: [
        Container(width: math.min(brushSize, 34), height: math.min(brushSize, 34),
          decoration: BoxDecoration(color: colour, shape: BoxShape.circle, border: Border.all(color: kCream))),
        const SizedBox(width: 8),
        Text('${brushSize.round()}px', style: const TextStyle(color: kCream, fontWeight: FontWeight.w700)),
        Expanded(child: Slider(value: brushSize, min: 4, max: 140, onChanged: (v) => setState(() => brushSize = v))),
        Text('${(brushOpacity * 100).round()}%', style: const TextStyle(color: kMuted)),
        SizedBox(width: 90, child: Slider(value: brushOpacity, min: .1, max: 1, onChanged: (v) => setState(() => brushOpacity = v))),
      ]);
    }
    if (tool == Tool.select) {
      return Row(children: [
      ChoiceChip(label: const Text('Rectangle'), selected: !ellipseSelect, onSelected: (_) => setState(() => ellipseSelect = false)),
      const SizedBox(width: 8),
      ChoiceChip(label: const Text('Ellipse'), selected: ellipseSelect, onSelected: (_) => setState(() => ellipseSelect = true)),
      const Spacer(),
      TextButton(onPressed: selection == null ? null : () => setState(() => selection = null), child: const Text('Selection bad')),
    ]);
    }
    if (tool == Tool.text) {
      return Row(children: [
      const Text('Text size', style: TextStyle(color: kCream)),
      Expanded(child: Slider(value: sel.type == LayerType.text ? sel.textSize : 72, min: 24, max: 220,
        onChanged: (v) => setState(() { if (sel.type == LayerType.text) sel.textSize = v; }))),
      TextButton(onPressed: sel.type == LayerType.text ? editText : null, child: const Text('Likho')),
    ]);
    }
    if (tool == Tool.colour) {
      return Row(children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(color: colour, shape: BoxShape.circle, border: Border.all(color: kCream))),
      const SizedBox(width: 10),
      const Expanded(child: Text('Colour beche nao, brush/text e lagbe', style: TextStyle(color: kMuted))),
      FilledButton(onPressed: showColour, child: const Text('Colour')),
    ]);
    }
    return const Row(children: [Icon(Icons.open_with, color: kMuted, size: 18), SizedBox(width: 8),
      Text('Layer tene sorau · du angul e zoom/pan', style: TextStyle(color: kMuted))]);
  }
  Widget _toolBtn(Tool t, IconData icon, String label) {
    final active = tool == t && !maskMode;
    return Expanded(child: InkWell(borderRadius: BorderRadius.circular(18),
      onTap: () { setState(() { tool = t; maskMode = false; }); if (t == Tool.colour) showColour(); },
      child: AnimatedContainer(duration: const Duration(milliseconds: 180), curve: Curves.easeOutBack,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: active ? kOrange : kSurface, borderRadius: BorderRadius.circular(18)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 24),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))]))));
  }
  Widget _panelBtn(IconData icon, String label, VoidCallback f) =>
    Expanded(child: InkWell(borderRadius: BorderRadius.circular(18), onTap: f,
      child: Container(padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: kSurface2)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: kCream, size: 24),
          Text(label, style: const TextStyle(color: kCream, fontSize: 11, fontWeight: FontWeight.w700))]))));
}

class CanvasPainter extends CustomPainter {
  CanvasPainter(this.layers, this.w, this.h, this.selection, this.ellipse, {this.viewScale = 1, this.viewOffset = Offset.zero});
  final List<Layer> layers; final double w, h; final Rect? selection; final bool ellipse;
  final double viewScale; final Offset viewOffset;
  @override void paint(Canvas canvas, Size size) {
    final exporting = size.width == w && size.height == h && viewScale == 1 && viewOffset == Offset.zero;
    final fit = exporting ? 1.0 : math.min(size.width / w, size.height / h);
    final origin = exporting ? Offset.zero : Offset((size.width - w * fit) / 2, (size.height - h * fit) / 2) + viewOffset;
    canvas.save(); canvas.translate(origin.dx, origin.dy); canvas.scale(fit * viewScale);
    final rect = Rect.fromLTWH(0, 0, w, h);
    if (!exporting) {
      const s = 36.0;
      final p1 = Paint()..color = const Color(0xFF3A332E), p2 = Paint()..color = const Color(0xFF2C2622);
      for (var y = 0.0; y < h; y += s) for (var x = 0.0; x < w; x += s) {
        canvas.drawRect(Rect.fromLTWH(x, y, s, s), (((x + y) / s).round() % 2 == 0) ? p1 : p2);
      }
    }
    canvas.clipRect(rect);
    _drawUpTo(canvas, layers.length - 1, rect);
    if (!exporting) {
      canvas.drawRect(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2 / (fit * viewScale)..color = Colors.white24);
      if (selection != null) {
        final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5 / (fit * viewScale)..color = Colors.white;
        if (ellipse) {
          canvas.drawOval(selection!, p);
        } else {
          canvas.drawRect(selection!, p);
        }
      }
    }
    canvas.restore();
  }
  void _drawUpTo(Canvas canvas, int idx, Rect rect) {
    if (idx < 0) return;
    final l = layers[idx];
    if (l.type == LayerType.adjustment) {
      if (!l.visible) { _drawUpTo(canvas, idx - 1, rect); return; }
      canvas.saveLayer(rect, Paint()..colorFilter = ColorFilter.matrix(
          adjustmentMatrix(l.brightness, l.contrast, l.saturation, l.hue)));
      _drawUpTo(canvas, idx - 1, rect);
      canvas.restore();
      return;
    }
    _drawUpTo(canvas, idx - 1, rect);
    if (!l.visible) return;
    canvas.saveLayer(rect, Paint()..blendMode = l.blend);
    if (l.opacity < 1) canvas.saveLayer(rect, Paint()..color = Colors.white.withValues(alpha: l.opacity));
    _drawLayer(canvas, l, rect);
    if (l.opacity < 1) canvas.restore();
    for (final s in l.maskStrokes) {
      _drawStroke(canvas, s, Paint()..blendMode = BlendMode.dstOut);
    }
    canvas.restore();
  }
  void _drawLayer(Canvas canvas, Layer l, Rect rect) {
    switch (l.type) {
      case LayerType.scene: _drawScene(canvas); break;
      case LayerType.image: if (l.image != null) canvas.drawImage(l.image!, l.offset, Paint()); break;
      case LayerType.paint:
        canvas.save(); canvas.translate(l.offset.dx, l.offset.dy);
        for (final s in l.strokes) {
          if (s.clip != null) {
            canvas.save();
            if (s.clipEllipse) {
              canvas.clipPath(Path()..addOval(s.clip!));
            } else {
              canvas.clipRect(s.clip!);
            }
            _drawStroke(canvas, s, null); canvas.restore();
          } else { _drawStroke(canvas, s, null); }
        }
        canvas.restore(); break;
      case LayerType.text:
        final tp = TextPainter(text: TextSpan(text: l.text, style: TextStyle(color: l.textColor, fontSize: l.textSize,
            fontWeight: FontWeight.w800, shadows: const [Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(2, 2))])),
          textDirection: TextDirection.ltr)..layout(maxWidth: w);
        tp.paint(canvas, l.offset - Offset(tp.width / 2, tp.height / 2)); break;
      case LayerType.adjustment: break;
    }
  }
  void _drawStroke(Canvas canvas, Stroke s, Paint? override) {
    if (s.points.isEmpty) return;
    final p = override ?? Paint()
      ..color = s.color..strokeWidth = s.size..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke..blendMode = s.erase ? BlendMode.dstOut : BlendMode.srcOver;
    if (override != null) p..strokeWidth = s.size..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
    if (s.points.length == 1) {
      canvas.drawCircle(s.points.first, s.size / 2, Paint()..color = s.color..blendMode = p.blendMode);
      return;
    }
    final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
    for (final pt in s.points.skip(1)) {
      path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, p);
  }
  void _drawScene(Canvas canvas) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * .62), Paint()..shader = const LinearGradient(
      colors: [Color(0xFFFFB25E), Color(0xFFD98A7A), Color(0xFF7A6AA8)],
      begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(Rect.fromLTWH(0, 0, w, h * .62)));
    canvas.drawCircle(Offset(w * .5, h * .34), w * .11, Paint()..color = const Color(0xFFFFDF8A));
    canvas.drawPath(Path()..moveTo(0, h * .62)..lineTo(w * .36, h * .42)..lineTo(w * .68, h * .62)..close(),
        Paint()..color = const Color(0xFF2E5A46));
    canvas.drawPath(Path()..moveTo(w * .45, h * .62)..lineTo(w * .8, h * .45)..lineTo(w, h * .62)..close(),
        Paint()..color = const Color(0xFF23483A));
    canvas.drawRect(Rect.fromLTWH(0, h * .62, w, h * .38), Paint()..color = const Color(0xFF1E7A84));
    final shine = Paint()..color = Colors.white.withValues(alpha: .5)..strokeWidth = 5..strokeCap = StrokeCap.round;
    for (var i = 0; i < 26; i++) {
      final y = h * .66 + (i % 7) * h * .045, x = ((i * 173) % w).toDouble();
      canvas.drawLine(Offset(x, y), Offset(x + 70, y), shine);
    }
    canvas.drawPath(Path()..moveTo(w * .3, h * .78)..lineTo(w * .7, h * .78)..lineTo(w * .62, h * .85)..lineTo(w * .38, h * .85)..close(),
        Paint()..color = const Color(0xFF5A3720));
    canvas.drawLine(Offset(w * .5, h * .78), Offset(w * .5, h * .58), Paint()..color = const Color(0xFF3C2819)..strokeWidth = 9);
    canvas.drawPath(Path()..moveTo(w * .5, h * .58)..lineTo(w * .5, h * .76)..lineTo(w * .64, h * .76)..close(),
        Paint()..color = const Color(0xFFFFF5DC));
  }
  @override bool shouldRepaint(covariant CanvasPainter old) => true;
}

class PsdLayerData { PsdLayerData(this.name, this.left, this.top, this.w, this.h, this.rgba, this.opacity, this.visible, this.blend);
  String name; int left, top, w, h; Uint8List rgba; double opacity; bool visible; BlendMode blend; }
class PsdDoc { PsdDoc(this.w, this.h, this.layers); int w, h; List<PsdLayerData> layers; }

class PsdParser {
  static PsdDoc parse(Uint8List b) {
    final d = ByteData.sublistView(b); var o = 0;
    int u8() => b[o++];
    int u16() { final v = d.getUint16(o); o += 2; return v; }
    int i16() { final v = d.getInt16(o); o += 2; return v; }
    int u32() { final v = d.getUint32(o); o += 4; return v; }
    int i32() { final v = d.getInt32(o); o += 4; return v; }
    String tag4() { final s = String.fromCharCodes(b.sublist(o, o + 4)); o += 4; return s; }
    if (tag4() != '8BPS') throw 'PSD na';
    if (u16() != 1) throw 'PSB support nai, PSD dao';
    o += 6;
    final channels = u16(); final h = u32(); final w = u32(); final depth = u16(); final mode = u16();
    if (depth != 8) throw 'shudhu 8-bit PSD';
    if (mode != 3) throw 'shudhu RGB PSD';
    o += u32(); o += u32();
    final layerMaskLen = u32(); final layerMaskEnd = o + layerMaskLen;
    final layers = <PsdLayerData>[];
    Uint8List plane(int lw, int lh, int compression, List<int>? rowCounts) {
      final out = Uint8List(lw * lh);
      if (compression == 0) { out.setRange(0, lw * lh, b.sublist(o, o + lw * lh)); o += lw * lh; }
      else if (compression == 1) {
        final counts = rowCounts ?? [for (var y = 0; y < lh; y++) u16()];
        for (var y = 0; y < lh; y++) {
          var x = 0; final rowEnd = o + counts[y];
          while (o < rowEnd && x < lw) {
            final n = d.getInt8(o); o++;
            if (n >= 0) { for (var k = 0; k < n + 1 && x < lw; k++) {
              out[y * lw + x++] = b[o++];
            } }
            else if (n != -128) { final v = b[o++]; for (var k = 0; k < -n + 1 && x < lw; k++) {
              out[y * lw + x++] = v;
            } }
          }
          o = rowEnd;
        }
      }
      return out;
    }
    if (layerMaskLen > 0) {
      final layerInfoLen = u32(); final layerInfoEnd = o + layerInfoLen;
      var count = i16(); if (count < 0) count = -count;
      final recs = <Map<String, dynamic>>[];
      for (var i = 0; i < count; i++) {
        final top = i32(), left = i32(), bottom = i32(), right = i32();
        final chCount = u16(); final chans = <List<int>>[];
        for (var c = 0; c < chCount; c++) { final id = i16(); final len = u32(); chans.add([id, len]); }
        tag4(); final blendKey = tag4();
        final opacity = u8() / 255; u8(); final flags = u8(); u8();
        final extraLen = u32(); final extraStart = o;
        o += u32(); o += u32();
        final nameLen = u8();
        final name = nameLen == 0 ? 'Layer ${i + 1}' : String.fromCharCodes(b.sublist(o, o + nameLen));
        o = extraStart + extraLen;
        recs.add({'top': top, 'left': left, 'bottom': bottom, 'right': right, 'chans': chans, 'blend': blendKey,
          'opacity': opacity, 'visible': (flags & 2) == 0, 'name': name});
      }
      for (final r in recs) {
        final lw = (r['right'] as int) - (r['left'] as int), lh = (r['bottom'] as int) - (r['top'] as int);
        final chanData = <int, Uint8List>{};
        for (final ch in r['chans'] as List<List<int>>) {
          final start = o; final compression = u16();
          chanData[ch[0]] = (lw > 0 && lh > 0) ? plane(lw, lh, compression, null) : Uint8List(0);
          o = start + ch[1];
        }
        if (lw <= 0 || lh <= 0) continue;
        final rgba = Uint8List(lw * lh * 4);
        for (var i = 0; i < lw * lh; i++) {
          rgba[i * 4] = chanData[0]?[i] ?? 0; rgba[i * 4 + 1] = chanData[1]?[i] ?? 0;
          rgba[i * 4 + 2] = chanData[2]?[i] ?? 0; rgba[i * 4 + 3] = chanData[-1]?[i] ?? 255;
        }
        layers.add(PsdLayerData(r['name'], r['left'], r['top'], lw, lh, rgba, r['opacity'], r['visible'], _blend(r['blend'])));
      }
      o = layerInfoEnd;
    }
    o = layerMaskEnd;
    if (layers.isEmpty) {
      final compression = u16(); final planes = <Uint8List>[];
      if (compression == 1) {
        final counts = [for (var i = 0; i < h * channels; i++) u16()];
        for (var c = 0; c < channels; c++) {
          planes.add(plane(w, h, 1, counts.sublist(c * h, (c + 1) * h)));
        }
      } else {
        for (var c = 0; c < channels; c++) {
          planes.add(plane(w, h, compression, null));
        }
      }
      final rgba = Uint8List(w * h * 4);
      for (var i = 0; i < w * h; i++) {
        rgba[i * 4] = planes.isNotEmpty ? planes[0][i] : 0;
        rgba[i * 4 + 1] = planes.length > 1 ? planes[1][i] : 0;
        rgba[i * 4 + 2] = planes.length > 2 ? planes[2][i] : 0;
        rgba[i * 4 + 3] = planes.length > 3 ? planes[3][i] : 255;
      }
      layers.add(PsdLayerData('Merged', 0, 0, w, h, rgba, 1, true, BlendMode.srcOver));
    }
    return PsdDoc(w, h, layers);
  }
  static BlendMode _blend(String k) => switch (k) {
    'mul ' => BlendMode.multiply, 'scrn' => BlendMode.screen, 'over' => BlendMode.overlay,
    'dark' => BlendMode.darken, 'lite' => BlendMode.lighten, 'sLit' => BlendMode.softLight,
    'diff' => BlendMode.difference, _ => BlendMode.srcOver };
}
