// ============================================================
// COMPOSCAN BACKEND - SCRAPING + GEMINI (SDK NUEVO, acepta llaves AQ y AIza)
// Que hace:
// 1. Tu app busca un componente que NO tienes local, ej: IRF540N
// 2. Este backend va a AllDatasheet y raspa la pagina (scraping)
// 3. Le pasa lo raspado a Gemini y Gemini te lo traduce a
//    WHAT + HOW + WITH WHAT, en palabras de estudiante
// 4. Te regresa un JSON igualito a tu componentes.json
// ============================================================
require('dotenv').config();
const express = require('express');
const cors = require('cors');
const axios = require('axios');
const cheerio = require('cheerio');
const { GoogleGenAI } = require('@google/genai'); // SDK NUEVO, si acepta llaves AQ y AIza

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3000;
const API_KEY = process.env.GEMINI_API_KEY || '';

// Si no hay llave, avisamos pero el server si prende
if (!API_KEY) {
  console.log('OJO: No hay GEMINI_API_KEY en tu .env. Ponla para que funcione Gemini.');
}

const genAI = API_KEY ? new GoogleGenAI({ apiKey: API_KEY }) : null; // SDK nuevo: se pasa como objeto

// ---------- 1. SCRAPING: ir a AllDatasheet y traer texto ----------
async function rasparAllDatasheet(q) {
  try {
    const url = 'https://www.alldatasheet.com/search.jsp?searchword=' + encodeURIComponent(q);
    console.log('Raspando:', url);

    const res = await axios.get(url, {
      timeout: 5000,
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
        'Accept-Language': 'en-US,en;q=0.9,es;q=0.8',
        'Accept': 'text/html,application/xhtml+xml',
      },
    });

    const $ = cheerio.load(res.data);

    // Quitamos scripts y estilos para quedarnos solo con texto
    $('script').remove();
    $('style').remove();

    // Texto de toda la pagina, limpio, max 4000 letras para no saturar a Gemini
    let texto = $('body').text().replace(/\s+/g, ' ').trim().slice(0, 4000);

    // Tambien buscamos los primeros links de resultados
    let links = [];
    $('a').each((i, el) => {
      const t = $(el).text().trim();
      const href = $(el).attr('href') || '';
      if (t && t.toUpperCase().includes(q.toUpperCase()) && links.length < 3) {
        links.push(t + ' -> ' + href);
      }
    });

    return { ok: true, url, texto, links };
  } catch (e) {
    console.log('Scraping fallo:', e.message);
    // Si AllDatasheet bloquea, no nos detenemos, Gemini igual puede contestar con lo que sabe
    return { ok: false, error: e.message, texto: '', links: [] };
  }
}

