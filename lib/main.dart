// === COMPOSCAN V41 CORREGIDO - SIN DUPLICADOS - SI VES ESTO EN lib/main.dart, YA PEGASTE EL NUEVO ===
// V41 = V40 + quitar botón WiFi + aviso Sin Internet + guardar equipo/pieza + config (tema, letra) + copiar
// FIX del error de tu foto: _guardarPrefs, _confirmarVaciarGuardados y _confirmarBorrarHistorial YA existían en V40, en este archivo hay UNA sola de cada una, con lo de V41 metido adentro, no duplicadas.
// NO pegues este archivo encima del viejo sin borrar todo antes: en VS Code selecciona todo (Ctrl+A) y luego pega, si no te salen 596 errores por duplicado.
// Busca V40 con Ctrl+F en lib/main.dart. Si no aparece, NO lo pegaste, solo lo abriste en otra pestaña.
// En este archivo la clase de QR se llama _PantallaQRState CON guion bajo. Si en tu archivo dice PantallaQRState SIN guion, es el viejo.

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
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
const kGreenDark = Color(
    0xFF15803D); // Verde mas oscuro, solo para AppBar y boton Guardar, se ve mas pro sin cambiar el verde
const kLightGreen = Color(0xFFDCFCE7);
const kBg = Color(
    0xFFEEF2F7); // Antes F8FAFC, muy blanco lavado. Ahora EEF2F7, gris-azulado suavecito, las tarjetas blancas resaltan mas
const kSlate = Color(0xFF0F172A);
const kAmber = Color(
    0xFFF59E0B); // Solo para banner Sin conexion y avisos, no para botones principales
const kRed = Color(0xFFEF4444); // Solo para riesgo
const kGray = Color(0xFFE5E7EB);
const kBorder = Color(
    0xFFE2E8F0); // Borde suave, antes usabas negro 3px que se veia tosco. Ahora gris clarito
const kTextSec =
    Color(0xFF64748B); // Texto secundario, gris pizarra, para subtitulos
const kCard = Colors.white;

ValueNotifier<ThemeMode> temaNotifier = ValueNotifier(ThemeMode.light);

void main() => runApp(const CompoScanApp());

