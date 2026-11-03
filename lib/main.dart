import 'dart:async';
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

  void _onPrueba() {
    final texto = _controller.text.trim();
    if (texto.isEmpty) {
      setState(() => _resultado = "Escribe algo primero");
      return;
    }
    final soloLetras = RegExp(r'^[a-zA-ZáéíóúÁÉÍÓÚñÑ ]+$').hasMatch(texto);
    if (!soloLetras) {
      setState(() => _resultado = "Error: Solo letras - escribiste: $texto");
      return;
    }
    setState(() => _resultado = "Texto válido: $texto");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("composcan_clean"),
        actions: [
          const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Center(child: Text("Tema"))),
          Switch(
              value: _isCupertino,
              onChanged: (v) => setState(() => _isCupertino = v)),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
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
                        color: Colors.blue,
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
                    Stack(
                      alignment: Alignment.center,
                      children: [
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
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                          labelText: "Solo letras",
                          hintText: "Escribe algo",
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                            onPressed: _onPrueba, child: const Text("Prueba"))),
                    const SizedBox(height: 12),
                    if (_resultado.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _resultado.startsWith("Error")
                              ? Colors.red.shade100
                              : Colors.green.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: _resultado.startsWith("Error")
                                  ? Colors.red
                                  : Colors.green),
                        ),
                        child: Text(_resultado,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: _resultado.startsWith("Error")
                                    ? Colors.red.shade800
                                    : Colors.green.shade800),
                            textAlign: TextAlign.center),
                      ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FnafPage())),
                        child: const Text("Ir a 5 noches con alfredo")),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FnafPage extends StatelessWidget {
  const FnafPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("5 noches con alfredo")),
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text("FNAF Easter Egg",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          Image.asset('asset/images/papu.png', height: 120),
          const SizedBox(height: 20),
          ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Regresar")),
        ]),
      ),
    );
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
