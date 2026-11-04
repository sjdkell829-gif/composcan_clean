import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'CompoScan',
        theme: ThemeData(useMaterial3: true),
        home: const MiPagina());
  }
}

class MiPagina extends StatefulWidget {
  const MiPagina({super.key});
  @override
  State<MiPagina> createState() => _MiPaginaState();
}

class _MiPaginaState extends State<MiPagina> with TickerProviderStateMixin {
  bool _isCupertino = false;
  final _controller = TextEditingController();
  String _resultado = "";
  late AnimationController _rotationController;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _rotationController =
        AnimationController(vsync: this, duration: const Duration(seconds: 20))
          ..repeat();
    _pulseController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _pulseController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _mostrarAlerta({required String titulo, required String mensaje}) {
    if (_isCupertino) {
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title:
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
          content: Padding(
              padding: const EdgeInsets.only(top: 8), child: Text(mensaje)),
          actions: [
            CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(ctx),
                child: const Text("OK"))
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(children: [
            Icon(
                _resultado.startsWith("Error")
                    ? Icons.error_outline
                    : Icons.check_circle_outline,
                color:
                    _resultado.startsWith("Error") ? Colors.red : Colors.green),
            const SizedBox(width: 8),
            Text(titulo)
          ]),
          content: Text(mensaje),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text("OK"))
          ],
        ),
      );
    }
  }

  void _onPrueba() {
    final texto = _controller.text.trim();
    if (texto.isEmpty) {
      setState(() => _resultado = "Escribe algo primero");
      _mostrarAlerta(
          titulo: _isCupertino ? "Campo vacio" : "Campo vacio",
          mensaje: "Tienes que escribir algo antes de darle a Prueba.");
      return;
    }
    final soloLetras = RegExp(r'^[a-zA-Z ]+$').hasMatch(texto);
    if (!soloLetras) {
      setState(() => _resultado = "Error: Solo letras - escribiste: $texto");
      _mostrarAlerta(
          titulo: "Error de validacion",
          mensaje: "Solo se permiten letras. Escribiste: $texto");
      return;
    }
    setState(() => _resultado = "Texto valido: $texto");
    _mostrarAlerta(
        titulo: _isCupertino ? "Listo!" : "Texto guardado con exito!",
        mensaje: "Se guardo correctamente: $texto");
  }

  @override
  Widget build(BuildContext context) {
    if (_isCupertino) {
      return CupertinoTheme(
        data: const CupertinoThemeData(
            brightness: Brightness.dark,
            primaryColor: CupertinoColors.systemPurple),
        child: CupertinoPageScaffold(
          backgroundColor: const Color(0xFF0A0A0F),
          navigationBar: CupertinoNavigationBar(
            middle: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: CupertinoColors.systemPurple,
                      borderRadius: BorderRadius.circular(8)),
                  child: const Icon(CupertinoIcons.qrcode,
                      size: 14, color: CupertinoColors.white)),
              const SizedBox(width: 8),
              const Text("CompoScan",
                  style: TextStyle(fontWeight: FontWeight.w800))
            ]),
            backgroundColor: const Color(0xFF1C1C22).withValues(alpha: 0.8),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(CupertinoIcons.moon_stars, size: 16),
              const SizedBox(width: 6),
              CupertinoSwitch(
                  value: _isCupertino,
                  activeTrackColor: CupertinoColors.systemPurple,
                  onChanged: (v) => setState(() => _isCupertino = v)),
            ]),
          ),
          child: _contenido(isCupertino: true),
        ),
      );
    } else {
      return Theme(
        data: ThemeData.light(useMaterial3: true).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple)),
        child: Scaffold(
          backgroundColor: const Color(0xFFF8F6FF),
          appBar: AppBar(
            elevation: 0,
            backgroundColor: Colors.white,
            title: Row(children: [
              Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Colors.deepPurple, Colors.purpleAccent]),
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.qr_code_scanner,
                      size: 18, color: Colors.white)),
              const SizedBox(width: 10),
              const Text("CompoScan",
                  style: TextStyle(fontWeight: FontWeight.w800))
            ]),
            actions: [
              const Icon(Icons.light_mode, size: 18),
              const SizedBox(width: 4),
              Switch(
                  value: _isCupertino,
                  activeThumbColor: Colors.deepPurple,
                  activeTrackColor: Colors.deepPurple.withValues(alpha: 0.4),
                  onChanged: (v) => setState(() => _isCupertino = v)),
              const SizedBox(width: 4),
              const Icon(Icons.dark_mode, size: 18),
              const SizedBox(width: 12),
            ],
          ),
          body: _contenido(isCupertino: false),
        ),
      );
    }
  }

  Widget _contenido({required bool isCupertino}) {
    return Stack(
      children: [
        Center(
          child: RotationTransition(
            turns: _rotationController,
            child: Opacity(
              opacity: 0.04,
              child: Text("COMPOSCAN",
                  style: TextStyle(
                      fontSize: 90,
                      fontWeight: FontWeight.w900,
                      color: isCupertino ? Colors.white : Colors.deepPurple,
                      letterSpacing: 8)),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ScaleTransition(
                    scale: Tween(begin: 0.95, end: 1.0).animate(CurvedAnimation(
                        parent: _pulseController, curve: Curves.easeInOut)),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                            colors: isCupertino
                                ? [
                                    const Color(0xFF2A2A35),
                                    const Color(0xFF1A1A25)
                                  ]
                                : [Colors.white, const Color(0xFFF0EBFF)]),
                        boxShadow: [
                          BoxShadow(
                              color: (isCupertino
                                      ? Colors.purple
                                      : Colors.deepPurple)
                                  .withValues(alpha: 0.15),
                              blurRadius: 20,
                              offset: const Offset(0, 8))
                        ],
                        border: Border.all(
                            color: (isCupertino
                                    ? CupertinoColors.systemPurple
                                    : Colors.deepPurple)
                                .withValues(alpha: 0.1)),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const GifAnimado(
                                    path: 'asset/images/freddy.gif'),
                                Positioned.fill(
                                    child: Container(
                                        decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.6)
                                    ])))),
                                Positioned(
                                  bottom: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(20),
                                        border:
                                            Border.all(color: Colors.white24)),
                                    child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.visibility,
                                              size: 12, color: Colors.white70),
                                          SizedBox(width: 6),
                                          Text("Texto enfrente del GIF",
                                              style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold))
                                        ]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.auto_awesome,
                                    size: 14,
                                    color: isCupertino
                                        ? CupertinoColors.systemPurple
                                        : Colors.deepPurple),
                                const SizedBox(width: 6),
                                Text("Animatronico detectado",
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isCupertino
                                            ? CupertinoColors.systemGrey
                                            : Colors.deepPurple))
                              ]),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4))
                        ]),
                    child: isCupertino
                        ? CupertinoTextField(
                            controller: _controller,
                            placeholder: "Solo letras... prueba con tu nombre",
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            prefix: const Padding(
                                padding: EdgeInsets.only(left: 12),
                                child: Icon(CupertinoIcons.pencil,
                                    size: 18,
                                    color: CupertinoColors.systemGrey)),
                            decoration: BoxDecoration(
                                color: const Color(0xFF1E1E28),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: CupertinoColors.systemGrey
                                        .withValues(alpha: 0.2))),
                            style: const TextStyle(color: Colors.white),
                          )
                        : TextField(
                            controller: _controller,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                            decoration: InputDecoration(
                              labelText: "Solo letras",
                              hintText: "Escribe tu nombre o algo...",
                              prefixIcon: const Icon(Icons.edit_outlined),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                      color: Colors.deepPurple
                                          .withValues(alpha: 0.1))),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                      color: Colors.deepPurple, width: 1.5)),
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: isCupertino
                        ? CupertinoButton.filled(
                            borderRadius: BorderRadius.circular(14),
                            onPressed: _onPrueba,
                            child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(CupertinoIcons.check_mark_circled,
                                      size: 18),
                                  SizedBox(width: 8),
                                  Text("Prueba",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold))
                                ]),
                          )
                        : ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                                shadowColor:
                                    Colors.deepPurple.withValues(alpha: 0.4)),
                            onPressed: _onPrueba,
                            child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.bolt, size: 18),
                                  SizedBox(width: 8),
                                  Text("Prueba",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15))
                                ]),
                          ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: isCupertino
                        ? CupertinoButton(
                            borderRadius: BorderRadius.circular(14),
                            color: CupertinoColors.systemPurple
                                .withValues(alpha: 0.2),
                            onPressed: () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                    builder: (_) =>
                                        FnafPage(isCupertino: isCupertino))),
                            child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(CupertinoIcons.moon_stars_fill,
                                      size: 18),
                                  SizedBox(width: 8),
                                  Text("Ir a 5 noches con alfredo",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold))
                                ]),
                          )
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                    color: Colors.deepPurple
                                        .withValues(alpha: 0.3)),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                                backgroundColor:
                                    Colors.deepPurple.withValues(alpha: 0.05)),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        FnafPage(isCupertino: isCupertino))),
                            child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.nights_stay, size: 18),
                                  SizedBox(width: 8),
                                  Text("Ir a 5 noches con alfredo",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold))
                                ]),
                          ),
                  ),
                  const SizedBox(height: 24),
                  if (_resultado.isNotEmpty)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutBack,
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: _resultado.startsWith("Error") ||
                                    _resultado.startsWith("Escribe")
                                ? [Colors.red.shade50, Colors.orange.shade50]
                                : [Colors.green.shade50, Colors.teal.shade50]),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: _resultado.startsWith("Error") ||
                                    _resultado.startsWith("Escribe")
                                ? Colors.red.withValues(alpha: 0.3)
                                : Colors.green.withValues(alpha: 0.3),
                            width: 1.2),
                        boxShadow: [
                          BoxShadow(
                              color: (_resultado.startsWith("Error")
                                      ? Colors.red
                                      : Colors.green)
                                  .withValues(alpha: 0.1),
                              blurRadius: 12,
                              offset: const Offset(0, 4))
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                  color: _resultado.startsWith("Error")
                                      ? Colors.red
                                      : Colors.green,
                                  shape: BoxShape.circle),
                              child: Icon(
                                  _resultado.startsWith("Error") ||
                                          _resultado.startsWith("Escribe")
                                      ? Icons.close
                                      : Icons.check,
                                  size: 16,
                                  color: Colors.white)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(_resultado,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: _resultado.startsWith("Error") ||
                                              _resultado.startsWith("Escribe")
                                          ? Colors.red.shade800
                                          : Colors.green.shade800))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class FnafPage extends StatelessWidget {
  final bool isCupertino;
  const FnafPage({super.key, required this.isCupertino});
  static const String letraPreview =
      "It's been so long,\nSince I last have seen my son\n";
  Widget _buildContenido(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: (isCupertino
                          ? CupertinoColors.systemPurple
                          : Colors.deepPurple)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(isCupertino ? CupertinoIcons.star_fill : Icons.star,
                    size: 14,
                    color: isCupertino
                        ? CupertinoColors.systemPurple
                        : Colors.deepPurple),
                const SizedBox(width: 6),
                Text("EASTER EGG",
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: isCupertino
                            ? CupertinoColors.systemPurple
                            : Colors.deepPurple))
              ]),
            ),
            const SizedBox(height: 16),
            Text("5 Noches con Alfredo",
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: isCupertino ? Colors.white : Colors.black87,
                    letterSpacing: -0.5)),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.purple.withValues(alpha: 0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 8))
                  ]),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset('asset/images/papu.png',
                      height: 160, fit: BoxFit.cover)),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isCupertino ? const Color(0xFF1E1E28) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: (isCupertino
                            ? CupertinoColors.systemPurple
                            : Colors.deepPurple)
                        .withValues(alpha: 0.15)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                            color: isCupertino
                                ? CupertinoColors.systemPurple
                                : Colors.deepPurple,
                            borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.music_note,
                            size: 14, color: Colors.white)),
                    const SizedBox(width: 10),
                    const Text("It's Been So Long",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    const Icon(Icons.favorite,
                        size: 16, color: Colors.pinkAccent)
                  ]),
                  const SizedBox(height: 12),
                  Container(
                      height: 1,
                      color: (isCupertino
                              ? CupertinoColors.systemGrey
                              : Colors.grey)
                          .withValues(alpha: 0.15)),
                  const SizedBox(height: 12),
                  const Text(letraPreview,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: isCupertino
                  ? CupertinoButton.filled(
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Regresar",
                          style: TextStyle(fontWeight: FontWeight.bold)))
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0),
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Regresar",
                          style: TextStyle(fontWeight: FontWeight.bold))),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isCupertino) {
      return CupertinoTheme(
          data: const CupertinoThemeData(brightness: Brightness.dark),
          child: CupertinoPageScaffold(
              backgroundColor: const Color(0xFF0A0A0F),
              navigationBar: const CupertinoNavigationBar(
                  middle: Text("5 noches con alfredo")),
              child: _buildContenido(context)));
    } else {
      return Scaffold(
          appBar: AppBar(
              title: const Text("5 noches con alfredo"),
              backgroundColor: Colors.white,
              elevation: 0),
          backgroundColor: const Color(0xFFF8F6FF),
          body: _buildContenido(context));
    }
  }
}

class GifAnimado extends StatefulWidget {
  final String path;
  const GifAnimado({super.key, required this.path});
  @override
  State<GifAnimado> createState() => _GifAnimadoState();
}

class _GifAnimadoState extends State<GifAnimado> {
  ui.Codec? _codec;
  ui.Image? _currentImage;
  bool _running = true;
  @override
  void initState() {
    super.initState();
    _loadGif();
  }

  Future<void> _loadGif() async {
    try {
      final ByteData data = await rootBundle.load(widget.path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      if (!mounted) return;
      _codec = codec;
      _animate();
    } catch (e) {
      debugPrint("Error cargando gif: $e");
    }
  }

  Future<void> _animate() async {
    if (_codec == null) return;
    while (_running && mounted) {
      try {
        final frame = await _codec!.getNextFrame();
        if (!_running || !mounted) break;
        setState(() => _currentImage = frame.image);
        await Future.delayed(frame.duration);
      } catch (_) {
        break;
      }
    }
  }

  @override
  void dispose() {
    _running = false;
    _codec?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_currentImage == null) {
      return const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    return RawImage(image: _currentImage, height: 160, fit: BoxFit.contain);
  }
}