class CompoScanApp extends StatelessWidget {
  const CompoScanApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: temaNotifier,
      builder: (context, tema, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'CompoScan',
          theme: ThemeData(
              useMaterial3: true,
              scaffoldBackgroundColor: kBg,
              fontFamily: 'Inter',
              colorScheme: ColorScheme.fromSeed(seedColor: kGreen)),
          darkTheme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
              scaffoldBackgroundColor: Color(0xFF0F172A),
              fontFamily: 'Inter',
              colorScheme: ColorScheme.fromSeed(
                  seedColor: kGreen, brightness: Brightness.dark)),
          themeMode: tema,
          home: const CompoScanHome(),
        );
      },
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
    {'id': "mando", 'name': "Controles / Mandos", 'icon': "", 'count': 12},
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
    {
      'id': "stick",
      'name': "Stick / Joystick",
      'example': "Stick PS5",
      'device_id': "mando"
    },
    {
      'id': "boton",
      'name': "Botones / D-Pad",
      'example': "ABXY Xbox",
      'device_id': "mando"
    },
    {
      'id': "gatillo",
      'name': "Gatillos / Triggers",
      'example': "L2 DualSense",
      'device_id': "mando"
    },
    {
      'id': "bateria_mando",
      'name': "Bateria Mando",
      'example': "1560mAh PS5",
      'device_id': "mando"
    },
    {
      'id': "motor",
      'name': "Motor Vibracion",
      'example': "Motor DualSense",
      'device_id': "mando"
    },
    {
      'id': "placa_mando",
      'name': "Placa Mando / PCB",
      'example': "JDM-055",
      'device_id': "mando"
    },
    {
      'id': "puerto_mando",
      'name': "Puerto / Flex Mando",
      'example': "USB-C DualSense",
      'device_id': "mando"
    },
    {
      'id': "potenciometro",
      'name': "Potenciometro",
      'example': "10k B10K",
      'device_id': "mando"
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
    {
      'id': "Stick PS5 DualSense",
      'manufacturer': "ALPS RKJXV",
      'location': "Mando PS5, lado izquierdo y derecho",
      'pinout': "VCC-GND-X-Y",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "stick"
    },
    {
      'id': "Stick Xbox Series",
      'manufacturer': "ALPS / Gulikit",
      'location': "Mando Xbox Series X/S, stick izquierdo y derecho",
      'pinout': "VCC-GND-X-Y",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "stick"
    },
    {
      'id': "Stick Joy-Con",
      'manufacturer': "Nintendo / ALPS",
      'location': "Joy-Con izquierdo y derecho, drift famoso",
      'pinout': "VCC-GND-X-Y",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "stick"
    },
    {
      'id': "Stick Hall Effect",
      'manufacturer': "Gulikit / Hall",
      'location': "Reemplazo sin drift para PS5 y Xbox",
      'pinout': "VCC-GND-X-Y",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "stick"
    },
    {
      'id': "Botones ABXY Xbox",
      'manufacturer': "Microsoft",
      'location': "Mando Xbox, botones A B X Y, goma conductiva",
      'pinout': "2 pines por boton",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "boton"
    },
    {
      'id': "D-Pad PS5 DualSense",
      'manufacturer': "Sony",
      'location': "Mando PS5, cruceta, goma + membrana",
      'pinout': "Membrana 4 contactos",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "boton"
    },
    {
      'id': "Gatillo L2 R2 DualSense",
      'manufacturer': "Sony",
      'location': "Mando PS5, gatillos adaptativos L2 R2",
      'pinout': "Potenciometro + motor",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "gatillo"
    },
    {
      'id': "Gatillo LT RT Xbox",
      'manufacturer': "Microsoft",
      'location': "Mando Xbox, gatillos LT RT + bumper LB RB",
      'pinout': "Potenciometro + switch",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "gatillo"
    },
    {
      'id': "Bateria DualSense 1560mAh",
      'manufacturer': "Sony LIP1708",
      'location': "Mando PS5, bateria Li-ion 1560mAh 3.7V",
      'pinout': "+ - NTC",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "bateria_mando"
    },
    {
      'id': "Bateria DualShock4 1000mAh",
      'manufacturer': "Sony LIP1522",
      'location': "Mando PS4, bateria Li-ion 1000mAh",
      'pinout': "+ - NTC",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "bateria_mando"
    },
    {
      'id': "Motor Vibracion DualSense",
      'manufacturer': "Sony",
      'location': "Mando PS5, motor haptico izquierdo y derecho",
      'pinout': "+ -",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "motor"
    },
    {
      'id': "Placa DualSense JDM-055",
      'manufacturer': "Sony",
      'location': "Mando PS5, placa principal JDM-055 / JDM-040",
      'pinout': "USB-C + Flex",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "placa_mando"
    },
    {
      'id': "Puerto USB-C DualSense",
      'manufacturer': "Sony / Generico",
      'location': "Mando PS5, puerto de carga USB-C",
      'pinout': "USB-C 12 pines",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "mando",
      'category_id': "puerto_mando"
    },
    {
      'id': "Flex DualSense",
      'manufacturer': "Sony",
      'location': "Mando PS5, flex que une placa con botones y gatillos",
      'pinout': "Flex 14 pines",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "puerto_mando"
    },
    {
      'id': "Potenciometro 10k B10K",
      'manufacturer': "Generico B10K",
      'location': "Proyectos y mandos, control de volumen y posicion",
      'pinout': "1-2-3 VCC-GND-Senal",
      'temp_solder': "300",
      'temp_desolder': "350",
      'device_id': "proyectos",
      'category_id': "potenciometro"
    },
    {
      'id': "Potenciometro Stick PS5",
      'manufacturer': "ALPS RKJXV",
      'location': "Mando PS5, adentro del stick, mide X y Y",
      'pinout': "VCC-GND-X-Y Potenciometro",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "potenciometro"
    },
    {
      'id': "Potenciometro Gatillo Xbox",
      'manufacturer': "Microsoft / ALPS",
      'location': "Mando Xbox, adentro del gatillo LT RT, mide cuanto aprietas",
      'pinout': "VCC-GND-Senal Potenciometro",
      'temp_solder': "300",
      'temp_desolder': "320",
      'device_id': "mando",
      'category_id': "potenciometro"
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
    "stick": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta fina + boquilla 8mm",
      "flux": "AMTECH 559",
      "time_sec": 12,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "No calientes el plastico del stick, se derrite",
      "risk": "Si lo dejas mucho se levanta el pad y ya no jala el drift"
    },
    "boton": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 8,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Limpia la goma conductiva con alcohol",
      "risk": "Boton se queda pegado si la goma esta sucia"
    },
    "gatillo": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "Calibra el potenciometro despues de cambiarlo",
      "risk": "Gatillo queda loco si no calibras"
    },
    "bateria_mando": {
      "tool": "Estación 60W",
      "tip": "Punta C4 4mm",
      "flux": "AMTECH 559",
      "time_sec": 8,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "No pinches la bateria, se infla",
      "risk": "Bateria inflada = tirala, no la soldes"
    },
    "motor": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 8,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Fijalo bien, si queda flojo vibra raro",
      "risk": "Motor flojo suena feo"
    },
    "placa_mando": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 12,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "Pulsera antiestatica, la placa es delicada",
      "risk": "Estatica mata la placa JDM"
    },
    "puerto_mando": {
      "tool": "Estación 60W + 858D",
      "tip": "Punta fina + boquilla 8mm",
      "flux": "AMTECH 559",
      "time_sec": 10,
      "airflow": "Media",
      "wick": "Malla 2mm",
      "precaution": "El USB-C tiene muchos pines juntos",
      "risk": "Si puenteas pines no carga"
    },
    "potenciometro": {
      "tool": "Estación 60W",
      "tip": "Punta fina",
      "flux": "AMTECH 559",
      "time_sec": 8,
      "airflow": "Baja",
      "wick": "Malla 2mm",
      "precaution": "Mide con multimetro antes y despues, debe dar 10k",
      "risk": "Si lo calientas mucho se descalibra y el stick queda con drift"
    },
  };
  List<dynamic> _componentes = [];
  Map<String, dynamic> _guias = {};
  bool _cargando = true;

  String _busqueda = '';
  String? _deviceFiltro; // null = Todos
  String? _catFiltro; // null = Todas
  bool _offline = false;
  // V41: sin botón WiFi, solo aviso cuando no hay internet
  bool _sinInternet = false;
  ThemeMode _tema = ThemeMode.light;
  double _escalaFuente = 1.0;
  bool _mostrarPotencias = true;
  bool _soloSoldables = false;
  List<Map<String, dynamic>> _guardadosDetalle = [];
  Set<String> _guardados = {};
  int _tab = 0; // 0=Inicio, 1=Categorías, 2=Guardados, 3=Historial
  List<String> _historial = [];
  final _ctrl = TextEditingController();

  // ---------- PASO 7: Scraping + Gemini ----------
  bool _buscandoOnline = false;
  Map<String, dynamic>? _resultadoOnline;
  List<dynamic> _listaOnline =
      []; // V11: cuando buscas "control", te salen 8 en linea, no solo 1
  String _errorOnline = '';
  // V9: Sugerencias como Google generadas por IA + mensajes para cosas desconocidas
  List<String> _sugerenciasIA = [];
  // V13 Anti-loop / Anti-spam: no dejar que picarle muchas veces truene la app
  DateTime? _ultimoTapSug;
  DateTime? _ultimoBuscar;
  // V41: _yaBuscando se quitó porque no se usaba y salía warning amarillo en Problems
  // V15 Anti-error al guardar: si le picas 2 veces rapido, solo guarda 1 vez
  bool _guardando = false;
  // V15: Convierte cualquier cosa a texto seguro, si viene null regresa ''
  String _txt(dynamic v, [String def = '']) => (v == null ? def : v.toString());
  bool _cargandoSug = false;
  String _ultimaSugQ = '';
  // En Chrome web deja http://localhost:3000
  // En celular fisico (Xiaomi) pon la IP de tu compu, ej: http://192.168.1.50:3000
  // Tu compu y tu cel tienen que estar en el mismo WiFi y el backend prendido
  // PARA CELULAR: localhost NO jala en el cel, porque localhost en el cel es el mismo cel, no tu compu
  // Cambia 192.168.1.XX por TU IP, la que sale con ipconfig en tu compu
  // Ejemplo: si tu ipconfig dice 192.168.1.50, pon http://192.168.1.50:3000
  // En Chrome puedes dejar localhost, en celular TIENES que poner IP
  // V31: La IP YA NO es fija en codigo. Se guarda en el cel y la cambias desde la app.
  // Si tu router te cambia la IP (lo mas comun: de 192.168.1.2 a 192.168.1.5), ya no tienes que editar codigo ni recompilar.
  // Solo le picas al engrane arriba o al boton "Cambiar IP" que sale en el error rojo.
  String _backendUrl = 'https://composcan-backend.onrender.com';
  final _ctrlIp = TextEditingController();
  bool _probandoIp = false;
  String get _base => _backendUrl.trim().replaceAll(' ', '');
  Future<void> _cargarIpGuardada() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final guardada = prefs.getString('backend_url');
      if (guardada != null && guardada.trim().isNotEmpty) {
        if (mounted)
          setState(() {
            _backendUrl = guardada.trim().replaceAll(' ', '');
          });
      }
    } catch (_) {}
  }

  Future<void> _guardarIp(String nueva) async {
    var limpia = nueva.trim().replaceAll(' ', '');
    if (limpia.isEmpty) return;
    if (!limpia.startsWith('http')) limpia = 'https://' + limpia;
    // V41: Si es Render, NO le agregues :3000
    if (limpia.contains('onrender.com') || limpia.contains('render.com')) {
    } else if (!limpia.contains(':3000')) {
      if (RegExp(r'^https?://[0-9.]+$').hasMatch(limpia))
        limpia = limpia + ':3000';
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('backend_url', limpia);
    } catch (_) {}
    if (mounted)
      setState(() {
        _backendUrl = limpia;
        _errorOnline = '';
      });
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('IP guardada: ' + limpia + ' - Ya puedes buscar otra vez'),
          backgroundColor: kGreen));
  }

  Future<void> _mostrarDialogoIp() async {
    _ctrlIp.text =
        _backendUrl.replaceAll('http://', '').replaceAll(':3000', '');
    final res = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text('IP del backend'),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'En tu compu: Win+R > cmd > ipconfig > copia la IPv4 TAL CUAL. Si dice 192.168.100.5, pon 192.168.100.5, NO pongas 192.168.1.2. La que sale en tu foto (1.2) es la vieja.',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    SizedBox(height: 10),
                    TextField(
                        controller: _ctrlIp,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            hintText: '192.168.1.5',
                            labelText: 'IP de tu compu',
                            border: OutlineInputBorder())),
                    SizedBox(height: 8),
                    Text('Actual: $_base',
                        style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text('Cancelar')),
                ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: kGreen),
                    onPressed: () => Navigator.pop(ctx, _ctrlIp.text),
                    child: Text('Guardar IP',
                        style: TextStyle(color: Colors.white))),
              ],
            ));
    if (res != null && res.trim().isNotEmpty) await _guardarIp(res);
  }

  // V32: Busca sola en TODAS las redes comunes de Mexico, no solo 1.x y 0.x. Tu foto dice que no lo encontro en 1.x ni 0.x, asi que tu red puede ser 100.x (Totalplay), 18.x, 43.x (hotspot), 10.0.0.x, etc. Prueba en tandas de 20 para que no tarde 5 min.
  Future<void> _autoBuscarIp() async {
    if (_probandoIp) return;
    setState(() {
      _probandoIp = true;
      _errorOnline =
          'Buscando tu compu en 8 redes (1.x, 0.x, 100.x, 18.x, 43.x, 10.0.0.x, 68.x, 15.x)... son como 200 IPs, tarda 40 seg, no te salgas.';
    });
    final redes = [
      '192.168.1',
      '192.168.0',
      '192.168.100',
      '192.168.18',
      '192.168.43',
      '10.0.0',
      '192.168.68',
      '192.168.15'
    ];
    final candidatos = <String>[];
    for (final red in redes) {
      for (var i = 1; i <= 30; i++) {
        final cand = 'http://' + red + '.' + i.toString() + ':3000';
        if (cand != _base) candidatos.add(cand);
      }
    }
    // Probar de 20 en 20 en paralelo, con 1.2 seg cada una
    for (var inicio = 0; inicio < candidatos.length; inicio += 20) {
      final fin =
          (inicio + 20 < candidatos.length) ? inicio + 20 : candidatos.length;
      final lote = candidatos.sublist(inicio, fin);
      if (mounted)
        setState(() {
          _errorOnline = 'Buscando... ' +
              (inicio + 1).toString() +
              ' de ' +
              candidatos.length.toString() +
              ' IPs probadas. Si tu compu esta en 100.x o 18.x, sale aqui.';
        });
      final resultados = await Future.wait(lote.map((cand) async {
        try {
          final res = await http
              .get(Uri.parse(cand + '/ping'))
              .timeout(const Duration(milliseconds: 1200));
          if (res.statusCode == 200) return cand;
        } catch (_) {}
        return '';
      }));
      final encontrado =
          resultados.firstWhere((c) => c.isNotEmpty, orElse: () => '');
      if (encontrado.isNotEmpty) {
        await _guardarIp(encontrado);
        if (mounted)
          setState(() {
            _probandoIp = false;
            _errorOnline = '';
          });
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Encontre tu backend en ' +
                  encontrado +
                  ' - Ya quedo guardada'),
              backgroundColor: kGreen));
        if (_busqueda.trim().isNotEmpty) _buscarOnline();
        return;
      }
    }
    if (mounted)
      setState(() {
        _probandoIp = false;
        _errorOnline =
            'No lo encontre en ninguna red (1.x, 0.x, 100.x, 18.x, 43.x, 10.0.0.x, 68.x, 15.x). Eso ya NO es la IP, es que el cel NO ve a tu compu. Haz esta prueba de 1 min: 1) En Chrome de tu COMPU pon http://localhost:3000/ping - si ahi NO sale ok:true, tu backend esta apagado o en otro puerto. 2) En Chrome de tu COMPU pon http://TU-IP-DE-IPCONFIG:3000/ping - si localhost si jala pero esta NO jala, es el FIREWALL, haz el paso del Firewall abajo. 3) En Chrome de tu CEL pon http://TU-IP-DE-IPCONFIG:3000/ping - si en la compu si jala pero en el cel NO, es que estan en WiFi diferente o tu router tiene AISLAMIENTO. No es la app, es la red.';
      });
  }

  // V32: Probar la IP que escribiste ANTES de guardarla, para que no guardes una IP que tampoco jala
  Future<bool> _probarIpAntesDeGuardar(String ip) async {
    try {
      final res = await http
          .get(Uri.parse(ip + '/ping'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _cargarIpGuardada();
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
      version: 5,
      onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE componentes(id TEXT PRIMARY KEY, manufacturer TEXT, location TEXT, pinout TEXT, temp_solder TEXT, temp_desolder TEXT, device_id TEXT, category_id TEXT, package TEXT, que_es TEXT, que_hace TEXT)');
        await db.execute('CREATE TABLE guardados(id TEXT PRIMARY KEY)');
        await db.execute('CREATE TABLE historial(query TEXT PRIMARY KEY)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // V15: No hagas DROP, eso borraba todo lo guardado al subir de version
        // Solo agrega las columnas que faltan
        try {
          await db.execute('ALTER TABLE componentes ADD COLUMN package TEXT');
        } catch (_) {}
        try {
          await db.execute('ALTER TABLE componentes ADD COLUMN que_es TEXT');
        } catch (_) {}
        try {
          await db.execute('ALTER TABLE componentes ADD COLUMN que_hace TEXT');
        } catch (_) {}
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
      // V15: Carga tambien los componentes guardados en DB (los de en linea), no solo los del JSON
      // Si no, los de en linea se pierden al cerrar la app
      final rows = await db.query('componentes');
      // Si la DB ya tiene mas que el JSON (porque guardaste de en linea), usa los de DB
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
    if (kIsWeb) return;
    // V15: Usa transaction para que no se bloquee si le picas 2 veces rapido
    // Antes hacia delete + insert en loop sin transaction y salia "database is locked"
    final db = await _abrirDB();
    await db.transaction((txn) async {
      await txn.delete('guardados');
      for (final id in _guardados) {
        await txn.insert('guardados', {'id': id},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      // V15: Guarda tambien el componente completo en componentes, si no al cerrar la app se pierde el de en linea
      // Antes solo guardaba el id, por eso Guardados salia vacio al reabrir
      for (final c in _componentes) {
        final cn = _normalizarComp(c);
        await txn.insert(
            'componentes',
            {
              'id': cn['id'],
              'manufacturer': cn['manufacturer'],
              'location': cn['location'],
              'pinout': cn['pinout'],
              'temp_solder': cn['temp_solder'],
              'temp_desolder': cn['temp_desolder'],
              'device_id': cn['device_id'],
              'category_id': cn['category_id'],
              'package': cn['package'],
              'que_es': cn['que_es'],
              'que_hace': cn['que_hace'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.delete('historial');
      for (final q in _historial) {
        await txn.insert('historial', {'query': q},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    // V41: ADEMAS guarda el detalle equipo/pieza + tema + letra, sin borrar lo de arriba. Esta es la UNICA _guardarPrefs, no hay otra.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('guardados_detalle', jsonEncode(_guardadosDetalle));
      await prefs.setString('tema', _tema.toString());
      await prefs.setDouble('escala', _escalaFuente);
    } catch (_) {}
  }

  void _agregarHistorial(String q) {
    final qq = q.trim();
    if (qq.isEmpty || qq.length > 80) return;
    // V13: Si es una sugerencia gigante ya limpia, guarda la base, no la bola
    final aGuardar = qq.length > 60 ? _limpiarBase(qq) : qq;
    setState(() {
      _historial.remove(aGuardar);
      _historial.insert(0, aGuardar);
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
        .where((c) {
          final id = _txt(c['id']).toLowerCase();
          final fab = _txt(c['manufacturer']).toLowerCase();
          final loc = _txt(c['location']).toLowerCase();
          final pin = _txt(c['pinout']).toLowerCase();
          final cat = _txt(c['category_id']).toLowerCase();
          return id.contains(q) ||
              fab.contains(q) ||
              loc.contains(q) ||
              pin.contains(q) ||
              cat.contains(q);
        })
        .take(10)
        .toList();
  }

  List<dynamic> get _lista {
    return _componentes.where((c) {
      if (_offline) {
        return _guardados.contains(c['id']);
      }
      // V12: Si buscas "que es potenciometro", busca por "potenciometro", no por toda la frase
      // Quitamos palabras de pregunta: que es, como, para que, que, como cambiar, etc.
      var qBus = _busqueda.toLowerCase().trim();
      qBus = qBus
          .replaceAll('que es', '')
          .replaceAll('qué es', '')
          .replaceAll('como cambiar', '')
          .replaceAll('como probar', '')
          .replaceAll('como arreglar', '')
          .replaceAll('para que sirve', '')
          .replaceAll('como', '')
          .replaceAll('que', '')
          .trim();
      if (qBus.isEmpty) qBus = _busqueda.toLowerCase();
      final okBus = _busqueda.isEmpty ||
          _txt(c['id']).toLowerCase().contains(qBus) ||
          _txt(c['manufacturer']).toLowerCase().contains(qBus) ||
          _txt(c['location']).toLowerCase().contains(qBus) ||
          _txt(c['pinout']).toLowerCase().contains(qBus) ||
          _txt(c['category_id']).toLowerCase().contains(qBus) ||
          // Tambien busca por palabra suelta: si buscas "control game sir", que encuentre "control"
          qBus.split(' ').any(
              (w) => w.length >= 3 && _txt(c['id']).toLowerCase().contains(w));
      final okDev =
          _deviceFiltro == null || _txt(c['device_id']) == _deviceFiltro;
      final okCat = _catFiltro == null || _txt(c['category_id']) == _catFiltro;
      return okBus && okDev && okCat;
    }).toList();
  }

  int _countCat(String catId) =>
      _componentes.where((c) => c['category_id'] == catId).length;
  int _countDev(String devId) =>
      _componentes.where((c) => c['device_id'] == devId).length;

  // V15: Normaliza un componente de en linea para que nunca traiga null
  // Si Gemini regresa manufacturer null, lo ponemos "Desconocido", si pinout null, "", etc.
  // Asi nunca truena con "type 'Null' is not a subtype of type 'String'" cuando lo muestras en lista
  // V26: Convierte internos que vienen como texto "Compresor hermetico" a cajita, si no Detalle truena con String is not subtype of Map
  List<Map<String, dynamic>> _normalizarInternos(dynamic lista) {
    if (lista is! List) return [];
    return lista.map<Map<String, dynamic>>((it) {
      if (it is String) {
        final nombre = it.trim();
        final noSuelda = RegExp(
                r'bateria|compresor|boton|membrana|relay|termostato|motor|ventilador',
                caseSensitive: false)
            .hasMatch(nombre);
        return {
          'nombre': nombre,
          'que_es': 'Componente de adentro de este equipo',
          'temp_solder': noSuelda ? 'N/A' : '310',
          'temp_desolder': noSuelda ? 'N/A' : '340',
          'tool':
              noSuelda ? 'Destornillador + multimetro' : 'Estacion 60W + malla',
          'porque_falla': 'Falla tipica',
          'consejo': noSuelda
              ? 'Este no se suelda directo, se cambia o se limpia.'
              : 'Calienta la pata y el pad a la vez.'
        };
      }
      if (it is Map) {
        final mm = Map<String, dynamic>.from(it);
        return {
          'nombre': mm['nombre'] ?? mm['id'] ?? 'Componente',
          'que_es':
              mm['que_es'] ?? mm['descripcion'] ?? 'Componente de adentro',
          'temp_solder': (mm['temp_solder'] ?? 'N/A').toString(),
          'temp_desolder': (mm['temp_desolder'] ?? 'N/A').toString(),
          'tool': mm['tool'] ?? 'Estacion 60W',
          'porque_falla': mm['porque_falla'] ?? mm['falla'] ?? 'Falla tipica',
          'consejo': mm['consejo'] ?? ''
        };
      }
      return {
        'nombre': it.toString(),
        'que_es': 'Componente de adentro',
        'temp_solder': 'N/A',
        'temp_desolder': 'N/A',
        'tool': 'Destornillador',
        'porque_falla': '',
        'consejo': ''
      };
    }).toList();
  }

  Map<String, dynamic> _normalizarComp(dynamic c) {
    // V26: Si la lista trae un string, no truene, conviertelo a cajita
    if (c is String) {
      return {
        'id': c,
        'manufacturer': 'Info',
        'location': '',
        'pinout': '',
        'package': '',
        'temp_solder': 'N/A',
        'temp_desolder': 'N/A',
        'device_id': 'fuente',
        'category_id': 'stick',
        'que_es': c,
        'que_hace': '',
        'tipo': 'componente',
        'componentes_internos': [],
        'guia': null
      };
    }
    final m = Map<String, dynamic>.from(c as Map);
    // V17: Detecta si es equipo o componente
    // Si Gemini ya dijo tipo: dispositivo, lo respetamos. Si no, lo inferimos por nombre
    String tipo = _txt(m['tipo'], '').toLowerCase();
    if (tipo.isEmpty) {
      tipo =
          _esDispositivoPorNombre(_txt(m['id'])) ? 'dispositivo' : 'componente';
    }
    // Si es dispositivo, NO le pongas 300/350 como si fuera un componente, pon N/A
    final esDisp = tipo == 'dispositivo' || tipo == 'equipo';
    return {
      'id': _txt(m['id'], 'Sin nombre').trim().isEmpty
          ? 'Sin nombre'
          : _txt(m['id'], 'Sin nombre').trim(),
      'manufacturer': _txt(m['manufacturer'], 'Desconocido'),
      'location': _txt(m['location'], ''),
      'pinout': esDisp
          ? 'N/A - Es un equipo, no un componente'
          : _txt(m['pinout'], ''),
      'package': _txt(m['package'], ''),
      'temp_solder': esDisp ? 'N/A' : _txt(m['temp_solder'], '300'),
      'temp_desolder': esDisp ? 'N/A' : _txt(m['temp_desolder'], '350'),
      'device_id': _txt(m['device_id'], 'fuente').isEmpty
          ? 'fuente'
          : _txt(m['device_id'], 'fuente'),
      'category_id': _txt(m['category_id'], 'stick').isEmpty
          ? 'stick'
          : _txt(m['category_id'], 'stick'),
      'que_es': _txt(m['que_es'], ''),
      'que_hace': _txt(m['que_hace'], ''),
      'tipo': esDisp ? 'dispositivo' : 'componente',
      'componentes_internos': (m['componentes_internos'] is List &&
              (m['componentes_internos'] as List).isNotEmpty)
          ? _normalizarInternos(m['componentes_internos'])
          : _componentesInternosPorNombre(_txt(m['id'])),
      'guia': m['guia'],
    };
  }

  // V17: Por nombre, ¿es equipo o componente?
  bool _esDispositivoPorNombre(String id) {
    final s = id.toLowerCase();
    // Componentes reales que SI se sueldan: si dice transistor, capacitor, etc, es componente aunque diga control
    if (s.contains('transistor') ||
        s.contains('capacitor') ||
        s.contains('resistencia') ||
        s.contains('potenciometro') ||
        s.contains('diodo') ||
        s.contains('mosfet') ||
        s.contains('bd139') ||
        s.contains('irfz') ||
        s.contains('stick') && s.contains('potenciometro')) return false;
    if (s.contains('gamesir') ||
        s.contains('game sir') ||
        s.contains('control') ||
        s.contains('mando') ||
        s.contains('tele') ||
        s.contains('tv ') ||
        s == 'tv' ||
        s.contains('television') ||
        s.contains('refrigerador') ||
        s.contains('refri') ||
        s.contains('lavadora') ||
        s.contains('microondas') ||
        s.contains('xbox') ||
        s.contains('playstation') ||
        s.contains('nintendo') ||
        s.contains('switch') ||
        s.contains('laptop') ||
        s.contains('celular') ||
        s.contains('tablet') ||
        s.contains('bocina') ||
        s.contains('consola') ||
        s.contains('ps4') ||
        s.contains('ps5')) return true;
    // Si es una sola palabra de equipo sin codigo electronico, es equipo
    if (s.trim().split(' ').length <= 2 &&
        (s.contains('game') || s.contains('sir'))) return true;
    return false;
  }

  // V17: Lista de componentes internos por equipo, para cuando Gemini no la manda
  List<Map<String, dynamic>> _componentesInternosPorNombre(String id) {
    final s = id.toLowerCase();
    if (s.contains('gamesir') ||
        s.contains('game sir') ||
        s.contains('control') ||
        s.contains('mando')) {
      return [
        {
          'nombre': 'Stick / Joystick',
          'que_es':
              'Potenciometro que detecta movimiento, es lo que mas falla por drift',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Drift, se mueve solo'
        },
        {
          'nombre': 'Botones / Membrana',
          'que_es':
              'Botones de goma + contactos, no se sueldan, se limpian o cambian',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador chico + alcohol',
          'porque_falla': 'No responde, se queda pegado'
        },
        {
          'nombre': 'Bateria Li-ion',
          'que_es':
              'Bateria recargable, se cambia, no se suelda directo, lleva conector',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + conector',
          'porque_falla': 'No carga, se infla'
        },
        {
          'nombre': 'Placa PCB principal',
          'que_es': 'Placa donde van soldados todos los componentes',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W + flux',
          'porque_falla': 'Pads levantados'
        },
        {
          'nombre': 'Puerto USB-C',
          'que_es': 'Donde entra carga y datos, se desuelda con aire caliente',
          'temp_solder': '320',
          'temp_desolder': '350',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No carga, cable flojo'
        },
        {
          'nombre': 'Motor de vibracion',
          'que_es': 'Motorcito que vibra, lleva 2 cables soldados',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Cautin 60W',
          'porque_falla': 'No vibra'
        },
      ];
    }
    if (s.contains('tele') || s == 'tv' || s.contains('television')) {
      return [
        {
          'nombre': 'Fuente de poder',
          'que_es':
              'Convierte 110V a 12V/24V, lleva capacitores y MOSFET que mas fallan',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se apaga sola'
        },
        {
          'nombre': 'Main Board',
          'que_es': 'Placa principal con procesador, HDMI, etc',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W',
          'porque_falla': 'Sin imagen, sin HDMI'
        },
        {
          'nombre': 'T-Con',
          'que_es': 'Controla el panel, imagen con rayas',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W',
          'porque_falla': 'Rayas, imagen doble'
        },
        {
          'nombre': 'Backlight / LEDs',
          'que_es': 'Tiras LED que iluminan la pantalla',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W',
          'porque_falla': 'Se escucha pero no se ve'
        },
        {
          'nombre': 'Capacitores de fuente',
          'que_es': 'Capacitores inflados son la falla #1 de teles',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Cautin 60W + extractor',
          'porque_falla': 'Inflados, no prende'
        },
      ];
    }
    if (s.contains('refrigerador') || s.contains('refri')) {
      return [
        {
          'nombre': 'Compresor',
          'que_es': 'Motor que comprime gas, no se suelda, se cambia',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Llave + multimetro',
          'porque_falla': 'No enfria, hace clic'
        },
        {
          'nombre': 'Relay PTC + Overload',
          'que_es': 'Arranca el compresor, es lo que mas falla y se cambia',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Desarmador + multimetro',
          'porque_falla': 'Hace clic y no arranca'
        },
        {
          'nombre': 'Termostato',
          'que_es': 'Detecta temperatura y prende/apaga',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Cautin 60W',
          'porque_falla': 'No enfria o congela todo'
        },
        {
          'nombre': 'Ventilador evaporador',
          'que_es': 'Mueve aire frio, lleva motor con cables',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Cautin 60W',
          'porque_falla': 'No enfria abajo'
        },
        {
          'nombre': 'Tarjeta de control',
          'que_es': 'Placa que controla todo, lleva relevadores',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W',
          'porque_falla': 'No prende display'
        },
      ];
    }
    return [];
  }

  Future<void> _guardar(dynamic c) async {
    // V15: Si c es null o id vacio, no guardes, muestra error en vez de tronar
    if (c == null) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No se pudo guardar: componente vacio'),
            backgroundColor: kRed));
      return;
    }
    final comp = _normalizarComp(c);
    final id = comp['id'] as String;
    if (id.isEmpty || id == 'Sin nombre') {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No se pudo guardar: sin nombre'),
            backgroundColor: kRed));
      return;
    }
    // V15: Si ya esta guardado, no lo guardes otra vez, evita duplicado y DB locked
    if (_guardados.contains(id)) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Ya estaba guardado'), backgroundColor: kAmber));
      }
      return;
    }
    // V15: Si ya esta guardando, espera, no lances otro guardado encimado
    if (_guardando) return;
    _guardando = true;
    try {
      if (mounted)
        setState(() {
          _guardados.add(id);
        });
      // Si el componente no esta en _componentes (viene de en linea), metelo ya normalizado
      final yaEnLista = _componentes.any((e) => _txt(e['id']) == id);
      if (!yaEnLista) {
        if (mounted)
          setState(() {
            _componentes.add(comp);
          });
      }
      await _guardarPrefs();
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Guardado - Ya queda guardado aunque cierres la app'),
            backgroundColor: kGreen));
      }
    } catch (e) {
      // V15: Si falla, quita el id de memoria para que no quede a medias y muestra error, no truena
      if (mounted)
        setState(() {
          _guardados.remove(id);
        });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No se pudo guardar: $e'), backgroundColor: kRed));
    } finally {
      _guardando = false;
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Historial borrado'), backgroundColor: kSlate));
    }
  }

  // Vaciar toda la mochila (guardados)
  void _limpiarGuardados() {
    setState(() {
      _guardados = {};
      _guardadosDetalle = []; // V41: también vacía el detalle equipo/pieza
    });
    _guardarPrefs().catchError((_) {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mochila vaciada'), backgroundColor: kSlate));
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
    if (q.isEmpty) return;
    // V13 Anti-spam: si le picas 10 veces seguidas al boton, solo hace 1 busqueda
    // Antes cada picada lanzaba un http.get y se encimaban y tronaba
    if (_buscandoOnline) return;
    final ahora = DateTime.now();
    if (_ultimoBuscar != null &&
        ahora.difference(_ultimoBuscar!).inMilliseconds < 1000) return;
    _ultimoBuscar = ahora;
    setState(() {
      _buscandoOnline = true;
      _errorOnline = '';
      _resultadoOnline = null;
    });
    try {
      final uri = Uri.parse('$_base/buscar?q=${Uri.encodeComponent(q)}');
      final res = await http.get(uri).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw Exception('Backend respondio ${res.statusCode}');
      }
      final datos = jsonDecode(res.body) as Map<String, dynamic>;
      if (datos['ok'] != true) {
        throw Exception(datos['error'] ?? 'No se pudo buscar en linea');
      }
      final comp = Map<String, dynamic>.from(datos['componente'] as Map);
      // V14: La lista ya viene DENTRO de /buscar, no hay que hacer segunda peticion
      // Antes si /buscar_lista fallaba te quedabas con 1 solo, ahora siempre vienen 10 juntos
      var lista = (datos['lista'] as List?) ?? [];
      // Si por algo viene vacia (backend viejo), pide /buscar_lista como respaldo
      if (lista.isEmpty) {
        try {
          final uriLista =
              Uri.parse('$_base/buscar_lista?q=${Uri.encodeComponent(q)}');
          final resLista =
              await http.get(uriLista).timeout(const Duration(seconds: 30));
          if (resLista.statusCode == 200) {
            final datosLista =
                jsonDecode(resLista.body) as Map<String, dynamic>;
            lista = (datosLista['lista'] as List?) ?? [];
          }
        } catch (_) {}
      }
      // Si aun asi viene vacia, genera respaldo local con lo que tienes en mochila que coincida
      if (lista.isEmpty) {
        final ql = q.toLowerCase();
        final baseL = _limpiarBase(q);
        lista = _componentes
            .where((c) =>
                _txt(c['id']).toLowerCase().contains(baseL) ||
                _txt(c['id']).toLowerCase().contains(ql))
            .take(10)
            .toList();
      }
      // V21: Quitar los numeros falsos 1,2,3... Generico-Plastico que inventaba el backend viejo
      lista = (lista as List).where((c) {
        final m = c is Map ? Map<String, dynamic>.from(c) : <String, dynamic>{};
        final id = (m['id'] ?? '').toString().trim();
        final man = (m['manufacturer'] ?? '').toString();
        final loc = (m['location'] ?? '').toString();
        final que = (m['que_es'] ?? '').toString();
        // Si es solo un numero 1,2,3... y dice Generico-Plastico / Resultado relacionado, es falso
        if (RegExp(r'^[0-9]+$').hasMatch(id) &&
            man.contains('Generico') &&
            (loc.contains('Plastico') || que.contains('Resultado relacionado')))
          return false;
        if (que.contains('Resultado relacionado con la busqueda generica'))
          return false;
        if (m['tipo'] == 'no_encontrado' || m['tipo'] == 'info_general')
          return false;
        return true;
      }).toList();
      // V21: Si el componente principal es no_encontrado / info_general, no muestres "Mas resultados"
      final tipoPrincipal = (comp['tipo'] ?? '').toString().toLowerCase();
      if (tipoPrincipal == 'no_encontrado' || tipoPrincipal == 'info_general')
        lista = [];
      // V26: Normaliza cada item de la lista para que CS-006 / Compresor hermetico no truene en Detalle
      lista = lista.map((c) => _normalizarComp(c)).toList();
      if (mounted)
        setState(() {
          _listaOnline = lista;
        });
      // La guia viene dentro del componente, la guardamos tambien en _guias para que Detalle la muestre
      if (comp['guia'] != null) {
        final g = Map<String, dynamic>.from(comp['guia'] as Map);
        _guias[comp['category_id']] = g;
      }
      setState(() {
        _resultadoOnline = comp;
        _buscandoOnline = false;
        _sinInternet = false;
      });
      _agregarHistorial(q);
    } catch (e) {
      setState(() {
        _buscandoOnline = false;
        _sinInternet = true;
        _errorOnline =
            'No se pudo buscar en linea. Revisa que el backend este prendido en $_base y que tengas internet. Error: $e';
      });
    }
  }

  // V9: Cargar sugerencias de IA para lo que escribes, como Google
  // Si escribes "control", te sugiere "Control de Xbox", "Control remoto", etc.
  // Si escribes algo raro como "asdasd", te sugiere cosas cercanas y te dice que no parece componente
  Future<void> _cargarSugerencias(String q) async {
    final qq = q.trim();
    if (qq.length < 2 || qq == _ultimaSugQ) return;
    // V13: Si ya estas cargando, no lances otra, evita que se encimen 10 peticiones
    if (_cargandoSug) return;
    _ultimaSugQ = qq;
    setState(() {
      _cargandoSug = true;
    });
    try {
      final uri = Uri.parse('$_base/sugerencias?q=${Uri.encodeComponent(qq)}');
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final datos = jsonDecode(res.body) as Map<String, dynamic>;
        final list = (datos['sugerencias'] as List?)?.cast<String>() ?? [];
        // V13: Limpia lo que viene de backend: quita duplicados y corta textos gigantes
        final limpias = list
            .map((e) {
              var s = e.trim();
              if (s.length > 80) s = _limpiarBase(s);
              return s;
            })
            .toSet()
            .toList();
        if (mounted)
          setState(() {
            _sugerenciasIA = limpias;
            _cargandoSug = false;
          });
        return;
      }
    } catch (_) {}
    // V13 Fallback con base limpia, sin bola: siempre genera desde la base, no desde la sugerencia
    if (mounted) {
      final base = _limpiarBase(qq);
      final esPregunta = qq.toLowerCase().contains('como') ||
          qq.toLowerCase().contains('que es');
      List<String> fb = [];
      if (esPregunta) {
        fb = [
          base,
          base + ' paso a paso',
          base + ' con multimetro',
          base + ' sin desoldar',
          'Que necesito para ' + base
        ];
      } else {
        fb = [
          base + ' que es',
          'Como cambiar ' + base,
          'Como probar ' + base,
          base + ' datasheet',
          'Como arreglar ' + base
        ];
      }
      // Quita duplicados y corta a 80 letras para que no salga el texto gigante de tu foto
      fb = fb
          .map((e) => e.length > 80 ? e.substring(0, 80) : e)
          .toSet()
          .toList();
      setState(() {
        _sugerenciasIA = fb;
        _cargandoSug = false;
      });
    }
  }

  // V13: Limpia la base para que las sugerencias no se hagan bola
  // Si le picas a "Que necesito para pola datasheet...", la base es "pola datasheet"
  // Si no limpias, la siguiente es "Que necesito para Que necesito para pola..." y se va a infinito
  // Tambien quita "con multimetro con multimetro" repetido y corta a 60 letras
  String _limpiarBase(String q) {
    var s = q.toLowerCase().trim();
    // Quita prefijos de pregunta, una y otra vez hasta que ya no quede ninguno
    const prefijos = [
      'que necesito para',
      'que necesito',
      'como cambiar',
      'como probar',
      'como arreglar',
      'como quitar',
      'para que sirve',
      'que es',
      'qué es',
      'como',
      'que'
    ];
    var cambio = true;
    while (cambio) {
      cambio = false;
      for (final pre in prefijos) {
        if (s.startsWith(pre + ' ')) {
          s = s.substring(pre.length).trim();
          cambio = true;
        }
        if (s.startsWith(pre)) {
          s = s.substring(pre.length).trim();
          cambio = true;
        }
      }
    }
    // Quita "con multimetro con multimetro" repetido -> deja solo 1
    while (s.contains('con multimetro con multimetro'))
      s = s.replaceAll('con multimetro con multimetro', 'con multimetro');
    while (s.contains('sin desoldar sin desoldar'))
      s = s.replaceAll('sin desoldar sin desoldar', 'sin desoldar');
    while (s.contains('paso a paso paso a paso'))
      s = s.replaceAll('paso a paso paso a paso', 'paso a paso');
    // Quita sufijos repetidos
    const sufijos = [
      ' paso a paso',
      ' con multimetro',
      ' sin desoldar',
      ' datasheet',
      ' pinout',
      ' que es',
      ' herramientas',
      ' video',
      ' errores comunes',
      ' precio',
      ' donde va',
      ' como soldar'
    ];
    for (final suf in sufijos) {
      while (s.endsWith(suf)) s = s.substring(0, s.length - suf.length).trim();
    }
    if (s.length > 60) s = s.substring(0, 60).trim();
    if (s.isEmpty) s = q.trim().toLowerCase();
    return s;
  }

  // V9: Mensaje bonito cuando pones algo que nada que ver
  String _mensajeDesconocido(String q) {
    final ql = q.toLowerCase().trim();
    if (ql.isEmpty) return '';
    // Cosas que nada que ver: puras letras repetidas, sin vocales, muy corto raro, etc.
    final sinVocales = !RegExp(r'[aeiou]').hasMatch(ql);
    final repetido = RegExp(r'(.)\1{3,}').hasMatch(ql);
    final esBasura = ql.length >= 8 && sinVocales ||
        repetido ||
        ql == 'asdasd' ||
        ql == 'asdf' ||
        ql == 'xxxx' ||
        ql == 'papu' ||
        ql == 'fnaf';
    if (esBasura)
      return 'Esto de "$q" no parece un componente ni una pregunta de taller. ¿Quisiste decir algo de abajo?';
    if (ql.length < 20 &&
        !RegExp(r'[0-9]').hasMatch(ql) &&
        ql.split(' ').length <= 2)
      return 'No encontre "$q" en tu mochila. Puede que sea un componente nuevo, buscalo en Google + IA abajo.';
    return 'No encontre "$q" en tu mochila. Buscalo en Google + IA o prueba con una sugerencia.';
  }

  // Guardar un resultado online  // Guardar un resultado online: lo metemos a _componentes y a guardados, para que quede como fotocopia local
  Future<void> _guardarOnline() async {
    final comp = _resultadoOnline;
    if (comp == null) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No hay nada en linea para guardar'),
            backgroundColor: kRed));
      return;
    }
    // V15: _guardar ya hace todo: normaliza, mete a _componentes, guarda en DB y muestra 1 solo SnackBar
    // Antes aqui habia 2 SnackBars: uno en _guardar y otro aqui, por eso salian 2 mensajes
    await _guardar(comp);
  }

  // V15: Guardar un componente de la lista de 10 en linea (antes usaba _resultadoOnline y guardaba el equivocado)
  Future<void> _guardarOnlineItem(dynamic item) async {
    if (item == null) return;
    // Guarda este item, no _resultadoOnline
    await _guardar(item);
  }

  void _limpiarOnline() {
    setState(() {
      _resultadoOnline = null;
      _listaOnline = [];
      _errorOnline = '';
      _buscandoOnline = false;
    });
  }

  Future<void> _confirmarVaciarGuardados() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Vaciar mochila?'),
        content: Text(
            'Se van a quitar todos tus guardados. Esto no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kRed),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Si, vaciar', style: TextStyle(color: Colors.white))),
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
        title: Text('Borrar historial?'),
        content: Text('Se van a borrar tus ultimas busquedas.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kSlate),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Si, borrar', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (ok == true) {
      _limpiarHistorial();
    }
  }

  // ---------- V41: NUEVO, nombres que NO existían en V40, por eso NO duplican ----------
  Future<void> _guardarEquipoCompleto(dynamic equipo) async {
    String id = (equipo['id'] ?? 'Equipo').toString();
    String clave = 'EQUIPO:$id';
    if (_guardados.contains(clave)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ya estaba guardado: $id')));
      return;
    }
    setState(() {
      _guardados.add(clave);
      _guardadosDetalle.add({
        "tipo": "equipo",
        "id": id,
        "datos": equipo,
        "perteneceA": null,
        "perteneceANombre": null
      });
    });
    await _guardarPrefs();
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Equipo guardado con sus componentes: $id')));
  }

  Future<void> _guardarPiezaSuelta(dynamic pieza, dynamic equipoPadre) async {
    String idPieza = (pieza['nombre'] ?? pieza['id'] ?? 'Pieza').toString();
    String idEquipo = (equipoPadre['id'] ?? 'Equipo').toString();
    String clave = 'PIEZA:$idPieza@$idEquipo';
    if (_guardados.contains(clave)) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ya estaba guardado: $idPieza')));
      return;
    }
    setState(() {
      _guardados.add(clave);
      _guardadosDetalle.add({
        "tipo": "componente",
        "id": clave,
        "datos": pieza,
        "perteneceA": idEquipo,
        "perteneceANombre": idEquipo
      });
    });
    await _guardarPrefs();
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Guardado: $idPieza (de $idEquipo)')));
  }

  void _abrirConfig() {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => PantallaConfig(
                  tema: _tema,
                  escala: _escalaFuente,
                  mostrarPotencias: _mostrarPotencias,
                  soloSoldables: _soloSoldables,
                  ipActual: _backendUrl,
                  onTema: (t) {
                    setState(() => _tema = t);
                    temaNotifier.value = t;
                  },
                  onEscala: (e) => setState(() => _escalaFuente = e),
                  onPotencias: (v) => setState(() => _mostrarPotencias = v),
                  onSoloSoldables: (v) => setState(() => _soloSoldables = v),
                  onIp: (nueva) => _guardarIp(nueva),
                  onVaciarGuardados: _confirmarVaciarGuardados,
                  onVaciarHistorial: _confirmarBorrarHistorial,
                  onRestablecer: () {
                    setState(() {
                      _tema = ThemeMode.light;
                      _escalaFuente = 1.0;
                      _mostrarPotencias = true;
                      _soloSoldables = false;
                    });
                    temaNotifier.value = ThemeMode.light;
                  },
                )));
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
      case 'stick':
        return Icons.gamepad;
      case 'boton':
        return Icons.circle;
      case 'gatillo':
        return Icons.touch_app;
      case 'bateria_mando':
        return Icons.battery_charging_full;
      case 'motor':
        return Icons.vibration;
      case 'placa_mando':
        return Icons.developer_board;
      case 'puerto_mando':
        return Icons.usb;
      case 'potenciometro':
        return Icons.tune;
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
      case 'mando':
        return Icons.gamepad;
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
        border: Border.all(color: kBorder),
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
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        comp['id'],
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: kSlate,
                          height: 1.1,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        '${comp['manufacturer']}  •  ${comp['location']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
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
                              style: TextStyle(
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
                              style: TextStyle(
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
            SizedBox(height: 14),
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
                            Icon(Icons.local_fire_department,
                                size: 14, color: kAmber),
                            SizedBox(width: 4),
                            Text('SOLDAR',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.grey)),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          '${comp['temp_solder']}°',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: kSlate),
                        ),
                        Text(
                          '${guia['tool'] ?? 'Estación 60W'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Container(
                      width: 1, height: 36, color: const Color(0xFFE5E7EB)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.build, size: 14, color: kGreen),
                            SizedBox(width: 4),
                            Text('DESOLDAR',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.grey)),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          '${comp['temp_desolder']}°',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: kSlate),
                        ),
                        Text(
                          'Pinout ${comp['pinout']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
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
                icon: Icon(Icons.info_outline, size: 18),
                label: Text('Ver info  •  Soldar / Desoldar',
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
            SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: sel ? FontWeight.w900 : FontWeight.w600,
                color: sel ? kGreen : Colors.grey,
              ),
            ),
            SizedBox(height: 3),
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
      return Scaffold(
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: kBorder)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.asset(
                  'assets/images/logo_composcan.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => Center(
                      child: Text('C',
                          style: TextStyle(
                              color: kGreen,
                              fontWeight: FontWeight.w900,
                              fontSize: 20))),
                ),
              ),
            ),
            SizedBox(width: 10),
            Column(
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
          IconButton(
              tooltip: 'Configuración',
              icon: Icon(Icons.settings, size: 20, color: kSlate),
              onPressed: _abrirConfig),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final res = await Navigator.push<String>(
              context, MaterialPageRoute(builder: (_) => const PantallaQR()));
          if (res != null && res.isNotEmpty) {
            final limpio = limpiarQR(res);
            if (limpio.isEmpty || limpio.length < 2) {
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        'Se leyó cortado, enfoca de nuevo dentro del cuadro')));
              return;
            }
            setState(() {
              _busqueda = limpio;
              _ctrl.text = limpio;
              _tab = 0;
            });
            _agregarHistorial(limpio);
          }
        },
        backgroundColor: kSlate,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: Icon(Icons.qr_code_scanner, size: 26),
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
            SizedBox(width: 56),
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
          if (_sinInternet)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kAmber)),
              child: Row(children: [
                Icon(Icons.wifi_off, size: 18, color: Colors.orange),
                SizedBox(width: 8),
                Expanded(
                    child: Text(
                        'Sin internet. Estoy usando tu biblioteca local (mochila).',
                        style: TextStyle(
                            fontSize: 13 * _escalaFuente,
                            fontWeight: FontWeight.w600)))
              ]),
            ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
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
                Text('¿Qué vas a soldar hoy?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        height: 1.1)),
                SizedBox(height: 6),
                Text(
                  '${_componentes.length} componentes  •  ${_categorias.length} categorías  •  ${_devices.length} dispositivos',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 14),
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
                    textInputAction: TextInputAction.search,
                    onChanged: (v) {
                      setState(() {
                        _busqueda = v;
                        _resultadoOnline = null;
                        _listaOnline = [];
                        _errorOnline = '';
                      });
                      if (v.trim().length >= 2)
                        _cargarSugerencias(v);
                      else
                        setState(() {
                          _sugerenciasIA = [];
                        });
                    },
                    // V10: Con Enter o con Buscar del teclado del celular, busca automatico en linea
                    // Ya no tienes que picarle al boton "Buscar en Google + IA", el Enter lo hace solo
                    // Si ya lo tienes local, te muestra lo local. Si no lo tienes, busca en linea solo.
                    onSubmitted: (v) {
                      _agregarHistorial(v);
                      final q = v.trim();
                      if (q.isEmpty) return;
                      final tieneLocal = _componentes.any((c) =>
                          _txt(c['id'])
                              .toLowerCase()
                              .contains(q.toLowerCase()) ||
                          _txt(c['manufacturer'])
                              .toLowerCase()
                              .contains(q.toLowerCase()) ||
                          _txt(c['location'])
                              .toLowerCase()
                              .contains(q.toLowerCase()) ||
                          _txt(c['pinout'])
                              .toLowerCase()
                              .contains(q.toLowerCase()));
                      if (!tieneLocal && !_buscandoOnline) {
                        _buscarOnline();
                      }
                    },
                    decoration: InputDecoration(
                      hintText:
                          'Busca como Google: BD139, potenciometro, como cambiar stick...',
                      hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                      prefixIcon: Icon(Icons.search, color: kGreen),
                      suffixIcon: _busqueda.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, size: 20),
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
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, color: kSlate)),
                          subtitle: Text(
                              '${c['manufacturer']} • ${c['location']}',
                              style: TextStyle(fontSize: 12)),
                          trailing: Icon(Icons.arrow_forward_ios,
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
                // V9: Sugerencias de IA como Google - si buscas "control", salen control de xbox, control remoto, etc.
                if (_busqueda.trim().length >= 2 && _sugerenciasIA.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFBBF7D0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.lightbulb, size: 16, color: kGreen),
                          SizedBox(width: 6),
                          Text(
                              _cargandoSug
                                  ? 'Generando sugerencias...'
                                  : 'Quizas quisiste decir...',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: kSlate,
                                  fontSize: 13))
                        ]),
                        SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _sugerenciasIA
                              .map((s) => ActionChip(
                                    label: Text(s,
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(color: kGreen),
                                    onPressed: () {
                                      // V13: Si le picas 5 veces seguidas a la misma sugerencia, solo hace 1 vez
                                      final ahora = DateTime.now();
                                      if (_ultimoTapSug != null &&
                                          ahora
                                                  .difference(_ultimoTapSug!)
                                                  .inMilliseconds <
                                              800) return;
                                      _ultimoTapSug = ahora;
                                      // V13: Al picarle a una sugerencia, usa la base limpia, no la sugerencia con prefijos
                                      // Asi no se hace la bola de "Que necesito para Que necesito para..."
                                      final base = _limpiarBase(s);
                                      _ctrl.text = base;
                                      setState(() {
                                        _busqueda = base;
                                        _resultadoOnline = null;
                                        _errorOnline = '';
                                        _sugerenciasIA = [];
                                        _ultimaSugQ = '';
                                      });
                                      _agregarHistorial(base);
                                      // Ya no llamamos _cargarSugerencias(s) aqui, porque eso era lo que hacia la bola
                                      // Si quieres mas sugerencias, borra una letra y vuelve a escribir
                                      final tieneLocal = _componentes.any((c) =>
                                          _txt(c['id']).toLowerCase() ==
                                              base.toLowerCase() ||
                                          _txt(c['id'])
                                              .toLowerCase()
                                              .contains(base.toLowerCase()));
                                      if (!tieneLocal && !_buscandoOnline) {
                                        Future.delayed(
                                            const Duration(milliseconds: 300),
                                            () {
                                          if (mounted) _buscarOnline();
                                        });
                                      }
                                    },
                                  ))
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                if (_offline)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                        color: kAmber, borderRadius: BorderRadius.circular(12)),
                    child: Row(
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
                SizedBox(height: 14),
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
          SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Categorías',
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
                  child: Text('Ver todas →',
                      style: TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 12)),
                ),
              ],
            ),
          ),
          SizedBox(height: 10),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: cats.length + 1,
              separatorBuilder: (_, __) => SizedBox(width: 10),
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
          SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Dispositivos',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: kSlate)),
                Text('${_devices.length} dispositivos',
                    style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          SizedBox(height: 10),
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
          SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Componentes',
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
                      style: TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 12)),
                ),
              ],
            ),
          ),
          SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _offline
                  ? 'Guardados offline'
                  : 'Toca un componente para ver QUÉ + CÓMO + CON QUÉ',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          SizedBox(height: 12),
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
                    Icon(Icons.filter_alt, size: 18, color: kSlate),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Filtro: ${_catFiltro != null ? _nombreCat(_catFiltro!) : ''}${_catFiltro != null && _deviceFiltro != null ? '  •  ' : ''}${_deviceFiltro != null ? _nombreDev(_deviceFiltro!) : ''}',
                        style: TextStyle(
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
                      child: Text('Limpiar',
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
                        border: Border.all(color: kBorder)),
                    child: Column(
                      children: [
                        Icon(Icons.search_off, size: 32, color: Colors.grey),
                        SizedBox(height: 8),
                        Text(
                            _busqueda.isNotEmpty
                                ? _mensajeDesconocido(_busqueda)
                                : 'No hay nada aquí',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, color: kSlate),
                            textAlign: TextAlign.center),
                        SizedBox(height: 4),
                        Text(
                            _busqueda.isNotEmpty && !_offline
                                ? 'Picale a Buscar en Google + IA o a una sugerencia de arriba. Si es algo que nada que ver, prueba con BD139, potenciometro o control.'
                                : 'Quita el filtro para ver todo',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                            textAlign: TextAlign.center),
                        if (_busqueda.isNotEmpty && !_offline)
                          SizedBox(height: 14),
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
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2))
                                  : Icon(Icons.cloud_download, size: 18),
                              label: Text(_buscandoOnline
                                  ? 'Buscando como Google... puede tardar 1 min'
                                  : 'Buscar en Google + IA'),
                            ),
                          ),
                        // V11: Mas resultados en linea - si buscas "control", te salen 8, no solo 1
                        if (_listaOnline.isNotEmpty) SizedBox(height: 14),
                        if (_listaOnline.isNotEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  'Mas resultados en linea (${_listaOnline.length}) - picale a cualquiera:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: kSlate,
                                      fontSize: 14)),
                              SizedBox(height: 8),
                              ..._listaOnline.map((c) {
                                final cm = c is String
                                    ? {
                                        'id': c,
                                        'manufacturer': 'Info',
                                        'package': '',
                                        'que_es': c,
                                        'tipo': 'componente'
                                      }
                                    : Map<String, dynamic>.from(c as Map);
                                return InkWell(
                                  onTap: () {
                                    final guia = Map<String, dynamic>.from(
                                        _guias[cm['category_id']] ?? {});
                                    Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => DetalleCompo(
                                                comp: cm,
                                                guia: guia,
                                                guardado: _guardados
                                                    .contains(cm['id']),
                                                onGuardar: () async {
                                                  await _guardarOnlineItem(cm);
                                                },
                                                onQuitar: () =>
                                                    _quitarGuardado(cm))));
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: kBorder)),
                                    child: Row(
                                      children: [
                                        Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                                color: kLightGreen,
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                            child: Center(
                                                child: Text(
                                                    (cm['id'] as String)
                                                            .isNotEmpty
                                                        ? (cm['id']
                                                            as String)[0]
                                                        : '?',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        color: kGreen)))),
                                        SizedBox(width: 10),
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text(cm['id'] ?? '',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 13,
                                                      color: kSlate)),
                                              Text(
                                                  (cm['tipo'] ?? '')
                                                              .toString()
                                                              .toLowerCase() ==
                                                          'dispositivo'
                                                      ? '${cm['manufacturer'] ?? ''} - Equipo'
                                                      : '${cm['manufacturer'] ?? ''} - ${cm['package'] ?? ''}',
                                                  style: TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 11)),
                                              Text(cm['que_es'] ?? '',
                                                  style: TextStyle(
                                                      color: kSlate,
                                                      fontSize: 12),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis)
                                            ])),
                                        IconButton(
                                            icon: Icon(Icons.arrow_forward_ios,
                                                size: 14, color: kGreen),
                                            onPressed: () {
                                              final guia = Map<String,
                                                      dynamic>.from(
                                                  _guias[cm['category_id']] ??
                                                      {});
                                              Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          DetalleCompo(
                                                              comp: cm,
                                                              guia: guia,
                                                              guardado: _guardados
                                                                  .contains(
                                                                      cm['id']),
                                                              onGuardar:
                                                                  () async {
                                                                await _guardarOnlineItem(
                                                                    cm);
                                                              },
                                                              onQuitar: () =>
                                                                  _quitarGuardado(
                                                                      cm))));
                                            }),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        if (_errorOnline.isNotEmpty) SizedBox(height: 10),
                        if (_errorOnline.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0xFFFECACA))),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_errorOnline,
                                      style: TextStyle(
                                          color: Color(0xFF991B1B),
                                          fontSize: 12)),
                                  SizedBox(height: 10),
                                  Wrap(spacing: 8, runSpacing: 8, children: [
                                    ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: kGreen),
                                        icon: Icon(Icons.settings,
                                            size: 16, color: Colors.white),
                                        label: Text('Cambiar IP',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12)),
                                        onPressed: _mostrarDialogoIp),
                                    ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: kSlate),
                                        icon: _probandoIp
                                            ? SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                        color: Colors.white,
                                                        strokeWidth: 2))
                                            : Icon(Icons.search,
                                                size: 16, color: Colors.white),
                                        label: Text(
                                            _probandoIp
                                                ? 'Buscando...'
                                                : 'Buscar IP sola',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12)),
                                        onPressed:
                                            _probandoIp ? null : _autoBuscarIp),
                                    OutlinedButton.icon(
                                        icon: Icon(Icons.refresh, size: 16),
                                        label: Text('Probar otra vez',
                                            style: TextStyle(fontSize: 12)),
                                        onPressed: () {
                                          if (_busqueda.trim().isNotEmpty)
                                            _buscarOnline();
                                        }),
                                  ]),
                                  SizedBox(height: 6),
                                  Text('IP actual: $_base',
                                      style: TextStyle(
                                          color: Color(0xFF991B1B),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700)),
                                ]),
                          ),
                        if (_resultadoOnline != null) SizedBox(height: 14),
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
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    color: kGreen,
                                                    fontSize: 18)))),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(_resultadoOnline!['id'] ?? '',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 15,
                                                  color: kSlate)),
                                          SizedBox(height: 2),
                                          // V24: Si es info / no encontrado, no muestres fabricante raro ni Soldar N/A
                                          if (((_resultadoOnline!['tipo'] ?? '').toString().toLowerCase() ==
                                                  'info_general' ||
                                              (_resultadoOnline!['tipo'] ?? '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  'no_encontrado' ||
                                              (_resultadoOnline!['tipo'] ?? '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  'dispositivo' ||
                                              _resultadoOnline![
                                                      'aviso_no_es_componente'] ==
                                                  true))
                                            Text(
                                                (_resultadoOnline!['tipo'] ??
                                                                '')
                                                            .toString()
                                                            .toLowerCase() ==
                                                        'dispositivo'
                                                    ? 'Equipo - ver componentes de adentro'
                                                    : 'Solo info, no es para soldar',
                                                style: TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 12))
                                          else
                                            Text(
                                                '${_resultadoOnline!['manufacturer'] ?? ''} - ${_resultadoOnline!['package'] ?? ''}',
                                                style: TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 12)),
                                          if (!(((_resultadoOnline!['tipo'] ??
                                                          '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  'info_general' ||
                                              (_resultadoOnline!['tipo'] ?? '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  'no_encontrado' ||
                                              (_resultadoOnline!['tipo'] ?? '')
                                                      .toString()
                                                      .toLowerCase() ==
                                                  'dispositivo' ||
                                              _resultadoOnline![
                                                      'aviso_no_es_componente'] ==
                                                  true))) ...[
                                            SizedBox(height: 2),
                                            Text(
                                                'Soldar ${_resultadoOnline!['temp_solder'] ?? ''}° / Desoldar ${_resultadoOnline!['temp_desolder'] ?? ''}°',
                                                style: TextStyle(
                                                    color: kGreen,
                                                    fontSize: 12,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Text(_resultadoOnline!['que_es'] ?? '',
                                    style:
                                        TextStyle(color: kSlate, fontSize: 13)),
                                // V12: Si es pregunta "que es / como", mostrar tambien que_hace como info, no solo que_es
                                if ((_resultadoOnline!['que_hace'] ?? '')
                                    .toString()
                                    .isNotEmpty) ...[
                                  SizedBox(height: 8),
                                  Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Para que sirve / Que hace:',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 12,
                                                    color: kGreen)),
                                            SizedBox(height: 4),
                                            Text(
                                                _resultadoOnline!['que_hace'] ??
                                                    '',
                                                style: TextStyle(
                                                    color: kSlate,
                                                    fontSize: 13))
                                          ])),
                                ],
                                SizedBox(height: 12),
                                // V24: Si es info / no encontrado, SOLO Ver info, sin Guardar
                                if (((_resultadoOnline!['tipo'] ?? '').toString().toLowerCase() ==
                                        'info_general' ||
                                    (_resultadoOnline!['tipo'] ??
                                                '')
                                            .toString()
                                            .toLowerCase() ==
                                        'no_encontrado' ||
                                    (_resultadoOnline!['tipo'] ?? '')
                                            .toString()
                                            .toLowerCase() ==
                                        'dispositivo' ||
                                    _resultadoOnline![
                                            'aviso_no_es_componente'] ==
                                        true))
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: kGreen,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12))),
                                      onPressed: () {
                                        final comp = Map<String, dynamic>.from(
                                            _resultadoOnline!);
                                        final guia = Map<String, dynamic>.from(
                                            _guias[comp['category_id']] ?? {});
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
                                      child: Text('Ver info'),
                                    ),
                                  )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                              backgroundColor: kGreen,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12))),
                                          onPressed: () {
                                            final comp =
                                                Map<String, dynamic>.from(
                                                    _resultadoOnline!);
                                            final guia = Map<String,
                                                    dynamic>.from(
                                                _guias[comp['category_id']] ??
                                                    {});
                                            Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) => DetalleCompo(
                                                        comp: comp,
                                                        guia: guia,
                                                        guardado:
                                                            _guardados.contains(
                                                                comp['id']),
                                                        onGuardar: () =>
                                                            _guardarOnline(),
                                                        onQuitar: () =>
                                                            _quitarGuardado(
                                                                comp))));
                                          },
                                          child: Text('Ver info'),
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                              foregroundColor: kGreen,
                                              side: const BorderSide(
                                                  color: kGreen),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12))),
                                          onPressed: _guardarOnline,
                                          child: Text('Guardar'),
                                        ),
                                      ),
                                    ],
                                  ),
                                TextButton(
                                    onPressed: _limpiarOnline,
                                    child: Text('Limpiar resultado online')),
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
              SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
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
            SizedBox(height: 2),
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
              SizedBox(width: 6),
              Text(name,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: sel ? Colors.white : kSlate)),
              SizedBox(width: 6),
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
          Text('Categorías',
              style: TextStyle(
                  fontWeight: FontWeight.w900, fontSize: 20, color: kSlate)),
          SizedBox(height: 4),
          Text('Toca una para filtrar en Inicio',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          SizedBox(height: 14),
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
                      border: Border.all(color: kBorder),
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
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: kGreen))),
                        ],
                      ),
                      const Spacer(),
                      Text(cat['name'],
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: kSlate)),
                      SizedBox(height: 2),
                      Text('Ej: ${cat['example'] ?? ''}',
                          style: TextStyle(fontSize: 12, color: Colors.grey)),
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
              Expanded(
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
                      style: TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 12))),
            ],
          ),
          SizedBox(height: 4),
          Text('Tu mochila: lo que ya guardaste para usar sin internet',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          SizedBox(height: 14),
          if (guardadosLista.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kBorder)),
              child: Column(
                children: [
                  Icon(Icons.bookmark_border, size: 32, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Aun no tienes guardados',
                      style: TextStyle(
                          fontWeight: FontWeight.w900, color: kSlate)),
                  SizedBox(height: 4),
                  Text('Toca el marcador en un componente para guardarlo aqui',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      textAlign: TextAlign.center),
                  SizedBox(height: 12),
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
                      child: Text('Ir a buscar componentes'),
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
                    icon: Icon(Icons.delete_outline, size: 18),
                    label: Text('Vaciar mochila'),
                  ),
                ),
                SizedBox(width: 10),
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
                    icon: Icon(Icons.search, size: 18),
                    label: Text('Buscar mas'),
                  ),
                ),
              ],
            ),
          if (guardadosLista.isNotEmpty) SizedBox(height: 14),
          ...guardadosLista.map((comp) {
            final guardado = _guardados.contains(comp['id']);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kBorder)),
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
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 20,
                                      color: kGreen)))),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(comp['id'] ?? '',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                    color: kSlate)),
                            SizedBox(height: 2),
                            Text(
                                '${comp['manufacturer'] ?? ''} - ${comp['location'] ?? ''}',
                                style: TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                            SizedBox(height: 2),
                            Text(
                                'Soldar ${comp['temp_solder'] ?? ''} / Desoldar ${comp['temp_desolder'] ?? ''}',
                                style: TextStyle(
                                    color: kGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      // V13: Antes habia 2 botones para lo mismo: el bookmark de arriba y el Quitar de abajo
                      // Se veia raro, ahora solo queda Quitar de abajo. Quitamos el de arriba.
                    ],
                  ),
                  SizedBox(height: 12),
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
                          child: Text('Ver info'),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              foregroundColor: kRed,
                              side: const BorderSide(color: kRed),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          onPressed: () => _quitarGuardado(comp),
                          child: Text('Quitar'),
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
              Expanded(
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
                        style: TextStyle(
                            color: kGreen,
                            fontWeight: FontWeight.w800,
                            fontSize: 12))),
            ],
          ),
          SizedBox(height: 4),
          Text('Tus ultimas busquedas. Picale a una para buscarla otra vez.',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          SizedBox(height: 14),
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
                icon: Icon(Icons.delete_outline, size: 18),
                label: Text('Borrar todo el historial'),
              ),
            ),
          if (_historial.isNotEmpty) SizedBox(height: 14),
          if (_historial.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kBorder)),
              child: Column(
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
                  border: Border.all(color: kBorder)),
              child: Row(
                children: [
                  Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                          color: kLightGreen,
                          borderRadius: BorderRadius.circular(9)),
                      child: Center(
                          child: Icon(Icons.history, size: 18, color: kGreen))),
                  SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _buscarDesdeHistorial(h),
                      child: Text(h,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: kSlate)),
                    ),
                  ),
                  IconButton(
                      onPressed: () => _buscarDesdeHistorial(h),
                      icon: Icon(Icons.search, size: 18, color: kGreen),
                      tooltip: 'Buscar otra vez'),
                  IconButton(
                      onPressed: () => _quitarHistorialItem(h),
                      icon: Icon(Icons.close, size: 18, color: kRed),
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

class DetalleCompo extends StatefulWidget {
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
  @override
  State<DetalleCompo> createState() => _DetalleCompoState();
}

class _DetalleCompoState extends State<DetalleCompo> {
  String _filtroInternos = '';
  final _ctrlFiltro = TextEditingController();
  // V28: Cuales estan desplegados. Si tocas una tarjeta, se abre con su soldar / desoldar.
  final Set<int> _expandidos = {};
  bool _todosExpandidos = false;
  // V29: Chiquitos expandidos, llave "idx-subIdx", ej "0-2" = placa 0, chiquito 2
  final Set<String> _expandidosChiquitos = {};
  bool _esPlaca(String nombre) {
    final n = _sinAcentos(nombre);
    return n.contains('placa') ||
        n.contains('tarjeta madre') ||
        n.contains('motherboard') ||
        n.contains('main') ||
        n.contains('pcb') ||
        n.contains('tarjeta') ||
        n.contains('fuente');
  }

  // V30: Catalogo local completo, para que aunque el backend viejo mande solo 5, el frente muestre TODOS en orden.
  List<Map<String, dynamic>> _completosLocales(String equipoId) {
    final q = _sinAcentos(equipoId);
    if (q.contains('gamesir') || q.contains('control') || q.contains('mando')) {
      return [
        {
          'nombre': 'Placa PCB',
          'que_es': 'Placa donde van soldados todos los componentes.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Pads levantados',
          'consejo': 'La placa va a 310°, no calientes de mas.'
        },
        {
          'nombre': 'Stick Izquierdo / Joystick',
          'que_es':
              'Potenciometro que detecta movimiento, es lo que mas falla por drift.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Drift, se mueve solo',
          'consejo':
              'Va a 300°, es plastico, si lo calientas a 350° lo derrites.'
        },
        {
          'nombre': 'Stick Derecho / Joystick',
          'que_es': 'Potenciometro que detecta movimiento.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Drift, se mueve solo',
          'consejo': 'Va a 300°, es plastico.'
        },
        {
          'nombre': 'Gatillo LT / Trigger',
          'que_es': 'Gatillo con potenciometro, detecta cuanto lo aprietas.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No responde, no llega al 100%',
          'consejo': 'Va a 300°, revisa con multimetro antes.'
        },
        {
          'nombre': 'Gatillo RT / Trigger',
          'que_es': 'Gatillo con potenciometro.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No responde',
          'consejo': 'Va a 300°.'
        },
        {
          'nombre': 'Puerto USB-C',
          'que_es': 'Puerto donde entra carga.',
          'temp_solder': '320',
          'temp_desolder': '360',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No carga, cable flojo',
          'consejo': 'Va a 320° / 360° con aire.'
        },
        {
          'nombre': 'Modulo Bluetooth',
          'que_es': 'Modulo que da Bluetooth, va soldado en la placa.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No conecta',
          'consejo': 'Va a 310°, usa aire con cuidado.'
        },
        {
          'nombre': 'Giroscopio de 6 ejes',
          'que_es':
              'Sensor que detecta movimiento y giro, va soldado en la placa como un chip SMD.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No responde al movimiento',
          'consejo': 'Va a 310°, es SMD chiquito.'
        },
        {
          'nombre': 'Bocina',
          'que_es': 'Bocina que da sonido, va con cables soldados.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Cautin 60W',
          'porque_falla': 'No suena',
          'consejo': 'Va a 300°, cables delgaditos.'
        },
        {
          'nombre': 'Motor de Vibracion',
          'que_es': 'Motorcito que hace vibrar el control, va con cables.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador',
          'porque_falla': 'No vibra',
          'consejo': 'No se suelda el motor, se cambian sus cables.'
        },
        {
          'nombre': 'Botones ABXY / Membrana',
          'que_es': 'Botones de goma o membrana, no se sueldan.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + alcohol',
          'porque_falla': 'No responde',
          'consejo': 'No se suelda, se limpia con alcohol.'
        },
        {
          'nombre': 'D-Pad / Cruceta',
          'que_es': 'Cruceta de goma, no se suelda.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + alcohol',
          'porque_falla': 'No responde',
          'consejo': 'No se suelda, se limpia.'
        },
        {
          'nombre': 'Bateria de litio 600mAh',
          'que_es':
              'Bateria recargable de ion de litio 600mAh, se cambia, no se suelda directo.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + multimetro',
          'porque_falla': 'No carga, se infla',
          'consejo': 'No se suelda directo, se cambia el conector.'
        },
        {
          'nombre': 'Boton Home / Power',
          'que_es': 'Boton de encendido, no se suelda.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + alcohol',
          'porque_falla': 'No responde',
          'consejo': 'No se suelda, se limpia.'
        },
      ];
    }
    if (q.contains('pavilion') ||
        q.contains('hp') ||
        q.contains('laptop') ||
        q.contains('notebook')) {
      return [
        {
          'nombre': 'Tarjeta Madre',
          'que_es':
              'Base donde va todo conectado: procesador, RAM, GPU, SSD y fuente.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende nada',
          'consejo': 'Esta SI se suelda. Revisa capacitores inflados primero.'
        },
        {
          'nombre': 'Puerto USB-C / Cargador',
          'que_es': 'Puerto donde entra carga.',
          'temp_solder': '320',
          'temp_desolder': '360',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No carga',
          'consejo': 'Va a 320° / 360° con aire.'
        },
        {
          'nombre': 'Puerto HDMI',
          'que_es': 'Puerto donde sale video.',
          'temp_solder': '320',
          'temp_desolder': '360',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No da video',
          'consejo': 'Va a 320° / 360° con aire.'
        },
        {
          'nombre': 'Modulo WiFi / Bluetooth',
          'que_es': 'Modulo que da WiFi y Bluetooth.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 858D + malla',
          'porque_falla': 'No conecta',
          'consejo': 'Va a 310°.'
        },
        {
          'nombre': 'Bocina',
          'que_es': 'Bocina que da sonido.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Cautin 60W',
          'porque_falla': 'No suena',
          'consejo': 'Va a 300°.'
        },
        {
          'nombre': 'Pantalla / Flex',
          'que_es': 'Pantalla o cable flex que lleva imagen.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Sin imagen, rayas',
          'consejo': 'El flex no se suelda, se cambia.'
        },
        {
          'nombre': 'Procesador Intel Core i5',
          'que_es': 'Cerebro de la PC, va en socket.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + pulsera antiestatica',
          'porque_falla': 'No prende, se apaga',
          'consejo': 'No se suelda, va en socket.'
        },
        {
          'nombre': 'Memoria RAM DDR4',
          'que_es': 'Memoria temporal, va en slot.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Pulsera antiestatica',
          'porque_falla': 'Pantalla azul',
          'consejo': 'No se suelda, se saca abriendo pestanas.'
        },
        {
          'nombre': 'Disco duro SSD M.2',
          'que_es': 'Disco donde va Windows.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador chico',
          'porque_falla': 'No arranca',
          'consejo': 'No se suelda, se cambia quitando tornillo.'
        },
        {
          'nombre': 'Bateria de ion de litio',
          'que_es': 'Bateria recargable, se cambia.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador + multimetro',
          'porque_falla': 'No carga, se infla',
          'consejo': 'No se suelda directo.'
        },
        {
          'nombre': 'Ventilador / Cooler',
          'que_es': 'Enfria el procesador.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador',
          'porque_falla': 'Hace ruido',
          'consejo': 'No se suelda, se cambia.'
        },
        {
          'nombre': 'Teclado',
          'que_es': 'Teclado completo, va con flex.',
          'temp_solder': 'N/A',
          'temp_desolder': 'N/A',
          'tool': 'Destornillador',
          'porque_falla': 'Teclas no responden',
          'consejo': 'No se suelda, se cambia el flex.'
        },
      ];
    }
    return [];
  }

  List<Map<String, dynamic>> _mezclarLocales(
      String equipoId, List<Map<String, dynamic>> serverList) {
    final catalogo = _completosLocales(equipoId);
    if (catalogo.isEmpty) return serverList;
    var base = [...catalogo];
    for (final g in serverList) {
      final gn = _sinAcentos(g['nombre'] ?? '');
      if (gn.contains('bateria') &&
          RegExp(r'\d+\s*mah')
              .hasMatch((g['nombre'] ?? '').toString().toLowerCase())) {
        final idx = base.indexWhere(
            (b) => _sinAcentos(b['nombre'] ?? '').contains('bateria'));
        if (idx >= 0) {
          base[idx] = g;
          continue;
        }
      }
      var yaEsta = false;
      for (final b in base) {
        final bn = _sinAcentos(b['nombre'] ?? '');
        if (gn.contains('gatillo') && bn.contains('gatillo')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('bateria') && bn.contains('bateria')) {
          yaEsta = true;
          break;
        }
        if ((gn.contains('motor') || gn.contains('vibracion')) &&
            (bn.contains('motor') || bn.contains('vibracion'))) {
          yaEsta = true;
          break;
        }
        if (gn.contains('stick') && bn.contains('stick')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('boton') && bn.contains('boton')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('modulo') && bn.contains('modulo')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('giroscopio') && bn.contains('giroscopio')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('placa') && bn.contains('placa')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('usb') && bn.contains('usb')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('bocina') && bn.contains('bocina')) {
          yaEsta = true;
          break;
        }
        if (gn.contains('d-pad') && bn.contains('d-pad')) {
          yaEsta = true;
          break;
        }
        if (gn == bn) {
          yaEsta = true;
          break;
        }
      }
      if (!yaEsta) base.add(g);
    }
    final orden = [
      'placa',
      'tarjeta madre',
      'main',
      'stick',
      'gatillo',
      'usb',
      'hdmi',
      'modulo',
      'giroscopio',
      'bocina',
      'motor',
      'botones abxy',
      'd-pad',
      'bateria',
      'boton home',
      'boton',
      'teclado',
      'pantalla',
      'ventilador',
      'fuente',
      'procesador',
      'grafica',
      'ram',
      'ssd'
    ];
    base.sort((a, b) {
      final an = _sinAcentos(a['nombre'] ?? '');
      final bn = _sinAcentos(b['nombre'] ?? '');
      int ia = 99, ib = 99;
      for (var i = 0; i < orden.length; i++) {
        if (an.contains(orden[i])) {
          ia = i;
          break;
        }
      }
      for (var i = 0; i < orden.length; i++) {
        if (bn.contains(orden[i])) {
          ib = i;
          break;
        }
      }
      if (ia != ib) return ia.compareTo(ib);
      final sa = (a['temp_solder'] ?? 'N/A').toString() != 'N/A' ? 0 : 1;
      final sb = (b['temp_solder'] ?? 'N/A').toString() != 'N/A' ? 0 : 1;
      return sa.compareTo(sb);
    });
    return base;
  }

  // V29: Si el backend viejo no manda subcomponentes, los generamos aqui mismo con potencias
  List<Map<String, dynamic>> _chiquitosLocales(
      String nombrePlaca, String equipoId) {
    final n = _sinAcentos(nombrePlaca);
    final q = _sinAcentos(equipoId);
    final esFuente = n.contains('fuente') || n.contains('poder');
    final esControl =
        q.contains('gamesir') || q.contains('control') || q.contains('mando');
    if (esFuente) {
      return [
        {
          'nombre': 'Capacitor electrolitico 470uF 400V',
          'valor': '470uF',
          'potencia': 'Alta',
          'voltaje': '400V',
          'corriente': '2A',
          'que_es':
              'Filtra la corriente de entrada, es el mas grande de la fuente. Si esta inflado, la fuente no prende.',
          'temp_solder': '300',
          'temp_desolder': '350',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Fuente no prende, huele a quemado',
          'consejo': 'Descarga el capacitor antes de tocarlo, guarda carga.'
        },
        {
          'nombre': 'MOSFET IRFZ44N',
          'valor': '55V 49A',
          'potencia': '94W',
          'voltaje': '55V',
          'corriente': '49A',
          'que_es':
              'Transistor de potencia que prende y apaga la corriente rapido. Es el que mas se quema.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se calienta, en corto',
          'consejo': 'Midelo en diodo: si pita en los 3 pines, esta en corto.'
        },
        {
          'nombre': 'Diodo puente / Rectificador',
          'valor': '600V 4A',
          'potencia': '4W',
          'voltaje': '600V',
          'corriente': '4A',
          'que_es': 'Convierte alterna en directa.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, fusible quemado',
          'consejo':
              'Si el fusible se quema otra vez, revisa este diodo primero.'
        },
        {
          'nombre': 'Resistencia SMD 10k 1/4W',
          'valor': '10k ohm',
          'potencia': '1/4W',
          'voltaje': '50V',
          'corriente': '5mA',
          'que_es':
              'Limita corriente, si le pones una de menor potencia se quema.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se ve negra',
          'consejo':
              'Misma resistencia Y misma potencia o mayor. Una de 1/8W se quema.'
        },
        {
          'nombre': 'Fusible SMD 3A',
          'valor': '3A',
          'potencia': '3W',
          'voltaje': '32V',
          'corriente': '3A',
          'que_es': 'Protege, si pasa mas corriente se quema.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Cautin 60W',
          'porque_falla': 'No prende nada, abierto',
          'consejo': 'No lo puentes con alambre.'
        },
        {
          'nombre': 'Regulador 7812 12V 1A',
          'valor': '12V',
          'potencia': '15W',
          'voltaje': '12V',
          'corriente': '1A',
          'que_es': 'Baja a 12V fijos.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No da 12V',
          'consejo': 'Entrada mayor a 14V, salida 12V.'
        },
      ];
    }
    if (esControl || (n.contains('pcb') && esControl)) {
      return [
        {
          'nombre': 'Potenciometro Stick 10k',
          'valor': '10k ohm',
          'potencia': '1/8W',
          'voltaje': '5V',
          'corriente': '0.5mA',
          'que_es':
              'El del drift. Resistencia variable que dice hacia donde mueves el stick.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Drift, se mueve solo',
          'consejo':
              'Va a 300°, es plastico. Si lo calientas a 350° lo derrites.'
        },
        {
          'nombre': 'Resistencia SMD 1k 1/8W',
          'valor': '1k ohm',
          'potencia': '1/8W',
          'voltaje': '5V',
          'corriente': '5mA',
          'que_es': 'Limita corriente para LEDs y botones.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Boton no responde',
          'consejo': 'Chiquita, punta fina C4, no mas de 5 seg.'
        },
        {
          'nombre': 'Capacitor ceramico 100nF 50V',
          'valor': '100nF',
          'potencia': 'Baja',
          'voltaje': '50V',
          'corriente': '10mA',
          'que_es': 'Filtra ruido pegado a cada chip.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Se desconecta, se traba',
          'consejo': 'Si esta en corto, quita uno por uno.'
        },
        {
          'nombre': 'Regulador AMS1117 3.3V 1A',
          'valor': '3.3V',
          'potencia': '1.5W',
          'voltaje': '3.3V',
          'corriente': '1A',
          'que_es': 'Baja de 5V a 3.3V para Bluetooth.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No conecta Bluetooth',
          'consejo': 'Entrada 5V, salida 3.3V. Si sale 5V, ya quemo el chip.'
        },
        {
          'nombre': 'Diodo LED / Indicador',
          'valor': '2V 20mA',
          'potencia': '0.04W',
          'voltaje': '2V',
          'corriente': '20mA',
          'que_es': 'LED de prendido / cargando.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Cautin 60W',
          'porque_falla': 'No prende el LED',
          'consejo': 'Tiene polaridad, patita larga es +.'
        },
      ];
    }
    if (n.contains('placa') ||
        n.contains('tarjeta') ||
        n.contains('motherboard') ||
        n.contains('main') ||
        n.contains('pcb')) {
      return [
        {
          'nombre': 'MOSFET IRFZ44N',
          'valor': '55V 49A',
          'potencia': '94W',
          'voltaje': '55V',
          'corriente': '49A',
          'que_es':
              'Transistor de potencia que prende y apaga la corriente rapido. Es el que mas se quema en placas.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se calienta, en corto',
          'consejo': 'Midelo en diodo: si pita en los 3 pines, esta en corto.'
        },
        {
          'nombre': 'Regulador AMS1117 3.3V 1A',
          'valor': '3.3V',
          'potencia': '1.5W',
          'voltaje': '3.3V',
          'corriente': '1A',
          'que_es': 'Baja a 3.3V para chip, WiFi y USB.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, no da video',
          'consejo': 'Entrada 5V, salida 3.3V. Si sale 0V, esta quemado.'
        },
        {
          'nombre': 'Capacitor electrolitico 470uF 16V',
          'valor': '470uF',
          'potencia': 'Media',
          'voltaje': '16V',
          'corriente': '1A',
          'que_es':
              'Filtra voltaje, si esta inflado o tira liquido, la placa falla.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se reinicia, se ve inflado',
          'consejo':
              'Mismo uF y mismo voltaje o mayor. Nunca menor voltaje. Fijate + y -.'
        },
        {
          'nombre': 'Capacitor ceramico 100nF 50V',
          'valor': '100nF',
          'potencia': 'Baja',
          'voltaje': '50V',
          'corriente': '10mA',
          'que_es': 'Filtra ruido pegado a cada chip, hay como 20 en la placa.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Se calienta, en corto',
          'consejo': 'Si hay corto, quita uno por uno con aire.'
        },
        {
          'nombre': 'Resistencia SMD 10k 1/4W',
          'valor': '10k ohm',
          'potencia': '1/4W',
          'voltaje': '50V',
          'corriente': '5mA',
          'que_es': 'Limita corriente, la mas comun. Codigo 103 = 10k.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, se ve negra',
          'consejo':
              'Misma resistencia Y misma potencia o mayor. Una de 1/8W se quema.'
        },
        {
          'nombre': 'Resistencia SMD 1k 1/8W',
          'valor': '1k ohm',
          'potencia': '1/8W',
          'voltaje': '50V',
          'corriente': '5mA',
          'que_es': 'Limita corriente para LEDs y sensores, codigo 102 = 1k.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'LED no prende',
          'consejo': 'Chiquita, punta fina, no mas de 5 seg.'
        },
        {
          'nombre': 'Diodo Schottky 1N5819 1A 40V',
          'valor': '1A 40V',
          'potencia': '1W',
          'voltaje': '40V',
          'corriente': '1A',
          'que_es':
              'Deja pasar corriente en un solo sentido, protege contra voltaje al reves.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No prende, en corto',
          'consejo': 'Midelo en diodo: un lado pita, el otro no.'
        },
        {
          'nombre': 'Transistor 2N2222 800mA 40V',
          'valor': '40V 800mA',
          'potencia': '500mW',
          'voltaje': '40V',
          'corriente': '800mA',
          'que_es':
              'Transistor chiquito que prende LEDs, ventiladores y relevadores.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'Ventilador no prende',
          'consejo': 'Si se calienta mucho, le pides mas de 500mW, pon MOSFET.'
        },
        {
          'nombre': 'Fusible SMD 3A 32V',
          'valor': '3A',
          'potencia': '3W',
          'voltaje': '32V',
          'corriente': '3A',
          'que_es': 'Protege la placa, si pasa mas corriente se abre.',
          'temp_solder': '300',
          'temp_desolder': '330',
          'tool': 'Cautin 60W',
          'porque_falla': 'No prende nada, abierto',
          'consejo': 'No lo puentes. Si se quema otra vez, busca corto.'
        },
        {
          'nombre': 'Bobina / Inductor 10uH 3A',
          'valor': '10uH',
          'potencia': '3W',
          'voltaje': '12V',
          'corriente': '3A',
          'que_es':
              'Filtra y guarda energia para el regulador, va pegada al MOSFET.',
          'temp_solder': '310',
          'temp_desolder': '340',
          'tool': 'Estacion 60W + malla',
          'porque_falla': 'No da voltaje, se calienta',
          'consejo': 'Cambiala por mismo uH y misma corriente o mayor.'
        },
      ];
    }
    return [];
  }

  String _sinAcentos(String s) {
    var r = s.toLowerCase();
    r = r
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
    return r;
  }

  @override
  void dispose() {
    _ctrlFiltro.dispose();
    super.dispose();
  }

  Widget _fila(String t, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 110,
            child: Text(t,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.grey))),
        Expanded(child: SelectableText(v, style: TextStyle(fontSize: 13))),
        IconButton(
            icon: Icon(Icons.copy, size: 15),
            tooltip: 'Copiar $t',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: v));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('Copiado: $v')));
            })
      ]));
  // V27: Si un interno dice N/A pero trae Estacion, eso es lo que se veia feo. Lo corregimos aqui tambien por si viene del backend viejo.
  bool _esPlaceholder(String? v) =>
      v == null ||
      v.trim().isEmpty ||
      v.trim() == 'Componente de adentro' ||
      v.trim() == 'Componente de adentro de este equipo' ||
      v.trim() == 'Falla tipica';
  String _toolMostrar(Map<String, dynamic> m) {
    final temp = (m['temp_solder'] ?? 'N/A').toString();
    final esSuelda = temp != 'N/A' && temp.isNotEmpty;
    final tool = (m['tool'] ?? '').toString();
    if (!esSuelda) {
      if (RegExp(r'estacion|cautin|858|malla|flux', caseSensitive: false)
          .hasMatch(tool)) return 'Destornillador + pulsera antiestatica';
      if (tool.isEmpty) return 'Destornillador + multimetro';
      return tool;
    }
    return tool.isEmpty ? 'Estacion 60W + malla' : tool;
  }

  // V28: Enriquecer sin acentos, con tarjeta madre, GameSir, y sin dejar "Componente" generico
  Map<String, dynamic>? _enriquecerInterno(dynamic it) {
    if (it is String) {
      final nombre = it.trim();
      if (nombre.isEmpty || nombre.toLowerCase() == 'componente') return null;
      final n = _sinAcentos(nombre);
      String que = 'Componente de adentro de este equipo',
          falla = '',
          consejo = '',
          tool = 'Destornillador + multimetro',
          ts = 'N/A',
          td = 'N/A';
      if (n.contains('procesador') ||
          n.contains('ryzen') ||
          n.contains('intel') ||
          n.contains('cpu') ||
          n.contains('core i')) {
        que =
            'Cerebro de la PC, va en socket en la placa madre, no se suelda, se cambia quitando el cooler.';
        falla = 'PC no prende, se apaga sola, se calienta mucho';
        consejo =
            'No lo sueldes. Va en socket: abre la palanca, no toques los pines. Usa pulsera antiestatica.';
        tool = 'Destornillador + pulsera antiestatica';
      } else if (n.contains('tarjeta grafica') ||
          n.contains('grafica') ||
          n.contains('rtx') ||
          n.contains('gtx') ||
          n.contains('gpu')) {
        que =
            'Da la imagen, va en slot PCIe, no se suelda directo, se saca quitando el seguro y el tornillo.';
        falla = 'Sin imagen, rayas, ventilador a tope';
        consejo = 'No la sueldes. Se cambia quitando el seguro PCIe.';
        tool = 'Destornillador + pulsera antiestatica';
      } else if (n.contains('ram') || n.contains('memoria')) {
        que = 'Memoria temporal, va en slot, se saca abriendo las pestañas.';
        falla = 'Pantalla azul, no prende, pita al encender';
        consejo =
            'No se suelda. Limpia los contactos con borrador suave, no con lija.';
        tool = 'Pulsera antiestatica';
      } else if (n.contains('ssd') ||
          n.contains('disco') ||
          n.contains('nvme')) {
        que = 'Disco donde va Windows, va en M.2 con tornillito o en SATA.';
        falla = 'Windows lento, no arranca, no lo detecta';
        consejo = 'No se suelda. Se cambia quitando el tornillo M.2.';
        tool = 'Destornillador chico';
      } else if (n.contains('placa madre') ||
          n.contains('tarjeta madre') ||
          n.contains('motherboard') ||
          n.contains('tarjeta main') ||
          n.contains('placa base') ||
          n.contains('mainboard') ||
          n.contains('placa pcb') ||
          n.contains('placa')) {
        que =
            'Base donde va todo conectado: procesador, RAM, GPU, SSD y fuente. Es la placa principal.';
        falla = 'No prende nada, no da video, no carga';
        consejo =
            'Esta SI se suelda. Revisa primero capacitores inflados y fusible. Va a 310° / 340° con malla.';
        ts = '310';
        td = '340';
        tool = 'Estacion 60W + malla';
      } else if (n.contains('fuente') || n.contains('poder')) {
        que = 'Convierte 110V a 12V/5V/3.3V para todo el equipo.';
        falla = 'No prende, se apaga, huele a quemado';
        consejo =
            'Cuidado: la fuente guarda carga. Primero prueba con otra fuente.';
        ts = '300';
        td = '350';
        tool = 'Estacion 60W + malla';
      } else if (n.contains('ventilador') ||
          n.contains('cooler') ||
          n.contains('fan')) {
        que = 'Enfria el procesador o el gabinete, va con tornillos.';
        falla = 'Hace ruido, no gira, se calienta';
        consejo = 'No se suelda, se cambia con destornillador.';
        tool = 'Destornillador';
      } else if (n.contains('compresor')) {
        que = 'Motor que comprime el gas y hace el frio.';
        falla = 'No enfria, hace clic';
        consejo =
            'No se suelda, se cambia completo. Si hace clic, revisa el relay PTC primero.';
        tool = 'Llave + multimetro';
      } else if (n.contains('bateria') ||
          n.contains('pila') ||
          n.contains('ion de litio')) {
        que =
            'Bateria recargable de ion de litio, guarda energia. Se cambia, no se suelda directo.';
        falla =
            'No carga, se infla, se apaga aunque marque bateria, pierde fecha';
        consejo =
            'No se suelda directo, se cambia el conector o la pila. Si esta inflada, no la piques.';
        tool = 'Destornillador + multimetro';
      } else if (n.contains('usb') ||
          n.contains('puerto') ||
          n.contains('hdmi') ||
          n.contains('cargador')) {
        que = 'Puerto donde entra carga o video.';
        falla = 'No carga, cable flojo, no detecta';
        consejo = 'Va a 320° / 360° con aire, con cautin solo no sale bien.';
        ts = '320';
        td = '360';
        tool = 'Estacion 858D + malla';
      } else if (n.contains('stick') ||
          n.contains('joystick') ||
          n.contains('palanca')) {
        que =
            'Potenciometro que detecta movimiento, es lo que mas falla por drift en controles.';
        falla = 'Drift, se mueve solo, no llega a una esquina';
        consejo = 'Va a 300°, es plastico, si lo calientas a 350° lo derrites.';
        ts = '300';
        td = '330';
        tool = 'Estacion 60W + malla';
      } else if (n.contains('boton') ||
          n.contains('membrana') ||
          n.contains('d-pad') ||
          n.contains('cruceta') ||
          n.contains('tecla')) {
        que =
            'Botones de goma o membrana, no se sueldan, se limpian o se cambian.';
        falla = 'No responde, se queda pegado, hay que apretar fuerte';
        consejo = 'No se suelda, se limpia con alcohol.';
        tool = 'Destornillador + alcohol';
      } else if (n.contains('gatillo') || n.contains('trigger')) {
        que = 'Gatillo con potenciometro, detecta cuanto lo aprietas.';
        falla = 'No responde, se queda pegado, no llega al 100%';
        consejo =
            'Va a 300°, revisa el potenciometro con multimetro antes de cambiarlo.';
        ts = '300';
        td = '330';
        tool = 'Estacion 60W + malla';
      } else if (n.contains('motor') ||
          n.contains('vibracion') ||
          n.contains('rumble')) {
        que = 'Motorcito que hace vibrar el control, va con cables.';
        falla = 'No vibra, vibra todo el tiempo';
        consejo = 'No se suelda el motor, se cambian sus cables.';
        tool = 'Destornillador';
      } else if (n.contains('teclado') || n.contains('keyboard')) {
        que = 'Teclado completo, va con flex, no se suelda tecla por tecla.';
        falla = 'Teclas no responden, se repiten';
        consejo = 'No se suelda, se cambia el flex o el teclado completo.';
        tool = 'Destornillador';
      } else if (n.contains('pantalla') ||
          n.contains('display') ||
          n.contains('flex')) {
        que = 'Pantalla o cable flex que lleva imagen y datos.';
        falla = 'Sin imagen, rayas, parpadea';
        consejo =
            'El flex no se suelda, se cambia. Limpia el conector con alcohol.';
        ts = '300';
        td = '330';
        tool = 'Estacion 60W + malla';
      } else if (n.contains('bocina') ||
          n.contains('parlante') ||
          n.contains('altavoz') ||
          n.contains('speaker')) {
        que = 'Bocina que da sonido, va con cables soldados a la placa.';
        falla = 'No suena, suena ronco';
        consejo = 'Va a 300°, son cables delgaditos, no los calientes de mas.';
        ts = '300';
        td = '330';
        tool = 'Cautin 60W';
      } else if (n.contains('giroscopio') ||
          n.contains('giroscopo') ||
          n.contains('acelerometro')) {
        que =
            'Sensor que detecta movimiento y giro, va soldado en la placa como un chip SMD.';
        falla = 'No responde al movimiento, se mueve solo';
        consejo = 'Va a 310°, es SMD chiquito, usa aire caliente con cuidado.';
        ts = '310';
        td = '340';
        tool = 'Estacion 858D + malla';
      } else if (n.contains('bluetooth') ||
          n.contains('wifi') ||
          n.contains('antena') ||
          n.contains('modulo')) {
        que =
            'Modulo que da Bluetooth / WiFi, va soldado o en socket en la placa.';
        falla = 'No conecta, se desconecta solo';
        consejo =
            'Va a 310°, tiene componentes chiquitos, usa aire caliente con cuidado.';
        ts = '310';
        td = '340';
        tool = 'Estacion 858D + malla';
      }
      return {
        'nombre': nombre,
        'que_es': que,
        'temp_solder': ts,
        'temp_desolder': td,
        'tool': tool,
        'porque_falla': falla,
        'consejo': consejo
      };
    }
    if (it is! Map) return null;
    final m = Map<String, dynamic>.from(it as Map);
    // V28: Leer nombre de cualquier campo, no solo "nombre"
    var nombreRaw = (m['nombre'] ??
            m['name'] ??
            m['componente'] ??
            m['pieza'] ??
            m['titulo'] ??
            m['id'] ??
            '')
        .toString()
        .trim();
    if (nombreRaw.isEmpty || nombreRaw.toLowerCase() == 'componente') {
      // Si es generico, no lo mostramos como "Componente", lo tiramos. El server ya pone catalogo real.
      return null;
    }
    m['nombre'] = nombreRaw;
    // Si que_es o falla estan vacios o son placeholders, enriquecer por nombre
    if (_esPlaceholder(m['que_es']?.toString()) ||
        _esPlaceholder(m['porque_falla']?.toString()) ||
        (m['consejo'] ?? '').toString().isEmpty) {
      final e = _enriquecerInterno(nombreRaw);
      if (e != null) {
        if (_esPlaceholder(m['que_es']?.toString())) m['que_es'] = e['que_es'];
        if (_esPlaceholder(m['porque_falla']?.toString()))
          m['porque_falla'] = e['porque_falla'];
        if ((m['consejo'] ?? '').toString().isEmpty)
          m['consejo'] = e['consejo'];
        // Si venia como N/A pero en realidad SI se suelda (ej Tarjeta madre que venia N/A), corregir temp
        if ((m['temp_solder'] ?? 'N/A').toString() == 'N/A' &&
            (e['temp_solder'] ?? 'N/A').toString() != 'N/A') {
          m['temp_solder'] = e['temp_solder'];
          m['temp_desolder'] = e['temp_desolder'];
          m['tool'] = e['tool'];
        }
        if ((m['tool'] ?? '').toString().isEmpty) m['tool'] = e['tool'];
      }
    }
    return m;
  }

  @override
  Widget build(BuildContext context) {
    final comp = widget.comp;
    final guia = widget.guia;
    final guardado = widget.guardado;
    final onGuardar = widget.onGuardar;
    final onQuitar = widget.onQuitar;
    final tipoRawTop = (comp['tipo'] ?? '').toString().toLowerCase();
    final esNoEncontradoTop = tipoRawTop == 'no_encontrado' ||
        (comp['aviso_no_encontrado'] == true) ||
        ((comp['manufacturer'] ?? '').toString() == 'Generico' &&
            (comp['location'] ?? '').toString() == 'Desconocido' &&
            (comp['pinout'] ?? '').toString() == 'N/A' &&
            (comp['que_es'] ?? '')
                .toString()
                .contains('Resultado relacionado'));
    final esInfoGeneralTop = esNoEncontradoTop ||
        tipoRawTop == 'info_general' ||
        tipoRawTop == 'no_es_componente' ||
        tipoRawTop == 'no_es_electronica' ||
        (comp['aviso_no_es_componente'] == true);
    return DefaultTabController(
      length: esInfoGeneralTop
          ? 1
          : 3, // V19: info general solo tiene Info, no Soldar/Desoldar
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
            backgroundColor: Colors.white,
            title:
                Text(comp['id'], style: TextStyle(fontWeight: FontWeight.w900)),
            bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Container(
                    color: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: TabBar(
                        isScrollable: false,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicatorPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        labelColor: Colors.white,
                        unselectedLabelColor: kSlate,
                        labelStyle: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15),
                        unselectedLabelStyle: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15),
                        indicator: BoxDecoration(
                            color: kGreen,
                            borderRadius:
                                BorderRadius.all(Radius.circular(12))),
                        tabs: esInfoGeneralTop
                            ? const [
                                Tab(
                                    child: SizedBox(
                                        height: 40,
                                        child: Center(child: Text('Info'))))
                              ]
                            : const [
                                Tab(
                                    child: SizedBox(
                                        height: 40,
                                        child: Center(child: Text('Info')))),
                                Tab(
                                    child: SizedBox(
                                        height: 40,
                                        child: Center(child: Text('Soldar')))),
                                Tab(
                                    child: SizedBox(
                                        height: 40,
                                        child: Center(child: Text('Desoldar'))))
                              ])))),
        body: Builder(builder: (context) {
          // V17: Si es equipo, no muestres pinout ni temps como si fuera componente
          // V19: Si es bob esponja / maquina inventada, NO muestres Soldar/Desoldar ni lista de componentes
          final tipoRaw = (comp['tipo'] ?? '').toString().toLowerCase();
          final esNoEncontrado = tipoRaw == 'no_encontrado' ||
              (comp['aviso_no_encontrado'] == true) ||
              ((comp['manufacturer'] ?? '').toString() == 'Generico' &&
                  (comp['location'] ?? '').toString() == 'Desconocido');
          final esInfoGeneral = esNoEncontrado ||
              tipoRaw == 'info_general' ||
              tipoRaw == 'no_es_componente' ||
              tipoRaw == 'no_es_electronica' ||
              (comp['aviso_no_es_componente'] == true);
          final esDisp = !esInfoGeneral &&
              ((comp['tipo'] ?? '') == 'dispositivo' ||
                  (comp['pinout'] ?? '').toString().contains('Es un equipo'));
          final internos = (comp['componentes_internos'] as List?) ?? [];
          return Column(children: [
            Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBorder)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                                color: esDisp
                                    ? const Color(0xFFEFF6FF)
                                    : esInfoGeneral
                                        ? const Color(0xFFF1F5F9)
                                        : kLightGreen,
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(
                                esDisp
                                    ? 'EQUIPO / DISPOSITIVO'
                                    : esInfoGeneral
                                        ? 'INFO'
                                        : 'COMPONENTE',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11,
                                    color: esDisp
                                        ? Colors.blue
                                        : esInfoGeneral
                                            ? kSlate
                                            : kGreen))),
                        SizedBox(width: 8),
                        Expanded(
                            child: Text(
                                esInfoGeneral
                                    ? 'Solo info, no es para soldar'
                                    : '${comp['manufacturer']} • ${comp['location']}',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)))
                      ]),
                      SizedBox(height: 6),
                      Text(
                          esNoEncontrado
                              ? 'No encontramos nada para "${comp['id']}". Revisa que lo escribiste bien.'
                              : esInfoGeneral
                                  ? 'Solo info general. No es un componente para soldar.'
                                  : esDisp
                                      ? 'Este equipo NO se suelda directo. Se sueldan sus componentes de adentro. Abajo tienes la lista.'
                                      : 'Pinout ${comp['pinout']} • ${comp['temp_solder']}° / ${comp['temp_desolder']}°',
                          style: TextStyle(fontSize: 13)),
                      // V23: Si es info / no encontrado, NO muestres Sugerido, no hay nada que soldar
                      if (!esInfoGeneral) SizedBox(height: 8),
                      if (!esInfoGeneral)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                                color: kLightGreen,
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(
                                esDisp
                                    ? 'Sugerido: ${internos.isNotEmpty ? 'Abre un componente de abajo para ver su herramienta' : 'Destornillador + multimetro primero'}'
                                    : 'Sugerido: ${guia['tool'] ?? 'Estación 60W'}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: kGreen))),
                    ])),
            Expanded(
                child: TabBarView(children: [
              // V17 Info: si es equipo, muestra QUE es + lista de componentes internos pícable
              SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kBorder)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(esDisp ? 'QUE es este equipo' : 'QUE es',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15)),
                              SizedBox(height: 10),
                              _fila('Nombre', comp['id']),
                              if (!esInfoGeneral)
                                _fila('Fabricante', comp['manufacturer']),
                              if (!esInfoGeneral)
                                _fila('Ubicación', comp['location']),
                              if (!esDisp && !esInfoGeneral)
                                _fila('Pinout', comp['pinout']),
                              if (!esDisp && !esInfoGeneral)
                                _fila('Temp soldar', '${comp['temp_solder']}°'),
                              if (!esDisp && !esInfoGeneral)
                                _fila('Temp desoldar',
                                    '${comp['temp_desolder']}°'),
                              if (esDisp)
                                _fila('Tipo', 'Equipo - no se suelda directo'),
                              if ((comp['que_es'] ?? '').toString().isNotEmpty)
                                Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(comp['que_es'] ?? '',
                                        style: TextStyle(
                                            fontSize: 13, color: kSlate))),
                              if ((comp['que_hace'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(comp['que_hace'] ?? '',
                                        style: TextStyle(
                                            fontSize: 13, color: Colors.grey)))
                            ])),
                    if (!esInfoGeneral && esDisp && internos.isNotEmpty) ...[
                      SizedBox(height: 12),
                      Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kBorder)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // V27: Primero los que SI se sueldan, luego los que NO. Y buscador adentro de este equipo.
                                Builder(builder: (context) {
                                  // Ordenar: si se suelda primero
                                  // V30: Mezclar server + catalogo local en orden fijo, para que aunque el backend mande 5, salgan TODOS en orden.
                                  final serverInternos = [
                                    ...internos
                                        .map((e) => _enriquecerInterno(e))
                                        .where((e) => e != null)
                                        .cast<Map<String, dynamic>>()
                                  ];
                                  final ordenados = _mezclarLocales(
                                      comp['id'] ?? '', serverInternos);
                                  final f =
                                      _filtroInternos.trim().toLowerCase();
                                  final filtrados = f.isEmpty
                                      ? ordenados
                                      : ordenados
                                          .where((m) =>
                                              ('${m['nombre']} ${m['que_es']} ${m['porque_falla']}'
                                                  .toLowerCase()
                                                  .contains(f)))
                                          .toList();
                                  final nSueldan = ordenados
                                      .where((m) =>
                                          (m['temp_solder'] ?? 'N/A')
                                              .toString() !=
                                          'N/A')
                                      .length;
                                  return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            'Que componentes tiene adentro (${ordenados.length}) - ${nSueldan} si se sueldan, ${ordenados.length - nSueldan} se cambian:',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                                color: kSlate)),
                                        SizedBox(height: 4),
                                        Text(
                                            'En orden: placa primero, luego sticks, gatillos, puertos, y al final los que se cambian sin soldar.',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey)),
                                        SizedBox(height: 10),
                                        // Buscador adentro de este equipo
                                        TextField(
                                            controller: _ctrlFiltro,
                                            onChanged: (v) => setState(
                                                () => _filtroInternos = v),
                                            decoration: InputDecoration(
                                                hintText:
                                                    'Buscar adentro de este equipo... ej. RAM, fuente, placa',
                                                hintStyle: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey),
                                                prefixIcon: Icon(Icons.search,
                                                    size: 18, color: kGreen),
                                                suffixIcon: _filtroInternos
                                                        .isEmpty
                                                    ? null
                                                    : IconButton(
                                                        icon: Icon(Icons.close,
                                                            size: 18),
                                                        onPressed: () {
                                                          _ctrlFiltro.clear();
                                                          setState(() =>
                                                              _filtroInternos =
                                                                  '');
                                                        }),
                                                filled: true,
                                                fillColor:
                                                    const Color(0xFFF8FAFC),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 10),
                                                border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    borderSide: BorderSide(
                                                        color: kBorder)),
                                                enabledBorder: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    borderSide: BorderSide(color: kBorder)))),
                                        SizedBox(height: 10),
                                        if (f.isNotEmpty)
                                          Padding(
                                              padding: const EdgeInsets.only(
                                                  bottom: 8),
                                              child: Text(
                                                  filtrados.isEmpty
                                                      ? 'No hay componente que se llame "$_filtroInternos" adentro de este equipo. Prueba con RAM, fuente, placa, ventilador.'
                                                      : 'Mostrando ${filtrados.length} de ${ordenados.length} para "$_filtroInternos"',
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: filtrados.isEmpty
                                                          ? Colors.red
                                                          : kGreen,
                                                      fontWeight:
                                                          FontWeight.w700))),
                                        if (filtrados.isEmpty && f.isEmpty)
                                          Text('Sin componentes',
                                              style: TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 12)),
                                        // V28: Boton para desplegar / plegar TODOS de una vez
                                        Row(children: [
                                          Expanded(
                                              child: OutlinedButton.icon(
                                                  style: OutlinedButton.styleFrom(
                                                      foregroundColor: kGreen,
                                                      side: const BorderSide(
                                                          color: kGreen),
                                                      shape:
                                                          RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12))),
                                                  onPressed: () {
                                                    setState(() {
                                                      _todosExpandidos =
                                                          !_todosExpandidos;
                                                      _expandidos.clear();
                                                      if (_todosExpandidos) {
                                                        for (var i = 0;
                                                            i <
                                                                filtrados
                                                                    .length;
                                                            i++)
                                                          _expandidos.add(i);
                                                      }
                                                    });
                                                  },
                                                  icon: Icon(
                                                      _todosExpandidos
                                                          ? Icons.unfold_less
                                                          : Icons.unfold_more,
                                                      size: 18),
                                                  label: Text(_todosExpandidos
                                                      ? 'Plegar todos'
                                                      : 'Desplegar todos (${filtrados.length})'))),
                                        ]),
                                        SizedBox(height: 10),
                                        Text(
                                            'Picale a un componente para desplegar su info completa de soldar / desoldar y QUE es:',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey)),
                                        SizedBox(height: 8),
                                        ...filtrados
                                            .asMap()
                                            .entries
                                            .map((entry) {
                                          final idx = entry.key;
                                          final m = entry.value;
                                          final esSuelda =
                                              (m['temp_solder'] ?? 'N/A')
                                                      .toString() !=
                                                  'N/A';
                                          final toolMostrar = _toolMostrar(m);
                                          final queEs =
                                              (m['que_es'] ?? '').toString();
                                          final falla =
                                              (m['porque_falla'] ?? '')
                                                  .toString();
                                          final consejo =
                                              (m['consejo'] ?? '').toString();
                                          final abierto =
                                              _expandidos.contains(idx) ||
                                                  _todosExpandidos;
                                          return GestureDetector(
                                            onTap: () {
                                              setState(() {
                                                if (abierto) {
                                                  _expandidos.remove(idx);
                                                  _todosExpandidos = false;
                                                } else {
                                                  _expandidos.add(idx);
                                                }
                                              });
                                            },
                                            child: Container(
                                                margin: const EdgeInsets.only(
                                                    bottom: 8),
                                                padding:
                                                    const EdgeInsets.all(12),
                                                decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFF8FAFC),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    border: Border.all(
                                                        color: abierto
                                                            ? kGreen
                                                            : kBorder)),
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(children: [
                                                        Expanded(
                                                            child: Text(
                                                                m['nombre'] ??
                                                                    '',
                                                                style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w900,
                                                                    fontSize:
                                                                        13,
                                                                    color:
                                                                        kSlate))),
                                                        Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        8,
                                                                    vertical:
                                                                        2),
                                                            decoration: BoxDecoration(
                                                                color: !esSuelda
                                                                    ? const Color(
                                                                        0xFFFEF3C7)
                                                                    : kLightGreen,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                        12)),
                                                            child: Text(
                                                                !esSuelda
                                                                    ? 'No se suelda - se cambia'
                                                                    : 'Soldar ${m['temp_solder']}° / Desoldar ${m['temp_desolder']}°',
                                                                style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w900,
                                                                    fontSize:
                                                                        11,
                                                                    color: !esSuelda
                                                                        ? Colors
                                                                            .orange
                                                                        : kGreen))),
                                                        Icon(
                                                            abierto
                                                                ? Icons
                                                                    .keyboard_arrow_up
                                                                : Icons
                                                                    .keyboard_arrow_down,
                                                            size: 18,
                                                            color: kGreen)
                                                      ]),
                                                      if (!abierto)
                                                        Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    top: 4),
                                                            child: Text(
                                                                'Picale para ver QUE es y COMO soldarlo / desoldarlo',
                                                                style: TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    color: Colors
                                                                        .grey))),
                                                      if (abierto) ...[
                                                        SizedBox(height: 8),
                                                        Divider(height: 1),
                                                        SizedBox(height: 8),
                                                        Text('QUE es',
                                                            style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w900,
                                                                fontSize: 12,
                                                                color: kSlate)),
                                                        SizedBox(height: 4),
                                                        Text(
                                                            _esPlaceholder(
                                                                    queEs)
                                                                ? 'Componente de adentro de este equipo.'
                                                                : queEs,
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                color: kSlate)),
                                                        SizedBox(height: 10),
                                                        if (esSuelda) ...[
                                                          Text('COMO soldarlo',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize: 12,
                                                                  color:
                                                                      kGreen)),
                                                          SizedBox(height: 4),
                                                          Text(
                                                              'Herramienta: $toolMostrar',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Temp soldar: ${m['temp_solder']}°',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Punta: Punta C4',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Flux: AMTECH 559',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Tiempo: 8 a 15 seg, calienta pata y pad a la vez',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          SizedBox(height: 10),
                                                          Text(
                                                              'CON QUE desoldarlo',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize: 12,
                                                                  color:
                                                                      kGreen)),
                                                          SizedBox(height: 4),
                                                          Text(
                                                              'Herramienta: $toolMostrar',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Temp desoldar: ${m['temp_desolder']}°',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text('Airflow: Media',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Malla: Malla 2mm',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Precaucion: Kapton, no jales',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          Text(
                                                              'Riesgo: Levantar pad si lo calientas de mas',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          SizedBox(height: 10),
                                                        ] else ...[
                                                          Text(
                                                              'Este NO se suelda',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize: 12,
                                                                  color: Colors
                                                                      .orange)),
                                                          SizedBox(height: 4),
                                                          Text(
                                                              'Para cambiarlo: $toolMostrar',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .orange)),
                                                          SizedBox(height: 10),
                                                        ],
                                                        if (!_esPlaceholder(
                                                            falla)) ...[
                                                          Text('Falla tipica',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          SizedBox(height: 4),
                                                          Text(falla,
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          SizedBox(height: 10)
                                                        ],
                                                        if (consejo
                                                            .isNotEmpty) ...[
                                                          Text('Consejo',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w900,
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate)),
                                                          SizedBox(height: 4),
                                                          Text(consejo,
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      kSlate))
                                                        ],
                                                        // V29: Si es placa o fuente, desplegar sus chiquitos con potencias
                                                        if (_esPlaca(
                                                            m['nombre'] ??
                                                                '')) ...[
                                                          SizedBox(height: 14),
                                                          Divider(height: 1),
                                                          SizedBox(height: 10),
                                                          Builder(builder:
                                                              (context) {
                                                            final subsRaw =
                                                                (m['subcomponentes']
                                                                        as List?) ??
                                                                    [];
                                                            final subs = subsRaw
                                                                    .isNotEmpty
                                                                ? subsRaw
                                                                    .map((e) => Map<
                                                                            String,
                                                                            dynamic>.from(
                                                                        e
                                                                            as Map))
                                                                    .toList()
                                                                : _chiquitosLocales(
                                                                    m['nombre'] ??
                                                                        '',
                                                                    comp['id'] ??
                                                                        '');
                                                            return Column(
                                                                crossAxisAlignment:
                                                                    CrossAxisAlignment
                                                                        .start,
                                                                children: [
                                                                  Text(
                                                                      'Componentes chiquitos de esta placa (${subs.length}) - los esenciales:',
                                                                      style: TextStyle(
                                                                          fontWeight: FontWeight
                                                                              .w900,
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              kSlate)),
                                                                  SizedBox(
                                                                      height:
                                                                          4),
                                                                  Text(
                                                                      'Picale a uno para ver su valor, su potencia, su voltaje y COMO soldarlo / desoldarlo.',
                                                                      style: TextStyle(
                                                                          fontSize:
                                                                              11,
                                                                          color:
                                                                              Colors.grey)),
                                                                  SizedBox(
                                                                      height:
                                                                          8),
                                                                  ...subs
                                                                      .asMap()
                                                                      .entries
                                                                      .map(
                                                                          (subEntry) {
                                                                    final subIdx =
                                                                        subEntry
                                                                            .key;
                                                                    final sm =
                                                                        subEntry
                                                                            .value;
                                                                    final sKey =
                                                                        '$idx-$subIdx';
                                                                    final sAbierto =
                                                                        _expandidosChiquitos
                                                                            .contains(sKey);
                                                                    final sEsSuelda =
                                                                        (sm['temp_solder'] ?? 'N/A').toString() !=
                                                                            'N/A';
                                                                    final sPot =
                                                                        (sm['potencia'] ??
                                                                                '')
                                                                            .toString();
                                                                    final sVal =
                                                                        (sm['valor'] ??
                                                                                '')
                                                                            .toString();
                                                                    return GestureDetector(
                                                                      onTap:
                                                                          () {
                                                                        setState(
                                                                            () {
                                                                          if (sAbierto)
                                                                            _expandidosChiquitos.remove(sKey);
                                                                          else
                                                                            _expandidosChiquitos.add(sKey);
                                                                        });
                                                                      },
                                                                      child: Container(
                                                                          margin: const EdgeInsets.only(bottom: 6),
                                                                          padding: const EdgeInsets.all(10),
                                                                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: sAbierto ? kAmber : kBorder)),
                                                                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                                                            Row(children: [
                                                                              Expanded(child: Text(sm['nombre'] ?? '', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: kSlate))),
                                                                              if (sPot.isNotEmpty)
                                                                                Container(margin: const EdgeInsets.only(right: 6), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)), child: Text(sPot, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10, color: Colors.orange))),
                                                                              if (sVal.isNotEmpty)
                                                                                Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: kLightGreen, borderRadius: BorderRadius.circular(10)), child: Text(sVal, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10, color: kGreen))),
                                                                              Icon(sAbierto ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 16, color: kGreen)
                                                                            ]),
                                                                            if (!sAbierto)
                                                                              Padding(padding: const EdgeInsets.only(top: 3), child: Text('Valor: $sVal  •  Potencia: $sPot  •  Picale para ver soldar / desoldar', style: TextStyle(fontSize: 11, color: Colors.grey))),
                                                                            if (sAbierto) ...[
                                                                              SizedBox(height: 6),
                                                                              Divider(height: 1),
                                                                              SizedBox(height: 6),
                                                                              Text('QUE es', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kSlate)),
                                                                              SizedBox(height: 3),
                                                                              Text((sm['que_es'] ?? '').toString(), style: TextStyle(fontSize: 11, color: kSlate)),
                                                                              SizedBox(height: 8),
                                                                              Text('Valor / Potencia', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kSlate)),
                                                                              SizedBox(height: 3),
                                                                              Text('Valor: $sVal  •  Potencia: $sPot  •  Voltaje: ${(sm['voltaje'] ?? '').toString()}  •  Corriente: ${(sm['corriente'] ?? '').toString()}', style: TextStyle(fontSize: 11, color: kSlate)),
                                                                              SizedBox(height: 8),
                                                                              if (sEsSuelda) ...[
                                                                                Text('COMO soldarlo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kGreen)),
                                                                                Text('Herramienta: ${(sm['tool'] ?? '').toString()}  •  Temp: ${sm['temp_solder']}°  •  Punta C4  •  Flux AMTECH  •  5 a 8 seg', style: TextStyle(fontSize: 11, color: kSlate)),
                                                                                SizedBox(height: 6),
                                                                                Text('CON QUE desoldarlo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kGreen)),
                                                                                Text('Temp: ${sm['temp_desolder']}°  •  Malla 2mm  •  Airflow Media  •  Kapton', style: TextStyle(fontSize: 11, color: kSlate)),
                                                                              ] else ...[
                                                                                Text('Este NO se suelda', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: Colors.orange)),
                                                                                Text('Para cambiarlo: ${(sm['tool'] ?? '').toString()}', style: TextStyle(fontSize: 11, color: Colors.orange)),
                                                                              ],
                                                                              SizedBox(height: 8),
                                                                              if ((sm['porque_falla'] ?? '').toString().isNotEmpty) ...[
                                                                                Text('Falla tipica', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kSlate)),
                                                                                Text((sm['porque_falla'] ?? '').toString(), style: TextStyle(fontSize: 11, color: kSlate)),
                                                                                SizedBox(height: 6)
                                                                              ],
                                                                              if ((sm['consejo'] ?? '').toString().isNotEmpty) ...[
                                                                                Text('Consejo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: kSlate)),
                                                                                Text((sm['consejo'] ?? '').toString(), style: TextStyle(fontSize: 11, color: kSlate))
                                                                              ],
                                                                            ],
                                                                          ])),
                                                                    );
                                                                  }).toList(),
                                                                ]);
                                                          }),
                                                        ],
                                                      ],
                                                    ])),
                                          );
                                        }).toList(),
                                      ]);
                                }),
                              ])),
                    ],
                  ])),
              // V17 Soldar: si es equipo, no muestres COMO soldar el equipo, muestra aviso + lista
              SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: esDisp
                      ? Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAmber)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Este equipo NO se suelda directo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: kSlate)),
                                SizedBox(height: 8),
                                Text(
                                    'Lo que se suelda son sus componentes de adentro. Ve a la pestaña Info y picale a un componente de la lista, ahi si sale su temp, su herramienta y su tecnica.',
                                    style:
                                        TextStyle(fontSize: 13, color: kSlate)),
                                SizedBox(height: 8),
                                Text(
                                    'Ejemplo: en un GameSir, lo que se suelda es el Stick a 300° / 350°, no todo el control.',
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey))
                              ]))
                      : Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kBorder)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('COMO soldarlo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15)),
                                SizedBox(height: 10),
                                _fila('Herramienta',
                                    guia['tool'] ?? 'Estación 60W'),
                                _fila('Punta', guia['tip'] ?? 'Punta C4'),
                                _fila('Temp', '${comp['temp_solder']}°'),
                                _fila('Flux', guia['flux'] ?? 'AMTECH 559'),
                                _fila(
                                    'Tiempo', '${guia['time_sec'] ?? 15} seg'),
                                if ((guia['consejo'] ??
                                        comp['guia']?['consejo'] ??
                                        '')
                                    .toString()
                                    .isNotEmpty)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                          child: Text(
                                              'Consejo: ${guia['consejo'] ?? comp['guia']?['consejo']}',
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color: kSlate,
                                                  fontWeight:
                                                      FontWeight.w600))))
                              ]))),
              // V17 Desoldar: igual, aviso si es equipo
              SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: esDisp
                      ? Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAmber)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Este equipo NO se desuelda directo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: kSlate)),
                                SizedBox(height: 8),
                                Text(
                                    'Ve a Info, abre la lista de componentes y ahi sale el desoldar de cada uno: su temp, su malla, su airflow y su precaucion.',
                                    style:
                                        TextStyle(fontSize: 13, color: kSlate))
                              ]))
                      : Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: kLightGreen,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kGreen, width: 2)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('CON QUE desoldarlo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                        color: kGreen)),
                                SizedBox(height: 10),
                                _fila('Herramienta',
                                    guia['tool'] ?? 'Estación 60W + 858D'),
                                _fila('Punta', guia['tip'] ?? 'Punta C4'),
                                _fila('Temp', '${comp['temp_desolder']}°'),
                                _fila('Airflow', guia['airflow'] ?? 'Media'),
                                _fila('Malla', guia['wick'] ?? 'Malla 2mm'),
                                _fila('Precaución',
                                    guia['precaution'] ?? 'Kapton'),
                                _fila('Riesgo', guia['risk'] ?? 'Levantar pad'),
                                SizedBox(height: 8),
                                Text(
                                    'Técnica: Calentar por debajo + malla. No jalar.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                                if ((guia['consejo'] ??
                                        comp['guia']?['consejo'] ??
                                        '')
                                    .toString()
                                    .isNotEmpty)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                          child: Text(
                                              'Consejo: ${guia['consejo'] ?? comp['guia']?['consejo']}',
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color: kSlate,
                                                  fontWeight:
                                                      FontWeight.w600))))
                              ]))),
            ])),
            // V23: Si es info / no encontrado, NO hay boton Guardar ni barra de guardar, solo Ver info
            // V26: Si es equipo, NO Guardar el equipo completo, se guardan sus componentes de adentro
            if (!esInfoGeneral && !esDisp)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: kGreenDark,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16))),
                          icon: Icon(guardado ? Icons.check : Icons.download),
                          label: Text(
                              guardado
                                  ? '✓ Guardado en offline'
                                  : 'Guardar en offline',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15)),
                          onPressed: () {
                            if (guardado) {
                              onQuitar();
                            } else {
                              onGuardar();
                            }
                            Navigator.pop(context);
                          }))),
            if (esDisp)
              Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'Este equipo no se guarda completo. Abre un componente de la lista de adentro y ese si lo guardas.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                      textAlign: TextAlign.center)),
          ]);
        }),
      ),
    );
  }
}

