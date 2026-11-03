import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'composcan_clean',
      theme: ThemeData(useMaterial3: true),
      home: const MiPagina(),
    );
  }
}

class MiPagina extends StatefulWidget {
  const MiPagina({super.key});
  @override
  State<MiPagina> createState() => _MiPaginaState();
}

class _MiPaginaState extends State<MiPagina>
    with SingleTickerProviderStateMixin {
  bool _isCupertino = false;
  final _controller = TextEditingController();
  String _resultado = "";
  late AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController =
        AnimationController(vsync: this, duration: const Duration(seconds: 8))
          ..repeat();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _mostrarAlerta({required String titulo, required String mensaje}) {
    if (_isCupertino) {
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text(titulo),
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
          title: Text(titulo),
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
          titulo: _isCupertino ? "Campo vacío" : "¡Oye! Campo vacío",
          mensaje: "Tienes que escribir algo antes de darle a Prueba.");
      return;
    }
    final soloLetras = RegExp(r'^[a-zA-ZáéíóúÁÉÍÓÚñÑ ]+$').hasMatch(texto);
    if (!soloLetras) {
      setState(() => _resultado = "Error: Solo letras - escribiste: $texto");
      _mostrarAlerta(
          titulo: "Error",
          mensaje: "Solo se permiten letras. Escribiste: $texto");
      return;
    }
    setState(() => _resultado = "Texto válido: $texto");
    _mostrarAlerta(
        titulo: _isCupertino ? "¡Listo!" : "Texto con éxito",
        mensaje: "Se guardó correctamente: $texto");
  }

  @override
  Widget build(BuildContext context) {
    if (_isCupertino) {
      return CupertinoTheme(
        data: const CupertinoThemeData(
            brightness: Brightness.dark,
            primaryColor: CupertinoColors.systemBlue),
        child: CupertinoPageScaffold(
          backgroundColor: CupertinoColors.black,
          navigationBar: CupertinoNavigationBar(
            middle: const Text("composcan_clean"),
            backgroundColor:
                CupertinoColors.systemGrey6.darkHighContrastElevatedColor,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text("Oscuro", style: TextStyle(fontSize: 12)),
              const SizedBox(width: 6),
              CupertinoSwitch(
                  value: _isCupertino,
                  onChanged: (v) => setState(() => _isCupertino = v)),
            ]),
          ),
          child: _contenido(isCupertino: true),
        ),
      );
    } else {
      return Theme(
        data: ThemeData.light(useMaterial3: true),
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text("composcan_clean"),
            actions: [
              const Center(child: Text("Claro")),
              Switch(
                  value: _isCupertino,
                  onChanged: (v) => setState(() => _isCupertino = v)),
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
              opacity: 0.07,
              child: Text("COMPOSCAN",
                  style: TextStyle(
                      fontSize: 80,
                      fontWeight: FontWeight.w900,
                      color: isCupertino ? Colors.white : Colors.blue,
                      letterSpacing: 5)),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Stack(alignment: Alignment.center, children: [
                    const GifAnimado(path: 'asset/images/freddy.gif'),
                    Container(
                      color: Colors.black54,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: const Text("Texto enfrente del GIF",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ),
                  ]),
                  const SizedBox(height: 20),
                  isCupertino
                      ? CupertinoTextField(
                          controller: _controller,
                          placeholder: "Solo letras",
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: CupertinoColors.systemGrey6.darkColor,
                              borderRadius: BorderRadius.circular(8)),
                        )
                      : TextField(
                          controller: _controller,
                          decoration: const InputDecoration(
                              labelText: "Solo letras",
                              hintText: "Escribe algo",
                              border: OutlineInputBorder()),
                        ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: isCupertino
                        ? CupertinoButton.filled(
                            onPressed: _onPrueba, child: const Text("Prueba"))
                        : ElevatedButton(
                            onPressed: _onPrueba, child: const Text("Prueba")),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: isCupertino
                        ? CupertinoButton(
                            color: CupertinoColors.systemPurple,
                            onPressed: () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                    builder: (_) =>
                                        FnafPage(isCupertino: isCupertino))),
                            child: const Text("Ir a 5 noches con alfredo"),
                          )
                        : ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple,
                                foregroundColor: Colors.white),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        FnafPage(isCupertino: isCupertino))),
                            child: const Text("Ir a 5 noches con alfredo"),
                          ),
                  ),
                  const SizedBox(height: 30),
                  if (_resultado.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _resultado.startsWith("Error") ||
                                _resultado.startsWith("Escribe")
                            ? Colors.red.shade100
                            : Colors.green.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: _resultado.startsWith("Error") ||
                                    _resultado.startsWith("Escribe")
                                ? Colors.red
                                : Colors.green),
                      ),
                      child: Text(_resultado,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _resultado.startsWith("Error") ||
                                      _resultado.startsWith("Escribe")
                                  ? Colors.red.shade800
                                  : Colors.green.shade800),
                          textAlign: TextAlign.center),
                    ),
                  const SizedBox(height: 80),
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

  // Solo coro corto permitido
  static const String letraPreview = '''
It's been so long,
Since I last have seen my son
''';

  Widget _buildContenido(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 10),
            const Text("FNAF Easter Egg",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Image.asset('asset/images/papu.png', height: 120),
            const SizedBox(height: 25),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isCupertino
                    ? CupertinoColors.systemGrey6.darkColor
                    : Colors.purple.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: isCupertino
                        ? CupertinoColors.systemPurple
                        : Colors.deepPurple),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                          isCupertino
                              ? CupertinoIcons.music_note_2
                              : Icons.music_note,
                          color: isCupertino
                              ? CupertinoColors.systemPurple
                              : Colors.deepPurple),
                      const SizedBox(width: 8),
                      const Text("It's Been So Long - Letra",
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text(letraPreview,
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            const SizedBox(height: 25),
            isCupertino
                ? CupertinoButton.filled(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Regresar"))
                : ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Regresar")),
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
          backgroundColor: CupertinoColors.black,
          navigationBar: const CupertinoNavigationBar(
              middle: Text("5 noches con alfredo")),
          child: _buildContenido(context),
        ),
      );
    } else {
      return Scaffold(
        appBar: AppBar(title: const Text("5 noches con alfredo")),
        body: _buildContenido(context),
      );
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
          height: 150, child: Center(child: CircularProgressIndicator()));
    }
    return RawImage(image: _currentImage, height: 150, fit: BoxFit.contain);
  }
}
