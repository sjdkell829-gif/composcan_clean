import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

// ============================================================
// COMPOSCAN - APP COMPLETA, LIMPIA
// CompoScan oficial - Tu taller en el bolsillo
// Solo CompoScan: buscar + categorías + dispositivos + detalle + guardados + QR + SQLite
// QUE + COMO + CON QUE
// ============================================================

const kGreen = Color(0xFF16A34A);
const kLightGreen = Color(0xFFDCFCE7);
const kBg = Color(0xFFF8FAFC);
const kSlate = Color(0xFF0F172A);
const kAmber = Color(0xFFF59E0B);
const kRed = Color(0xFFEF4444);
const kGray = Color(0xFFE5E7EB);

void main() => runApp(const CompoScanApp());

class CompoScanApp extends StatelessWidget {
  const CompoScanApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CompoScan',
      theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: kBg,
          fontFamily: 'Inter',
          colorScheme: ColorScheme.fromSeed(seedColor: kGreen)),
      home: const CompoScanHome(),
    );
  }
}

class CompoScanHome extends StatefulWidget {
  const CompoScanHome({super.key});
  @override
  State<CompoScanHome> createState() => _CompoScanHomeState();
}

class _CompoScanHomeState extends State<CompoScanHome> {
  List<dynamic> _devices = [];
  List<dynamic> _categorias = [];
  // EMBEBIDO v3: los 27 van adentro del código, ya no depende de que el pubspec cargue el JSON
  // Si el JSON falla por el 'asset' sin s, igual salen las 12 categorías con sus números
  static const List<Map<String, dynamic>> _devicesEmb = [
    {'id': "fuente", 'name': "Fuente de poder", 'icon': "", 'count': 6},
    {'id': "mother", 'name': "Motherboard", 'icon': "", 'count': 7},
    {'id': "proyectos", 'name': "Proyectos", 'icon': "", 'count': 5},
    {'id': "consola", 'name': "Consola / Videojuegos", 'icon': "", 'count': 3},
    {'id': "audio", 'name': "Audio / Amplificador", 'icon': "", 'count': 3},
    {'id': "tv", 'name': "TV / Monitor", 'icon': "", 'count': 3},
  ];
  static const List<Map<String, dynamic>> _catsEmb = [
    {
      'id': "mosfet",
      'name': "MOSFET",
      'example': "IRFZ44N",
      'device_id': "fuente"
    },
    {'id': "bga", 'name': "BGA", 'example': "BGA48", 'device_id': "mother"},
    {
      'id': "eeprom",
      'name': "EEPROM / BIOS",
      'example': "BIOS 24C02",
      'device_id': "mother"
    },
    {
      'id': "timer",
      'name': "Timer",
      'example': "NE555",
      'device_id': "proyectos"
    },
    {
      'id': "opamp",
      'name': "OpAmp",
      'example': "LM358",
      'device_id': "proyectos"
    },
    {'id': "ic", 'name': "IC", 'example': "SOIC8", 'device_id': "mother"},
    {
      'id': "transistor",
      'name': "Transistor",
      'example': "2N2222",
      'device_id': "proyectos"
    },
    {
      'id': "diodo",
      'name': "Diodo",
      'example': "1N4007",
      'device_id': "fuente"
    },
    {
      'id': "regulador",
      'name': "Regulador",
      'example': "7805",
      'device_id': "fuente"
    },
    {
      'id': "micro",
      'name': "Microcontrolador",
      'example': "ATMEGA328",
      'device_id': "proyectos"
    },
    {
      'id': "audio_ic",
      'name': "Audio IC",
      'example': "LM386",
      'device_id': "audio"
    },
    {
      'id': "tcon",
      'name': "T-CON / TV",
      'example': "T-CON 40",
      'device_id': "tv"
    },
  ];
  static const List<Map<String, dynamic>> _compsEmb = [
    {
      'id': "IRFZ44N",
      'manufacturer': "Infineon",
      'location': "Fuente, cerca del transformador",
      'pinout': "G-D-S",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "mosfet"
    },
    {
      'id': "IRF540N",
      'manufacturer': "Vishay",
      'location': "Fuente, lado motor",
      'pinout': "G-D-S",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "mosfet"
    },
    {
      'id': "IRF3205",
      'manufacturer': "Infineon",
      'location': "Fuente, inversor",
      'pinout': "G-D-S",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "mosfet"
    },
    {
      'id': "MOSFET M",
      'manufacturer': "Genérico",
      'location': "Fuente de poder",
      'pinout': "G-D-S",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "mosfet"
    },
    {
      'id': "1N4007",
      'manufacturer': "Genérico",
      'location': "Fuente, puente rectificador",
      'pinout': "A-K",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "diodo"
    },
    {
      'id': "7805",
      'manufacturer': "TI",
      'location': "Fuente, regulador 5V",
      'pinout': "IN-GND-OUT",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "fuente",
      'category_id': "regulador"
    },
    {
      'id': "BGA48",
      'manufacturer': "Genérico",
      'location': "Motherboard, cerca de GPU",
      'pinout': "Bola 48 pines",
      'temp_solder': "350",
      'temp_desolder': "380",
      'device_id': "mother",
      'category_id': "bga"
    },
    {
      'id': "BGA256",
      'manufacturer': "Genérico",
      'location': "Motherboard, procesador",
      'pinout': "Bola 256 pines",
      'temp_solder': "350",
      'temp_desolder': "380",
      'device_id': "mother",
      'category_id': "bga"
    },
    {
      'id': "BIOS 24C02",
      'manufacturer': "Microchip",
      'location': "Motherboard, cerca de BIOS",
      'pinout': "SOIC-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mother",
      'category_id': "eeprom"
    },
    {
      'id': "25Q64",
      'manufacturer': "Winbond",
      'location': "Motherboard, BIOS SPI",
      'pinout': "SOIC-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mother",
      'category_id': "eeprom"
    },
    {
      'id': "SOIC8",
      'manufacturer': "Genérico",
      'location': "Motherboard, audio / fuente",
      'pinout': "SOIC-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mother",
      'category_id': "ic"
    },
    {
      'id': "AMS1117",
      'manufacturer': "AMS",
      'location': "Motherboard, regulador 3.3V",
      'pinout': "IN-GND-OUT",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mother",
      'category_id': "regulador"
    },
    {
      'id': "ATMEGA328",
      'manufacturer': "Atmel",
      'location': "Proyectos, Arduino",
      'pinout': "DIP-28",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "micro"
    },
    {
      'id': "NE555",
      'manufacturer': "TI",
      'location': "Proyectos, timer",
      'pinout': "DIP-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "timer"
    },
    {
      'id': "LM358",
      'manufacturer': "TI",
      'location': "Proyectos, amplificador",
      'pinout': "DIP-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "opamp"
    },
    {
      'id': "2N2222",
      'manufacturer': "ON",
      'location': "Proyectos, switch",
      'pinout': "E-B-C",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "transistor"
    },
    {
      'id': "BC547",
      'manufacturer': "ON",
      'location': "Proyectos, amplificador",
      'pinout': "C-B-E",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "transistor"
    },
    {
      'id': "1N4148",
      'manufacturer': "Genérico",
      'location': "Proyectos, diodo señal",
      'pinout': "A-K",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "diodo"
    },
    {
      'id': "LM386",
      'manufacturer': "TI",
      'location': "Audio, amplificador pequeño",
      'pinout': "DIP-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "audio",
      'category_id': "audio_ic"
    },
    {
      'id': "TDA2030",
      'manufacturer': "ST",
      'location': "Audio, amplificador potencia",
      'pinout': "TO-220",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "audio",
      'category_id': "audio_ic"
    },
    {
      'id': "PAM8403",
      'manufacturer': "PAM",
      'location': "Audio, amplificador clase D",
      'pinout': "SOP-16",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "audio",
      'category_id': "audio_ic"
    },
    {
      'id': "T-CON 40",
      'manufacturer': "Genérico",
      'location': "TV, tarjeta T-CON",
      'pinout': "Flex 40 pines",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "tv",
      'category_id': "tcon"
    },
    {
      'id': "MOSFET TV",
      'manufacturer': "Genérico",
      'location': "TV, backlight",
      'pinout': "G-D-S",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "tv",
      'category_id': "mosfet"
    },
    {
      'id': "REG TV 1117",
      'manufacturer': "AMS",
      'location': "TV, regulador",
      'pinout': "IN-GND-OUT",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "tv",
      'category_id': "regulador"
    },
    {
      'id': "BGA Consola",
      'manufacturer': "Genérico",
      'location': "Consola, GPU / CPU",
      'pinout': "Bola",
      'temp_solder': "350",
      'temp_desolder': "380",
      'device_id': "consola",
      'category_id': "bga"
    },
    {
      'id': "BIOS Consola",
      'manufacturer': "Genérico",
      'location': "Consola, BIOS",
      'pinout': "SOIC-8",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "consola",
      'category_id': "eeprom"
    },
    {
      'id': "HDMI IC",
      'manufacturer': "Genérico",
      'location': "Consola, salida HDMI",
      'pinout': "QFN",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "consola",
      'category_id': "ic"
    },
  ];
  static const Map<String, Map<String, dynamic>> _guiasEmb = {
    "mosfet": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta C4 4mm",
      "flux": "AMTECH 559",
      "time_sec": 15,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "Kapton alrededor",
      "risk": "Puedes levantar el pad si calientas de más"
    },
    "bga": {
      "tool": "858D + Estación",
      "tip": "Boquilla 10mm",
      "flux": "AMTECH 559",
      "time_sec": 20,
      "airflow": "Media-Alta",
      "wick": "Malla 2mm",
      "precaution": "Precalentar placa + Kapton",
      "risk": "Si no precalientas, se levanta la placa"
    },
    "eeprom": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Pulsera antiestática",
      "risk": "Estática puede matar el chip"
    },
    "timer": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Usa socket si puedes",
      "risk": "No lo soldes directo si puedes usar socket"
    },
    "opamp": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Cuidado con estática",
      "risk": "No puentear patas"
    },
    "ic": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Revisa pinout",
      "risk": "No puentear patas"
    },
    "transistor": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Revisa E-B-C",
      "risk": "Si lo pones al revés no jala"
    },
    "diodo": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Revisa ánodo-cátodo",
      "risk": "Si lo pones al revés no rectifica"
    },
    "regulador": {
      "tool": "Estación 60W",
      "tip": "Punta C4 4mm",
      "flux": "AMTECH 559",
      "time_sec": 12,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "Disipador si lleva",
      "risk": "Se calienta si no tiene disipador"
    },
    "micro": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Pulsera antiestática",
      "risk": "Estática puede matar el micro"
    },
    "audio_ic": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 12,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Revisa disipador",
      "risk": "Se escucha distorsión si queda mal soldado"
    },
    "tcon": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 12,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "Cuidado con el flex",
      "risk": "Flex roto = pantalla sin imagen"
    },
  };
  List<dynamic> _componentes = [];
  Map<String, dynamic> _guias = {};
  bool _cargando = true;

  String _busqueda = '';
  String? _deviceFiltro; // null = Todos
  String? _catFiltro; // null = Todas
  bool _offline = false;
  Set<String> _guardados = {};
  int _tab = 0; // 0=Inicio, 1=Categorías, 2=Guardados, 3=Historial
  List<String> _historial = [];
  final _ctrl = TextEditingController();

  // ---------- PASO 7: Scraping + Gemini ----------
  bool _buscandoOnline = false;
  Map<String, dynamic>? _resultadoOnline;
  String _errorOnline = '';
  // En Chrome web deja http://localhost:3000
  // En celular fisico (Xiaomi) pon la IP de tu compu, ej: http://192.168.1.50:3000
  // Tu compu y tu cel tienen que estar en el mismo WiFi y el backend prendido
  static const String _backendUrl = 'http://localhost:3000';

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  // ---------- SQLite REAL ----------
  Database? _db;
  Future<Database> _abrirDB() async {
    if (kIsWeb) {
      throw Exception('SQLite no existe en web');
    }
    if (_db != null) {
      return _db!;
    }
    final pathDB = p.join(await getDatabasesPath(), 'composcan.db');
    _db = await openDatabase(
      pathDB,
      version: 4,
      onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE componentes(id TEXT PRIMARY KEY, manufacturer TEXT, location TEXT, pinout TEXT, temp_solder TEXT, temp_desolder TEXT, device_id TEXT, category_id TEXT)');
        await db.execute('CREATE TABLE guardados(id TEXT PRIMARY KEY)');
        await db.execute('CREATE TABLE historial(query TEXT PRIMARY KEY)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await db.execute('DROP TABLE IF EXISTS componentes');
        await db.execute('DROP TABLE IF EXISTS guardados');
        await db.execute('DROP TABLE IF EXISTS historial');
        await db.execute(
            'CREATE TABLE componentes(id TEXT PRIMARY KEY, manufacturer TEXT, location TEXT, pinout TEXT, temp_solder TEXT, temp_desolder TEXT, device_id TEXT, category_id TEXT)');
        await db.execute('CREATE TABLE guardados(id TEXT PRIMARY KEY)');
        await db.execute('CREATE TABLE historial(query TEXT PRIMARY KEY)');
      },
    );
    return _db!;
  }

  Future<void> _cargarTodo() async {
    // V3 FIX VER INFO: en web (Chrome) SQLite no existe, si lo intentamos abrir se congela en el debugger.
    // Por eso en web usamos directo lo embebido, sin tocar la DB.
    if (kIsWeb) {
      try {
        final jsonStr =
            await rootBundle.loadString('assets/data/componentes.json');
        final data = json.decode(jsonStr) as Map<String, dynamic>;
        final devsJson = (data['devices'] as List).cast<Map<String, dynamic>>();
        final catsJson =
            (data['categories'] as List).cast<Map<String, dynamic>>();
        final compsJson =
            (data['components'] as List).cast<Map<String, dynamic>>();
        final guiasJson = data['guides'] as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _devices = devsJson.length < 6 ? _devicesEmb : devsJson;
            _categorias = catsJson.length < 12 ? _catsEmb : catsJson;
            _componentes = compsJson.length < 27 ? _compsEmb : compsJson;
            _guias = guiasJson.isEmpty ? _guiasEmb : guiasJson;
            _cargando = false;
          });
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() {
            _devices = _devicesEmb;
            _categorias = _catsEmb;
            _componentes = _compsEmb;
            _guias = _guiasEmb;
            _cargando = false;
          });
        }
        return;
      }
    }
    // v3: primero intenta JSON, pero si falla o viene chiquito, usa lo embebido (27)
    // Así ya no importa si el pubspec tiene 'asset' sin s
    try {
      final db = await _abrirDB();
      List<Map<String, dynamic>> devsJson = [];
      List<Map<String, dynamic>> catsJson = [];
      List<Map<String, dynamic>> compsJson = [];
      Map<String, dynamic> guiasJson = {};
      try {
        final jsonStr =
            await rootBundle.loadString('assets/data/componentes.json');
        final data = json.decode(jsonStr) as Map<String, dynamic>;
        devsJson = (data['devices'] as List).cast<Map<String, dynamic>>();
        catsJson = (data['categories'] as List).cast<Map<String, dynamic>>();
        compsJson = (data['components'] as List).cast<Map<String, dynamic>>();
        guiasJson = data['guides'] as Map<String, dynamic>;
      } catch (_) {
        // JSON no cargó (pubspec mal) -> usar embebido
      }
      // Si el JSON vino vacío o chiquito, usar embebido
      if (compsJson.length < 27) {
        compsJson = _compsEmb.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (catsJson.length < 12) {
        catsJson = _catsEmb.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (devsJson.length < 6) {
        devsJson =
            _devicesEmb.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      if (guiasJson.isEmpty) {
        guiasJson =
            _guiasEmb.map((k, v) => MapEntry(k, Map<String, dynamic>.from(v)));
      }

      final count = Sqflite.firstIntValue(
              await db.rawQuery('SELECT COUNT(*) FROM componentes')) ??
          0;
      // Si la base vieja tiene 1 y lo embebido trae 27, borrar y resembrar
      if (count == 0 || count < compsJson.length) {
        await db.delete('componentes');
        for (final c in compsJson) {
          await db.insert(
              'componentes',
              {
                'id': c['id'],
                'manufacturer': c['manufacturer'],
                'location': c['location'],
                'pinout': c['pinout'],
                'temp_solder': c['temp_solder'],
                'temp_desolder': c['temp_desolder'],
                'device_id': c['device_id'],
                'category_id': c['category_id']
              },
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      final rows = await db.query('componentes');
      final guardRows = await db.query('guardados');
      final histRows = await db.query('historial');
      if (!mounted) {
        return;
      }
      setState(() {
        _devices = devsJson;
        _categorias = catsJson;
        _componentes =
            compsJson; // V4: usamos el JSON completo, no las filas de la DB que solo tienen 8 campos
        _guias = guiasJson;
        _guardados = guardRows.map((e) => e['id'] as String).toSet();
        _historial = histRows.map((e) => e['query'] as String).toList();
        _cargando = false;
      });
    } catch (e) {
      // Último respaldo: embebido directo, sin DB
      if (!mounted) {
        return;
      }
      setState(() {
        _devices = _devicesEmb;
        _categorias = _catsEmb;
        _componentes = _compsEmb;
        _guias = _guiasEmb;
        _cargando = false;
      });
    }
  }

  Future<void> _guardarPrefs() async {
    // V3 FIX: en web no hay SQLite, si lo intentamos se lanza excepción no atrapada y el debugger pausa la app (se congela).
    if (kIsWeb) {
      return;
    }
    try {
      final db = await _abrirDB();
      await db.delete('guardados');
      for (final id in _guardados) {
        await db.insert('guardados', {'id': id},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await db.delete('historial');
      for (final q in _historial) {
        await db.insert('historial', {'query': q},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    } catch (_) {
      // En web o si la DB falla, no hacemos nada, la app sigue con lo de memoria.
    }
  }

  void _agregarHistorial(String q) {
    if (q.isEmpty) return;
    setState(() {
      _historial.remove(q);
      _historial.insert(0, q);
      if (_historial.length > 5) {
        _historial = _historial.sublist(0, 5);
      }
    });
    _guardarPrefs();
  }

  // LIKE %busqueda% - busca en id, fabricante, ubicación
  List<dynamic> get _live5 {
    if (_busqueda.isEmpty || _offline) {
      return [];
    }
    final q = _busqueda.toLowerCase();
    return _componentes
        .where((c) => (c['id'] as String).toLowerCase().contains(q))
        .take(5)
        .toList();
  }

  List<dynamic> get _lista {
    return _componentes.where((c) {
      if (_offline) {
        return _guardados.contains(c['id']);
      }
      final okBus = _busqueda.isEmpty ||
          (c['id'] as String).toLowerCase().contains(_busqueda.toLowerCase()) ||
          (c['manufacturer'] as String)
              .toLowerCase()
              .contains(_busqueda.toLowerCase());
      final okDev = _deviceFiltro == null || c['device_id'] == _deviceFiltro;
      final okCat = _catFiltro == null || c['category_id'] == _catFiltro;
      return okBus && okDev && okCat;
    }).toList();
  }

  int _countCat(String catId) =>
      _componentes.where((c) => c['category_id'] == catId).length;
  int _countDev(String devId) =>
      _componentes.where((c) => c['device_id'] == devId).length;

  Future<void> _guardar(dynamic c) async {
    setState(() => _guardados.add(c['id']));
    try {
      await _guardarPrefs();
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Guardado - Ya queda guardado aunque cierres la app'),
          backgroundColor: kGreen));
    }
  }

  Future<void> _quitarGuardado(dynamic c) async {
    setState(() => _guardados.remove(c['id']));
    try {
      await _guardarPrefs();
    } catch (_) {}
  }

  // ---------- PASO 5: Guardados e Historial de verdad ----------
  // Quitar un solo historial, sin borrar todo
  void _quitarHistorialItem(String q) {
    setState(() {
      _historial.remove(q);
    });
    _guardarPrefs().catchError((_) {});
  }

  // Borrar todo el historial
  void _limpiarHistorial() {
    setState(() {
      _historial = [];
    });
    _guardarPrefs().catchError((_) {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Historial borrado'), backgroundColor: kSlate));
    }
  }

  // Vaciar toda la mochila (guardados)
  void _limpiarGuardados() {
    setState(() {
      _guardados = {};
    });
    _guardarPrefs().catchError((_) {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Mochila vaciada'), backgroundColor: kSlate));
    }
  }

  // Cuando le picas a un historial, vuelve a buscar eso en Inicio
  void _buscarDesdeHistorial(String q) {
    setState(() {
      _busqueda = q;
      _ctrl.text = q;
      _tab = 0;
    });
    _agregarHistorial(q);
  }

  // ---------- PASO 7: Buscar en linea con scraping + Gemini ----------
  Future<void> _buscarOnline() async {
    final q = _busqueda.trim();
    if (q.isEmpty) {
      return;
    }
    setState(() {
      _buscandoOnline = true;
      _errorOnline = '';
      _resultadoOnline = null;
    });
    try {
      final uri = Uri.parse('$_backendUrl/buscar?q=${Uri.encodeComponent(q)}');
      final res = await http.get(uri).timeout(const Duration(seconds: 90));
      if (res.statusCode != 200) {
        throw Exception('Backend respondio ${res.statusCode}');
      }
      final datos = jsonDecode(res.body) as Map<String, dynamic>;
      if (datos['ok'] != true) {
        throw Exception(datos['error'] ?? 'No se pudo buscar en linea');
      }
      final comp = Map<String, dynamic>.from(datos['componente'] as Map);
      // La guia viene dentro del componente, la guardamos tambien en _guias para que Detalle la muestre
      if (comp['guia'] != null) {
        final g = Map<String, dynamic>.from(comp['guia'] as Map);
        _guias[comp['category_id']] = g;
      }
      setState(() {
        _resultadoOnline = comp;
        _buscandoOnline = false;
      });
      _agregarHistorial(q);
    } catch (e) {
      setState(() {
        _buscandoOnline = false;
        _errorOnline =
            'No se pudo buscar en linea. Revisa que el backend este prendido en $_backendUrl y que tengas internet. Error: $e';
      });
    }
  }

  // Guardar un resultado online: lo metemos a _componentes y a guardados, para que quede como fotocopia local
  Future<void> _guardarOnline() async {
    final comp = _resultadoOnline;
    if (comp == null) {
      return;
    }
    // Si ya existe en _componentes, no lo duplicamos
    final yaExiste = _componentes.any((c) => c['id'] == comp['id']);
    if (!yaExiste) {
      setState(() {
        _componentes.add(Map<String, dynamic>.from(comp));
      });
    }
    await _guardar(comp);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Guardado - Ya queda como fotocopia local'),
          backgroundColor: kGreen));
    }
  }

  void _limpiarOnline() {
    setState(() {
      _resultadoOnline = null;
      _errorOnline = '';
      _buscandoOnline = false;
    });
  }

  Future<void> _confirmarVaciarGuardados() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vaciar mochila?'),
        content: const Text(
            'Se van a quitar todos tus guardados. Esto no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kRed),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Si, vaciar',
                  style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (ok == true) {
      _limpiarGuardados();
    }
  }

  Future<void> _confirmarBorrarHistorial() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar historial?'),
        content: const Text('Se van a borrar tus ultimas busquedas.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kSlate),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Si, borrar',
                  style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (ok == true) {
      _limpiarHistorial();
    }
  }

  String _nombreCat(String id) {
    final f = _categorias.where((x) => x['id'] == id);
    if (f.isEmpty) {
      return id;
    }
    return f.first['name'];
  }

  String _nombreDev(String id) {
    final f = _devices.where((x) => x['id'] == id);
    if (f.isEmpty) {
      return id;
    }
    return f.first['name'];
  }

  // ---------- Iconos y abrir info - antes iban dentro del build viejo, ahora van como métodos de la clase ----------
  IconData iconoCat(String id) {
    switch (id) {
      case 'mosfet':
        return Icons.bolt;
      case 'bga':
        return Icons.grid_on;
      case 'eeprom':
        return Icons.memory;
      case 'timer':
        return Icons.timer;
      case 'opamp':
        return Icons.show_chart;
      case 'ic':
        return Icons.developer_board;
      case 'transistor':
        return Icons.electrical_services;
      case 'diodo':
        return Icons.arrow_forward;
      case 'regulador':
        return Icons.tune;
      case 'micro':
        return Icons.smart_toy;
      case 'audio_ic':
        return Icons.speaker;
      case 'tcon':
        return Icons.tv;
      default:
        return Icons.build;
    }
  }

  IconData iconoDev(String id) {
    switch (id) {
      case 'fuente':
        return Icons.power;
      case 'mother':
        return Icons.computer;
      case 'proyectos':
        return Icons.lightbulb;
      case 'consola':
        return Icons.videogame_asset;
      case 'audio':
        return Icons.speaker;
      case 'tv':
        return Icons.tv;
      default:
        return Icons.devices;
    }
  }

  void abrirInfo(dynamic comp) {
    // V3 FIX VER INFO: antes aquí se llamaba a historial -> DB -> excepción en web -> debugger pausa y se congela.
    // Ahora: 1) guardamos el id en memoria sin tocar DB, 2) navegamos de inmediato, 3) la DB se guarda en fondo con catch.
    if (!mounted) {
      return;
    }
    try {
      final guia = _guias[comp['category_id']] ?? {};
      final guardado = _guardados.contains(comp['id']);
      final compCopia = Map<String, dynamic>.from(comp as Map);
      final guiaCopia = Map<String, dynamic>.from(guia);
      // Historial en memoria, sin esperar a la DB
      if ((comp['id'] as String).isNotEmpty) {
        _historial.remove(comp['id']);
        _historial.insert(0, comp['id'] as String);
        if (_historial.length > 5) {
          _historial = _historial.sublist(0, 5);
        }
        setState(() {});
        _guardarPrefs().catchError((_) {});
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetalleCompo(
            comp: compCopia,
            guia: guiaCopia,
            guardado: guardado,
            onGuardar: () => _guardar(comp),
            onQuitar: () => _quitarGuardado(comp),
          ),
        ),
      );
    } catch (_) {
      // Si algo falla, igual intentamos abrir el detalle con lo mínimo para que no se congele.
      try {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DetalleCompo(
              comp: Map<String, dynamic>.from(comp as Map),
              guia: const {},
              guardado: false,
              onGuardar: () {},
              onQuitar: () {},
            ),
          ),
        );
      } catch (_) {}
    }
  }

  // ---------- Tarjeta de componente - limpia, con aire ----------
  Widget _cardComponente(dynamic comp) {
    final guia = _guias[comp['category_id']] ?? {};
    final guardado = _guardados.contains(comp['id']);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kLightGreen,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Icon(
                      iconoCat(comp['category_id']),
                      size: 26,
                      color: kGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comp['id'],
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: kSlate,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${comp['manufacturer']}  •  ${comp['location']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: kLightGreen,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _nombreCat(comp['category_id']),
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: kGreen),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: kBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _nombreDev(comp['device_id']),
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: kSlate),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    guardado ? Icons.bookmark : Icons.bookmark_border,
                    color: guardado ? kGreen : Colors.grey,
                  ),
                  onPressed: () {
                    if (guardado) {
                      _quitarGuardado(comp);
                    } else {
                      _guardar(comp);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.local_fire_department,
                                size: 14, color: kAmber),
                            const SizedBox(width: 4),
                            const Text('SOLDAR',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.grey)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${comp['temp_solder']}°',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: kSlate),
                        ),
                        Text(
                          '${guia['tool'] ?? 'Estación 60W'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Container(
                      width: 1, height: 36, color: const Color(0xFFE5E7EB)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.build, size: 14, color: kGreen),
                            const SizedBox(width: 4),
                            const Text('DESOLDAR',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.grey)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${comp['temp_desolder']}°',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: kSlate),
                        ),
                        Text(
                          'Pinout ${comp['pinout']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.info_outline, size: 18),
                label: const Text('Ver info  •  Soldar / Desoldar',
                    style:
                        TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                onPressed: () => abrirInfo(comp),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _botonBarra(IconData icon, String label, int idx) {
    final sel = _tab == idx;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _tab = idx;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: sel ? kGreen : Colors.grey),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: sel ? FontWeight.w900 : FontWeight.w600,
                color: sel ? kGreen : Colors.grey,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 22,
              height: 3,
              decoration: BoxDecoration(
                color: sel ? kGreen : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator(color: kGreen)));
    }
    final lista = _lista;
    final cats = _categorias;
    final live5 = _live5;
    final guardadosLista =
        _componentes.where((c) => _guardados.contains(c['id'])).toList();
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                  color: kGreen, borderRadius: BorderRadius.circular(11)),
              child: const Center(
                  child: Text('C',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 20))),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CompoScan',
                    style: TextStyle(
                        color: kSlate,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        height: 1)),
                Text('Tu taller en el bolsillo',
                    style: TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 1.2)),
              ],
            ),
          ],
        ),
        actions: [
          GestureDetector(
            onTap: () {
              setState(() {
                _offline = !_offline;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _offline ? const Color(0xFFFEF3C7) : kLightGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(_offline ? Icons.wifi_off : Icons.wifi,
                      size: 14, color: _offline ? Colors.orange : kGreen),
                  const SizedBox(width: 4),
                  Text(_offline ? 'OFFLINE' : 'ONLINE',
                      style: TextStyle(
                          color: _offline ? Colors.orange : kGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 11)),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final res = await Navigator.push<String>(
              context, MaterialPageRoute(builder: (_) => const PantallaQR()));
          if (res != null && res.isNotEmpty) {
            setState(() {
              _busqueda = res;
              _ctrl.text = res;
              _tab = 0;
            });
            _agregarHistorial(res);
          }
        },
        backgroundColor: kSlate,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.qr_code_scanner, size: 26),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        color: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 8,
        child: Row(
          children: [
            _botonBarra(Icons.home, 'Inicio', 0),
            _botonBarra(Icons.grid_view, 'Categorías', 1),
            const SizedBox(width: 56),
            _botonBarra(Icons.bookmark, 'Guardados', 2),
            _botonBarra(Icons.history, 'Historial', 3),
          ],
        ),
      ),
      body: _tab == 1
          ? _paginaCategorias(cats)
          : _tab == 2
              ? _paginaGuardados(guardadosLista)
              : _tab == 3
                  ? _paginaHistorial()
                  : _paginaInicio(lista, cats, live5),
    );
  }

  // ---------- PÁGINA INICIO - con barra verde y buscador sin tapar ----------
  Widget _paginaInicio(
      List<dynamic> lista, List<dynamic> cats, List<dynamic> live5) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [Color(0xFF16A34A), Color(0xFF15803D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(28),
                  bottomRight: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('¿Qué vas a soldar hoy?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1.1)),
                const SizedBox(height: 6),
                Text(
                  '${_componentes.length} componentes  •  ${_categorias.length} categorías  •  ${_devices.length} dispositivos',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 12,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: TextField(
                    controller: _ctrl,
                    onChanged: (v) {
                      setState(() {
                        _busqueda = v;
                        _resultadoOnline = null;
                        _errorOnline = '';
                      });
                    },
                    onSubmitted: (v) {
                      _agregarHistorial(v);
                    },
                    decoration: InputDecoration(
                      hintText: 'Busca IRFZ44N, 7805, NE555...',
                      hintStyle:
                          const TextStyle(color: Colors.grey, fontSize: 14),
                      prefixIcon: const Icon(Icons.search, color: kGreen),
                      suffixIcon: _busqueda.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 20),
                              onPressed: () {
                                _ctrl.clear();
                                setState(() {
                                  _busqueda = '';
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none),
                    ),
                  ),
                ),
                if (live5.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      children: live5.map((c) {
                        return ListTile(
                          dense: true,
                          title: Text(c['id'],
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900, color: kSlate)),
                          subtitle: Text(
                              '${c['manufacturer']} • ${c['location']}',
                              style: const TextStyle(fontSize: 12)),
                          trailing: const Icon(Icons.arrow_forward_ios,
                              size: 14, color: kGreen),
                          onTap: () {
                            _agregarHistorial(c['id']);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DetalleCompo(
                                  comp: Map<String, dynamic>.from(c as Map),
                                  guia: Map<String, dynamic>.from(
                                      _guias[c['category_id']] ?? {}),
                                  guardado: _guardados.contains(c['id']),
                                  onGuardar: () => _guardar(c),
                                  onQuitar: () => _quitarGuardado(c),
                                ),
                              ),
                            );
                          },
                        );
                      }).toList(),
                    ),
                  ),
                if (_offline)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                        color: kAmber, borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            size: 18, color: kSlate),
                        SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                'Sin conexión  •  Solo guardados offline',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: kSlate))),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _chipRapido('MOSFET', Icons.bolt),
                      _chipRapido('BGA', Icons.grid_on),
                      _chipRapido('EEPROM', Icons.memory),
                      _chipRapido('Fuente', Icons.power),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Categorías',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: kSlate)),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _tab = 1;
                    });
                  },
                  child: const Text('Ver todas →',
                      style: TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: cats.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  final sel = _catFiltro == null;
                  return _tarjetaCatHorizontal(
                      'Todas', '${_componentes.length} comp.', Icons.apps, sel,
                      () {
                    setState(() {
                      _catFiltro = null;
                    });
                  });
                }
                final cat = cats[idx - 1];
                final sel = _catFiltro == cat['id'];
                final count = _countCat(cat['id']);
                return _tarjetaCatHorizontal(
                    cat['name'],
                    '$count comp. • ${cat['example'] ?? ''}',
                    iconoCat(cat['id']),
                    sel, () {
                  setState(() {
                    _catFiltro = sel ? null : cat['id'] as String;
                  });
                });
              },
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Dispositivos',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: kSlate)),
                Text('${_devices.length} dispositivos',
                    style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _chipDispositivo(
                    'Todos', null, _componentes.length, Icons.all_inclusive),
                ..._devices.map((d) {
                  return _chipDispositivo(d['name'], d['id'],
                      _countDev(d['id']), iconoDev(d['id']));
                }),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Componentes',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: kSlate)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: kLightGreen,
                      borderRadius: BorderRadius.circular(20)),
                  child: Text('${lista.length} resultados',
                      style: const TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _offline
                  ? 'Guardados offline'
                  : 'Toca un componente para ver QUÉ + CÓMO + CON QUÉ',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          if (_catFiltro != null || _deviceFiltro != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.filter_alt, size: 18, color: kSlate),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Filtro: ${_catFiltro != null ? _nombreCat(_catFiltro!) : ''}${_catFiltro != null && _deviceFiltro != null ? '  •  ' : ''}${_deviceFiltro != null ? _nombreDev(_deviceFiltro!) : ''}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: kSlate),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _catFiltro = null;
                          _deviceFiltro = null;
                        });
                      },
                      child: const Text('Limpiar',
                          style: TextStyle(
                              color: kGreen,
                              fontWeight: FontWeight.w900,
                              fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                if (lista.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE5E7EB))),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off,
                            size: 32, color: Colors.grey),
                        const SizedBox(height: 8),
                        Text(
                            _busqueda.isNotEmpty
                                ? 'No lo tienes local: $_busqueda'
                                : 'No hay nada aquí',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, color: kSlate),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 4),
                        Text(
                            _busqueda.isNotEmpty && !_offline
                                ? 'Buscalo en linea con scraping + Gemini'
                                : 'Quita el filtro para ver todo',
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 12),
                            textAlign: TextAlign.center),
                        if (_busqueda.isNotEmpty && !_offline)
                          const SizedBox(height: 14),
                        if (_busqueda.isNotEmpty && !_offline)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: kGreen,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12))),
                              onPressed: _buscandoOnline ? null : _buscarOnline,
                              icon: _buscandoOnline
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2))
                                  : const Icon(Icons.cloud_download, size: 18),
                              label: Text(_buscandoOnline
                                  ? 'Buscando... puede tardar 1 min, no cierres'
                                  : 'Buscar en linea con IA'),
                            ),
                          ),
                        if (_errorOnline.isNotEmpty) const SizedBox(height: 10),
                        if (_errorOnline.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0xFFFECACA))),
                            child: Text(_errorOnline,
                                style: const TextStyle(
                                    color: Color(0xFF991B1B), fontSize: 12)),
                          ),
                        if (_resultadoOnline != null)
                          const SizedBox(height: 14),
                        if (_resultadoOnline != null)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFBFDBFE))),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                            color: kLightGreen,
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                        child: Center(
                                            child: Text(
                                                (_resultadoOnline!['id']
                                                            as String)
                                                        .isNotEmpty
                                                    ? (_resultadoOnline!['id']
                                                        as String)[0]
                                                    : '?',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    color: kGreen,
                                                    fontSize: 18)))),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(_resultadoOnline!['id'] ?? '',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 15,
                                                  color: kSlate)),
                                          const SizedBox(height: 2),
                                          Text(
                                              '${_resultadoOnline!['manufacturer'] ?? ''} - ${_resultadoOnline!['package'] ?? ''}',
                                              style: const TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 12)),
                                          const SizedBox(height: 2),
                                          Text(
                                              'Soldar ${_resultadoOnline!['temp_solder'] ?? ''} / Desoldar ${_resultadoOnline!['temp_desolder'] ?? ''}',
                                              style: const TextStyle(
                                                  color: kGreen,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(_resultadoOnline!['que_es'] ?? '',
                                    style: const TextStyle(
                                        color: kSlate, fontSize: 13)),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: kGreen,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12))),
                                        onPressed: () {
                                          final comp =
                                              Map<String, dynamic>.from(
                                                  _resultadoOnline!);
                                          final guia =
                                              Map<String, dynamic>.from(
                                                  _guias[comp['category_id']] ??
                                                      {});
                                          Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) => DetalleCompo(
                                                      comp: comp,
                                                      guia: guia,
                                                      guardado: _guardados
                                                          .contains(comp['id']),
                                                      onGuardar: () =>
                                                          _guardarOnline(),
                                                      onQuitar: () =>
                                                          _quitarGuardado(
                                                              comp))));
                                        },
                                        child: const Text('Ver info'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor: kGreen,
                                            side:
                                                const BorderSide(color: kGreen),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12))),
                                        onPressed: _guardarOnline,
                                        child: const Text('Guardar'),
                                      ),
                                    ),
                                  ],
                                ),
                                TextButton(
                                    onPressed: _limpiarOnline,
                                    child:
                                        const Text('Limpiar resultado online')),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ...lista.map((comp) => _cardComponente(comp)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipRapido(String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          setState(() {
            if (label == 'Fuente') {
              _deviceFiltro = 'fuente';
              _catFiltro = null;
            } else {
              _catFiltro = label.toLowerCase();
              _deviceFiltro = null;
            }
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white30)),
          child: Row(
            children: [
              Icon(icon, size: 14, color: Colors.white),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tarjetaCatHorizontal(
      String name, String sub, IconData icon, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 138,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sel ? kGreen : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: sel ? kGreen : const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: sel ? Colors.white24 : kLightGreen,
                  borderRadius: BorderRadius.circular(9)),
              child: Center(
                  child:
                      Icon(icon, size: 18, color: sel ? Colors.white : kGreen)),
            ),
            const Spacer(),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: sel ? Colors.white : kSlate)),
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11, color: sel ? Colors.white70 : Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _chipDispositivo(String name, String? id, int count, IconData icon) {
    final sel = _deviceFiltro == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _deviceFiltro = sel ? null : id;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? kGreen : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: sel ? kGreen : const Color(0xFFE5E7EB)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 15, color: sel ? Colors.white : kSlate),
              const SizedBox(width: 6),
              Text(name,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: sel ? Colors.white : kSlate)),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: sel ? Colors.white : kLightGreen,
                    borderRadius: BorderRadius.circular(20)),
                child: Text('$count',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: sel ? kGreen : kGreen)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paginaCategorias(List<dynamic> cats) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Categorías',
              style: TextStyle(
                  fontWeight: FontWeight.w900, fontSize: 20, color: kSlate)),
          const SizedBox(height: 4),
          const Text('Toca una para filtrar en Inicio',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55),
            itemCount: cats.length,
            itemBuilder: (context, idx) {
              final cat = cats[idx];
              final count = _countCat(cat['id']);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _catFiltro = cat['id'] as String;
                    _deviceFiltro = null;
                    _tab = 0;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2))
                      ]),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                  color: kLightGreen,
                                  borderRadius: BorderRadius.circular(9)),
                              child: Center(
                                  child: Icon(iconoCat(cat['id']),
                                      size: 18, color: kGreen))),
                          Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: kLightGreen,
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text('$count',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: kGreen))),
                        ],
                      ),
                      const Spacer(),
                      Text(cat['name'],
                          style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: kSlate)),
                      const SizedBox(height: 2),
                      Text('Ej: ${cat['example'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _paginaGuardados(List<dynamic> guardadosLista) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                  child: Text('Guardados',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          color: kSlate))),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: kLightGreen,
                      borderRadius: BorderRadius.circular(20)),
                  child: Text('${guardadosLista.length} guardados',
                      style: const TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 12))),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Tu mochila: lo que ya guardaste para usar sin internet',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 14),
          if (guardadosLista.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB))),
              child: Column(
                children: [
                  const Icon(Icons.bookmark_border,
                      size: 32, color: Colors.grey),
                  const SizedBox(height: 8),
                  const Text('Aun no tienes guardados',
                      style: TextStyle(
                          fontWeight: FontWeight.w900, color: kSlate)),
                  const SizedBox(height: 4),
                  const Text(
                      'Toca el marcador en un componente para guardarlo aqui',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      onPressed: () {
                        setState(() {
                          _tab = 0;
                        });
                      },
                      child: const Text('Ir a buscar componentes'),
                    ),
                  ),
                ],
              ),
            ),
          if (guardadosLista.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: kRed,
                        side: const BorderSide(color: kRed),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    onPressed: _confirmarVaciarGuardados,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Vaciar mochila'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: kSlate,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    onPressed: () {
                      setState(() {
                        _tab = 0;
                      });
                    },
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Buscar mas'),
                  ),
                ),
              ],
            ),
          if (guardadosLista.isNotEmpty) const SizedBox(height: 14),
          ...guardadosLista.map((comp) {
            final guardado = _guardados.contains(comp['id']);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              color: kLightGreen,
                              borderRadius: BorderRadius.circular(10)),
                          child: Center(
                              child: Text(
                                  (comp['id'] as String).isNotEmpty
                                      ? (comp['id'] as String)[0]
                                      : '?',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 20,
                                      color: kGreen)))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(comp['id'] ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    color: kSlate)),
                            const SizedBox(height: 2),
                            Text(
                                '${comp['manufacturer'] ?? ''} - ${comp['location'] ?? ''}',
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                            const SizedBox(height: 2),
                            Text(
                                'Soldar ${comp['temp_solder'] ?? ''} / Desoldar ${comp['temp_desolder'] ?? ''}',
                                style: const TextStyle(
                                    color: kGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      IconButton(
                          onPressed: () => _quitarGuardado(comp),
                          icon: const Icon(Icons.bookmark, color: kGreen),
                          tooltip: 'Quitar de guardados'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: kGreen,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          onPressed: () => abrirInfo(comp),
                          child: const Text('Ver info'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: kRed,
                              side: const BorderSide(color: kRed),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          onPressed: () => _quitarGuardado(comp),
                          child: const Text('Quitar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _paginaHistorial() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                  child: Text('Historial',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          color: kSlate))),
              if (_historial.isNotEmpty)
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: kLightGreen,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text('${_historial.length} de 5',
                        style: const TextStyle(
                            color: kGreen,
                            fontWeight: FontWeight.w800,
                            fontSize: 12))),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
              'Tus ultimas busquedas. Picale a una para buscarla otra vez.',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 14),
          if (_historial.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    foregroundColor: kRed,
                    side: const BorderSide(color: kRed),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: _confirmarBorrarHistorial,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Borrar todo el historial'),
              ),
            ),
          if (_historial.isNotEmpty) const SizedBox(height: 14),
          if (_historial.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB))),
              child: const Column(
                children: [
                  Icon(Icons.history, size: 32, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Sin historial todavia',
                      style: TextStyle(
                          fontWeight: FontWeight.w900, color: kSlate)),
                  SizedBox(height: 4),
                  Text('Busca un IRFZ44N y aqui te va a aparecer',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
          ..._historial.map((h) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB))),
              child: Row(
                children: [
                  Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                          color: kLightGreen,
                          borderRadius: BorderRadius.circular(9)),
                      child: const Center(
                          child: Icon(Icons.history, size: 18, color: kGreen))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _buscarDesdeHistorial(h),
                      child: Text(h,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: kSlate)),
                    ),
                  ),
                  IconButton(
                      onPressed: () => _buscarDesdeHistorial(h),
                      icon: const Icon(Icons.search, size: 18, color: kGreen),
                      tooltip: 'Buscar otra vez'),
                  IconButton(
                      onPressed: () => _quitarHistorialItem(h),
                      icon: const Icon(Icons.close, size: 18, color: kRed),
                      tooltip: 'Quitar este'),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class DetalleCompo extends StatelessWidget {
  final dynamic comp;
  final Map<String, dynamic> guia;
  final bool guardado;
  final VoidCallback onGuardar;
  final VoidCallback onQuitar;
  const DetalleCompo(
      {super.key,
      required this.comp,
      required this.guia,
      required this.guardado,
      required this.onGuardar,
      required this.onQuitar});

  Widget _fila(String t, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 110,
            child: Text(t,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.grey))),
        Expanded(child: Text(v, style: const TextStyle(fontSize: 13)))
      ]));

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
            backgroundColor: Colors.white,
            title: Text(comp['id'],
                style: const TextStyle(fontWeight: FontWeight.w900)),
            bottom: const TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: kSlate,
                indicator: BoxDecoration(
                    color: kGreen,
                    borderRadius: BorderRadius.all(Radius.circular(12))),
                tabs: [
                  Tab(text: 'Info'),
                  Tab(text: 'Soldar'),
                  Tab(text: 'Desoldar')
                ])),
        body: Column(children: [
          Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB))),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${comp['manufacturer']} • ${comp['location']}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 6),
                    Text(
                        'Pinout ${comp['pinout']} • ${comp['temp_solder']}° / ${comp['temp_desolder']}°',
                        style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 8),
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: kLightGreen,
                            borderRadius: BorderRadius.circular(12)),
                        child: Text(
                            'Sugerido: ${guia['tool'] ?? 'Estación 60W'}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                color: kGreen)))
                  ])),
          Expanded(
              child: TabBarView(children: [
            SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE5E7EB))),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('QUE es',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(height: 10),
                          _fila('Nombre', comp['id']),
                          _fila('Fabricante', comp['manufacturer']),
                          _fila('Ubicación', comp['location']),
                          _fila('Pinout', comp['pinout']),
                          _fila('Temp soldar', '${comp['temp_solder']}°'),
                          _fila('Temp desoldar', '${comp['temp_desolder']}°')
                        ]))),
            SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE5E7EB))),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('COMO soldarlo',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 15)),
                          const SizedBox(height: 10),
                          _fila('Herramienta', guia['tool'] ?? 'Estación 60W'),
                          _fila('Punta', guia['tip'] ?? 'Punta C4'),
                          _fila('Temp', '${comp['temp_solder']}°'),
                          _fila('Flux', guia['flux'] ?? 'AMTECH 559'),
                          _fila('Tiempo', '${guia['time_sec'] ?? 15} seg')
                        ]))),
            SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: kLightGreen,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kGreen, width: 2)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('CON QUE desoldarlo',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                  color: kGreen)),
                          const SizedBox(height: 10),
                          _fila('Herramienta',
                              guia['tool'] ?? 'Estación 60W + 858D'),
                          _fila('Punta', guia['tip'] ?? 'Punta C4'),
                          _fila('Temp', '${comp['temp_desolder']}°'),
                          _fila('Airflow', guia['airflow'] ?? 'Media'),
                          _fila('Malla', guia['wick'] ?? 'Malla 2mm'),
                          _fila('Precaución', guia['precaution'] ?? 'Kapton'),
                          _fila('Riesgo', guia['risk'] ?? 'Levantar pad'),
                          const SizedBox(height: 8),
                          const Text(
                              'Técnica: Calentar por debajo + malla. No jalar.',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold))
                        ]))),
          ])),
          Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      icon: Icon(guardado ? Icons.check : Icons.download),
                      label: Text(
                          guardado
                              ? '✓ Guardado en offline'
                              : 'Guardar en offline',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      onPressed: () {
                        if (guardado) {
                          onQuitar();
                        } else {
                          onGuardar();
                        }
                        Navigator.pop(context);
                      }))),
        ]),
      ),
    );
  }
}

// ================= QR / CÁMARA =================
class PantallaQR extends StatefulWidget {
  const PantallaQR({super.key});
  @override
  State<PantallaQR> createState() => _PantallaQRState();
}

class _PantallaQRState extends State<PantallaQR> {
  final _scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal, facing: CameraFacing.back);
  bool _ya = false;
  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Escanear QR / Código',
              style: TextStyle(fontWeight: FontWeight.w900))),
      body: Column(children: [
        Expanded(
            child: MobileScanner(
                controller: _scanner,
                onDetect: (cap) {
                  if (_ya) {
                    return;
                  }
                  final code = cap.barcodes.firstOrNull?.rawValue;
                  if (code != null && code.isNotEmpty) {
                    _ya = true;
                    Navigator.pop(context, code);
                  }
                })),
        const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
                'Apunta al código del componente, ej. IRFZ44N\nSi no está en la mochila, va a buscar a la biblioteca y guarda fotocopia',
                textAlign: TextAlign.center)),
      ]),
    );
  }
}