// ================= QR LENS-LITE: limpia lo que lee la camara =================
// El QR de tu foto era https://www.vanstone.com.cn/en/ y la app lo buscaba TAL CUAL como si fuera un codigo.
// Por eso salia "No encontramos nada para https://...". Ahora:
// - Si es link, sacamos la marca o el producto, no el link completo. Ej: vanstone.com.cn/en/ -> "vanstone"
// - Si es link con codigo, sacamos el codigo. Ej: .../IRFZ44N -> "IRFZ44N"
// - Si es WiFi o tarjeta, sacamos el nombre.
// - Si es basura cortada por mal enfoque, regresamos "" para no buscar tonterias.
String limpiarQR(String crudo) {
  var t = crudo.trim();
  if (t.isEmpty) return '';
  // WiFi: WIFI:T:WPA;S:MiRed;P:123;;
  if (t.toUpperCase().startsWith('WIFI:')) {
    final m = RegExp(r'S:([^;]+)', caseSensitive: false).firstMatch(t);
    if (m != null) return m.group(1)!.trim();
  }
  // vCard: sacamos el nombre
  if (t.toUpperCase().contains('BEGIN:VCARD')) {
    final m = RegExp(r'FN:(.+)', caseSensitive: false).firstMatch(t);
    if (m != null) return m.group(1)!.trim();
  }
  // Si trae un link adentro, lo sacamos aunque venga con texto
  final link = RegExp(r'https?://[^\s]+', caseSensitive: false).firstMatch(t);
  if (link != null) {
    final urlStr = link.group(0)!;
    try {
      final uri = Uri.parse(urlStr);
      // Si el link trae ?q=, ?code=, ?product=, ese es el bueno
      for (final k in [
        'q',
        'query',
        'search',
        'code',
        'codigo',
        'product',
        'producto',
        'id',
        'item'
      ]) {
        final v = uri.queryParameters[k];
        if (v != null && v.trim().isNotEmpty) return v.trim();
      }
      // Segmentos del camino, sin /en/, /es/, .html
      final segs = uri.pathSegments
          .where((e) =>
              e.isNotEmpty &&
              !['en', 'es', 'fr', 'de', 'com', 'html', 'php', 'aspx']
                  .contains(e.toLowerCase()))
          .toList();
      if (segs.isNotEmpty) {
        var ultimo = segs.last
            .replaceAll(RegExp(r'\.(html|php|aspx)$', caseSensitive: false), '')
            .replaceAll(RegExp(r'[-_]'), ' ')
            .trim();
        // Si el ultimo tiene numero (IRFZ44N, HP Pavilion 15, BD139) o son 2+ palabras, ese es el producto
        if (RegExp(r'[0-9]').hasMatch(ultimo) ||
            ultimo.split(' ').length >= 2) {
          if (ultimo.length >= 3) return ultimo;
        }
      }
      // Si no hay producto, la marca es lo primero del dominio: vanstone.com.cn -> vanstone
      var host = uri.host.replaceAll(RegExp(r'^www\.'), '');
      final marca = host.split('.').first;
      if (marca.isNotEmpty && marca != 'com' && marca != 'www') return marca;
      return host;
    } catch (_) {
      // Si no se pudo parsear, quitamos https:// y www. y /en/
      return urlStr
          .replaceAll(RegExp(r'^https?://', caseSensitive: false), '')
          .replaceAll(RegExp(r'^www\.'), '')
          .split('/')
          .first
          .split('.')
          .first;
    }
  }
  // Si es codigo con guiones o espacios, lo dejamos tal cual pero sin basura de los lados
  return t;
}