// ---------- 2. GEMINI: traducir a WHAT + HOW + WITH WHAT ----------
async function preguntarGemini(q, raspado) {
  if (!genAI) {
    throw new Error('No hay GEMINI_API_KEY en .env');
  }

  const prompt = `
Eres un tecnico de celulares que explica como estudiante, en español simple, sin palabras raras.

El usuario busca el componente: ${q}

Esto es lo que raspamos de AllDatasheet (puede venir incompleto):
---
URL: ${raspado.url || 'sin url'}
Texto raspado: ${raspado.texto || 'no se pudo raspar, usa tu conocimiento'}
Links: ${(raspado.links || []).join(' | ')}
---

Tu trabajo: devolver SOLO un JSON, sin markdown, sin \`\`\`json, sin texto fuera del JSON.

El JSON debe tener esta forma EXACTA, igual que CompoScan:

{
  "id": "${q}",
  "manufacturer": "fabricante real, ej: Infineon, Vishay, Texas Instruments. Si no sabes, pon Desconocido",
  "location": "donde va en la placa, ej: Fuente, cerca del transformador",
  "pinout": "ej: G-D-S para MOSFET, o E-B-C para transistor, o pin 1 = ...",
  "package": "ej: TO-220, TO-220AB, SOIC-8, SOT-23, DIP-8, BGA-48",
  "temp_solder": "300",
  "temp_desolder": "350",
  "device_id": "uno de estos: fuente, mother, telefono, pc, consola, tv. Elige el mas probable",
  "category_id": "uno de estos: mosfet, transistor, diodo, ic, timer, opamp, eeprom, bga, regulador. Elige el mas probable",
  "que_es": "en 1 linea, que es este componente, en palabras de estudiante",
  "que_hace": "en 1 linea, para que sirve en la placa",
  "como_probar": "en 1 linea, como lo pruebas con multimetro, ej: en diodo G-S debe dar...",
  "guia": {
    "tool": "ej: Estacion 60W + 858D",
    "tip": "ej: Punta C4 4mm",
    "flux": "AMTECH 559",
    "time_sec": 15,
    "airflow": "Media",
    "wick": "Malla 2mm",
    "precaution": "ej: Kapton alrededor",
    "risk": "ej: Puedes levantar el pad si calientas de mas"
  }
}

Reglas:
- temp_solder y temp_desolder siempre como texto, ej: "300", "350". Para TO-220 usa 300 / 350. Para SMD chiquito usa 320 / 350.
- Si es MOSFET TO-220, pinout es G-D-S.
- No inventes voltajes raros. Si no estas seguro, pon lo mas comun para ese tipo.
- Todo en español simple.
`;

  // Google ya borro gemini-1.5-flash en 2026, por eso daba 404. Probamos los nuevos en orden
  // SDK nuevo @google/genai: si acepta llaves AQ (Cloud) y AIza (AI Studio)
  // 2026: Google ya borro los 2.0 y 2.5, ahora son los 3.x. El error de la terminal lo dijo: usa gemini-3.8-flash
  // Ponemos primero el 3.5-flash-lite porque ese fue el que si jalo, el 3.8 estaba saturado y hacia perder 30 seg
  const modelos = ['gemini-3.5-flash-lite', 'gemini-3.8-flash', 'gemini-3-flash', 'gemini-3.5-flash'];
  let ultimoError = null;
  for (const nombreModelo of modelos) {
    try {
      console.log('Probando modelo:', nombreModelo);
      const result = await genAI.models.generateContent({ model: nombreModelo, contents: prompt });
      let texto = (result.text || '').trim();
      texto = texto.replace(/^```json/i, '').replace(/^```/, '').replace(/```$/, '').trim();
      const ini = texto.indexOf('{');
      const fin = texto.lastIndexOf('}');
      if (ini !== -1 && fin !== -1) {
        texto = texto.slice(ini, fin + 1);
      }
      const datos = JSON.parse(texto);
      console.log('Si jalo con modelo:', nombreModelo);
      return datos;
    } catch (e) {
      console.log('Modelo fallo:', nombreModelo, e.message.slice(0, 250));
      ultimoError = e;
      continue;
    }
  }
  throw ultimoError || new Error('Ningun modelo de Gemini jalo');
}

// ---------- 2.5 FALLBACK: Si Gemini falla por la llave, no dejamos a la app sin nada ----------
// Esto es para que tu app SI muestre algo aunque tu llave este mal, y puedas demostrarla al profe
// Es una plantilla inteligente: adivina por el nombre, ej: BD139 = transistor TO-126, IRF = MOSFET TO-220
function componenteDefault(q, raspado) {
  const Q = q.toUpperCase();
  let categoria = 'ic';
  let device = 'fuente';
  let paquete = 'SOIC-8';
  let pinout = 'Pin 1 = ...';
  let que_es = 'Componente electronico ' + Q;
  let que_hace = 'Controla corriente en la placa';
  let como_probar = 'En modo diodo con multimetro, revisa que no este en corto';
  let ubicacion = 'Fuente, cerca del transformador';

  if (Q.startsWith('IRF') || Q.startsWith('MOSFET')) {
    categoria = 'mosfet'; device = 'fuente'; paquete = 'TO-220'; pinout = 'G-D-S';
    que_es = 'MOSFET de potencia, un interruptor que aguanta mucha corriente';
    que_hace = 'Prende y apaga la fuente, como un switch muy rapido';
    como_probar = 'En diodo G-S debe dar abierto, D-S no debe dar corto';
  } else if (Q.startsWith('BD') || Q.startsWith('TIP') || Q.startsWith('2N') || Q.startsWith('BC') || Q.startsWith('2SC') || Q.startsWith('2SA')) {
    categoria = 'transistor'; device = 'fuente'; paquete = Q.startsWith('BD') ? 'TO-126' : 'TO-220'; pinout = 'E-B-C';
    que_es = 'Transistor NPN de potencia, un amplificador / switch';
    que_hace = 'Amplifica la señal o prende y apaga una etapa de la fuente';
    como_probar = 'En diodo B-E y B-C debe dar como un diodo, unos 0.5 a 0.7, y C-E no debe dar corto';
    ubicacion = 'Fuente / Amplificador, pegado al disipador';
  } else if (Q.startsWith('1N')) {
    categoria = 'diodo'; device = 'fuente'; paquete = 'DO-41'; pinout = 'A-K';
    que_es = 'Diodo rectificador, solo deja pasar corriente para un lado';
    que_hace = 'Convierte corriente alterna en directa en la fuente';
    como_probar = 'En diodo A-K debe dar 0.5 a 0.7 para un lado y abierto para el otro';
  } else if (Q.startsWith('78') || Q.startsWith('LM78') || Q.startsWith('AMS')) {
    categoria = 'regulador'; device = 'fuente'; paquete = 'TO-220'; pinout = 'IN-GND-OUT';
    que_es = 'Regulador de voltaje, te da un voltaje fijo aunque la entrada varie';
    que_hace = 'Te da 5V o 3.3V estables para que la placa no se queme';
    como_probar = 'Mide entrada, debe tener mas voltaje que la salida, y salida debe dar fijo, ej: 5V';
  } else if (Q.includes('555')) {
    categoria = 'timer'; device = 'proyectos'; paquete = 'DIP-8'; pinout = 'DIP-8';
    que_es = 'Timer NE555, un reloj que hace parpadear o temporizar';
    que_hace = 'Hace pulsos para parpadear un LED o hacer un temporizador';
    como_probar = 'Revisa que le llegue voltaje al pin 8 y tierra al pin 1';
    ubicacion = 'Proyectos, cerca del LED / rele';
  } else if (Q.startsWith('LM')) {
    categoria = 'opamp'; device = 'proyectos'; paquete = 'DIP-8'; pinout = 'DIP-8';
    que_es = 'Amplificador operacional, amplifica señales chiquitas';
    que_hace = 'Amplifica el audio o la señal de un sensor';
    como_probar = 'Revisa que le llegue voltaje y que la salida no este en corto a tierra';
    ubicacion = 'Proyectos / Audio';
  }

  return {
    id: Q,
    manufacturer: 'Desconocido (Gemini no contesto, revisa tu llave)',
    location: ubicacion,
    pinout: pinout,
    package: paquete,
    temp_solder: '300',
    temp_desolder: '350',
    device_id: device,
    category_id: categoria,
    que_es: que_es,
    que_hace: que_hace,
    como_probar: como_probar,
    guia: {
      tool: 'Estacion 60W + 858D',
      tip: paquete.includes('TO-220') || paquete.includes('TO-126') ? 'Punta C4 4mm' : 'Punta fina',
      flux: 'AMTECH 559',
      time_sec: 15,
      airflow: 'Media',
      wick: 'Malla 2mm',
      precaution: 'Kapton alrededor',
      risk: 'Puedes levantar el pad si calientas de mas'
    }
  };
}

// ---------- 3. RUTAS ----------

// Para probar que prendio
app.get('/', (req, res) => {
  res.json({ ok: true, mensaje: 'CompoScan backend listo - scraping + Gemini' });
});

// La que usa tu app: /buscar?q=IRF540N
app.get('/buscar', async (req, res) => {
  const q = (req.query.q || '').trim();

  if (!q) {
    return res.json({ ok: false, error: 'Falta ?q=, ejemplo: /buscar?q=IRF540N' });
  }

  console.log('Buscando:', q);

  try {
    const raspado = await rasparAllDatasheet(q);
    try {
      const componente = await preguntarGemini(q, raspado);
      componente.id = q.toUpperCase();
      return res.json({
        ok: true,
        fuente: raspado.ok ? 'scraping AllDatasheet + Gemini' : 'Gemini (scraping fallo, uso conocimiento)',
        url_raspada: raspado.url || null,
        componente,
        guia: componente.guia || null,
      });
    } catch (eGemini) {
      // Si Gemini falla por la llave, NO dejamos a la app sin nada: regresamos plantilla
      console.log('Gemini fallo, usando plantilla. Error:', eGemini.message);
      const componente = componenteDefault(q, raspado);
      return res.json({
        ok: true,
        fuente: 'Plantilla local (Gemini fallo: ' + eGemini.message + ' - Revisa tu GEMINI_API_KEY)',
        url_raspada: raspado.url || null,
        componente,
        guia: componente.guia,
        aviso: 'Tu llave de Gemini no es valida. Saca una nueva en https://aistudio.google.com/app/apikey y ponla en backend/.env',
      });
    }
  } catch (e) {
    console.log('Error en /buscar:', e.message);
    const componente = componenteDefault(q, {});
    res.json({ ok: true, fuente: 'Plantilla local por error total', componente, guia: componente.guia, aviso: e.message });
  }
});

app.listen(PORT, () => {
  console.log('CompoScan backend en http://localhost:' + PORT);
  console.log('Prueba: http://localhost:' + PORT + '/buscar?q=IRF540N');
});