// ================= QR / CÁMARA =================
// LENS-LITE: ya no acepta la primera cosa borrosa que ve.
// Espera a ver el MISMO codigo 2 veces seguidas, si no, no lo acepta. Asi si enfocas mal no te avienta un link cortado.
class PantallaQR extends StatefulWidget {
  const PantallaQR({super.key});
  @override
  State<PantallaQR> createState() => _PantallaQRState();
}

class _PantallaQRState extends State<PantallaQR> {
  final _scanner = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal, facing: CameraFacing.back);
  String _ultimo = '';
  int _veces = 0;
  bool _ya = false;
  bool _linterna = false;
  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    if (_ya) return;
    final code = cap.barcodes.firstOrNull?.rawValue;
    if (code == null || code.trim().isEmpty) return;
    final crudo = code.trim();
    // Si es muy corto (1-2 letras) es que enfocaste mal, ignoralo
    if (crudo.length < 3) return;
    if (crudo == _ultimo) {
      _veces++;
    } else {
      _ultimo = crudo;
      _veces = 1;
    }
    // Solo aceptamos cuando lo vemos 2 veces seguidas, asi no agarra lo borroso
    if (_veces < 2) return;
    final limpio = limpiarQR(crudo);
    if (limpio.isEmpty || limpio.length < 2) return;
    _ya = true;
    Navigator.pop(context, limpio);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text('Escanear QR / Código',
              style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            IconButton(
                icon: Icon(_linterna ? Icons.flash_on : Icons.flash_off),
                onPressed: () {
                  setState(() => _linterna = !_linterna);
                  _scanner.toggleTorch();
                })
          ]),
      body: Column(children: [
        Expanded(
            child: Stack(children: [
          MobileScanner(controller: _scanner, onDetect: _onDetect),
          // Marco para que sepas donde apuntar, como Lens
          Center(
              child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(20)))),
          Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(
                      _ultimo.isEmpty
                          ? 'Apunta al QR o código de barras dentro del cuadro'
                          : 'Leyendo: $_ultimo...',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                      textAlign: TextAlign.center))),
        ])),
        Padding(
            padding: EdgeInsets.all(16),
            child: Text(
                'Si es un componente (IRFZ44N, BD139) te da su ficha.\nSi es un equipo (HP Pavilion 15, control) te da su info.\nSi es un link (ej. vanstone.com.cn) te busco la marca, no el link completo.\nSi enfocas mal o es algo random, solo te muestro info, no invento nada.',
                textAlign: TextAlign.center)),
      ]),
    );
  }
}

// ================= CONFIGURACIÓN V41 - UNA sola vez, no duplicada =================
class PantallaConfig extends StatelessWidget {
  final ThemeMode tema;
  final double escala;
  final bool mostrarPotencias;
  final bool soloSoldables;
  final String ipActual;
  final ValueChanged<ThemeMode> onTema;
  final ValueChanged<double> onEscala;
  final ValueChanged<bool> onPotencias;
  final ValueChanged<bool> onSoloSoldables;
  final ValueChanged<String> onIp;
  final VoidCallback onVaciarGuardados;
  final VoidCallback onVaciarHistorial;
  final VoidCallback onRestablecer;
  const PantallaConfig(
      {super.key,
      required this.tema,
      required this.escala,
      required this.mostrarPotencias,
      required this.soloSoldables,
      required this.ipActual,
      required this.onTema,
      required this.onEscala,
      required this.onPotencias,
      required this.onSoloSoldables,
      required this.onIp,
      required this.onVaciarGuardados,
      required this.onVaciarHistorial,
      required this.onRestablecer});
  @override
  Widget build(BuildContext context) {
    final ctrlIp = TextEditingController(text: ipActual);
    return Scaffold(
      appBar: AppBar(title: Text('Configuración')),
      body: ListView(padding: EdgeInsets.all(16), children: [
        Text('Apariencia',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        RadioListTile<ThemeMode>(
            title: Text('Claro'),
            value: ThemeMode.light,
            groupValue: tema,
            onChanged: (v) {
              if (v != null) onTema(v);
            }),
        RadioListTile<ThemeMode>(
            title: Text('Oscuro'),
            value: ThemeMode.dark,
            groupValue: tema,
            onChanged: (v) {
              if (v != null) onTema(v);
            }),
        RadioListTile<ThemeMode>(
            title: Text('Según el sistema'),
            value: ThemeMode.system,
            groupValue: tema,
            onChanged: (v) {
              if (v != null) onTema(v);
            }),
        Divider(),
        Text('Tamaño de letra',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        RadioListTile<double>(
            title: Text('Chica'),
            value: 0.85,
            groupValue: escala,
            onChanged: (v) {
              if (v != null) onEscala(v);
            }),
        RadioListTile<double>(
            title: Text('Normal'),
            value: 1.0,
            groupValue: escala,
            onChanged: (v) {
              if (v != null) onEscala(v);
            }),
        RadioListTile<double>(
            title: Text('Grande (para proyector)'),
            value: 1.2,
            groupValue: escala,
            onChanged: (v) {
              if (v != null) onEscala(v);
            }),
        Divider(),
        Text('Vista',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        SwitchListTile(
            title: Text('Mostrar potencias de los chiquitos'),
            subtitle: Text('Ej: 0.25W en resistencias'),
            value: mostrarPotencias,
            onChanged: onPotencias),
        SwitchListTile(
            title: Text('Mostrar solo soldables'),
            subtitle: Text('Oculta los N/A como batería y carcasa'),
            value: soloSoldables,
            onChanged: onSoloSoldables),
        Divider(),
        Text('Backend',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text(
            'Pega aquí tu link de Render o tu IP local. Ej Render: https://composcan-backend.onrender.com',
            style: TextStyle(fontSize: 12, color: Colors.grey)),
        SizedBox(height: 8),
        TextField(
            controller: ctrlIp,
            decoration: InputDecoration(
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                hintText: 'https://composcan-backend.onrender.com'),
            onSubmitted: (v) => onIp(v.trim())),
        SizedBox(height: 8),
        ElevatedButton(
            onPressed: () => onIp(ctrlIp.text.trim()),
            child: Text('Guardar backend')),
        Divider(),
        Text('Datos',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ListTile(
            leading: Icon(Icons.bookmark, color: kGreen),
            title: Text('Vaciar mochila (Guardados)'),
            onTap: onVaciarGuardados),
        ListTile(
            leading: Icon(Icons.history, color: Colors.orange),
            title: Text('Vaciar historial'),
            onTap: onVaciarHistorial),
        Divider(),
        Text('App',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ListTile(
            title: Text('CompoScan V41 - Tu taller en el bolsillo'),
            subtitle: Text(
                'Buscar + categorías + dispositivos + detalle + guardados + QR')),
        ListTile(
            leading: Icon(Icons.restart_alt, color: kRed),
            title: Text('Restablecer todo'),
            subtitle: Text('Tema claro, letra normal, mostrar potencias'),
            onTap: onRestablecer),
        SizedBox(height: 30),
        Text(
            'Tip: si no hay internet, la app sola muestra "Sin internet" y usa tu biblioteca local (mochila). No necesitas picar ningún botón de WiFi.',
            style: TextStyle(fontSize: 12, color: Colors.grey)),
      ]),
    );
  }
}

// FIN V41 CORREGIDO - Sin duplicados - CompoScan completo
