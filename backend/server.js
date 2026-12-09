// @ts-nocheck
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
// Para probar que Render está prendido
app.get('/ping', (req, res) => {
  res.json({ ok: true, mensaje: 'CompoScan backend prendido' });
});

app.get('/', (req, res) => {
  res.json({ ok: true, mensaje: 'Usa /buscar?q=BD139' });
});

const PORT = process.env.PORT || 3000;
const API_KEY = process.env.GEMINI_API_KEY || '';

// ---------- V35 QR LENS-LITE: si viene un link, busca la marca, no el link ----------
// Tu QR era https://www.vanstone.com.cn/en/ y antes se buscaba TAL CUAL, por eso caia en esBasura (tiene "htt", "://", etc) y decia "No encontramos nada para https://...".
// Ahora: vanstone.com.cn/en/ -> "vanstone", .../IRFZ44N -> "IRFZ44N", .../hp-pavilion-15 -> "hp pavilion 15"
function limpiarQR(q) {
  let t = (q || '').trim();
  if (!t) return t;
  if (/^WIFI:/i.test(t)) { const m = t.match(/S:([^;]+)/i); if (m) return m[1].trim(); }
  if (/BEGIN:VCARD/i.test(t)) { const m = t.match(/FN:(.+)/i); if (m) return m[1].trim(); }
  const link = t.match(/https?:\/\/[^\s]+/i);
  if (link) {
    try {
      const u = new URL(link[0]);
      for (const k of ['q','query','search','code','codigo','product','producto','id','item']) { const v = u.searchParams.get(k); if (v && v.trim()) return v.trim(); }
      const segs = u.pathname.split('/').filter(x => x && !['en','es','fr','de','com','html','php','aspx'].includes(x.toLowerCase()));
      if (segs.length > 0) {
        let ultimo = segs[segs.length-1].replace(/\.(html|php|aspx)$/i,'').replace(/[-_]/g,' ').trim();
        if (/[0-9]/.test(ultimo) || ultimo.split(' ').length >= 2) { if (ultimo.length >= 3) return ultimo; }
      }
      let host = u.hostname.replace(/^www\./,'');
      let marca = host.split('.')[0];
      if (marca && marca !== 'com' && marca !== 'www') return marca;
      return host;
    } catch (_) {
      return link[0].replace(/^https?:\/\//i,'').replace(/^www\./,'').split('/')[0].split('.')[0];
    }
  }
  return t;
}


// Si no hay llave, avisamos pero el server si prende
if (!API_KEY) {
  console.log('OJO: No hay GEMINI_API_KEY en tu .env. Ponla para que funcione Gemini.');
}

const genAI = API_KEY ? new GoogleGenAI({ apiKey: API_KEY }) : null; // SDK nuevo: se pasa como objeto

// ---------- 1. SCRAPING: ir a AllDatasheet y traer texto ----------
// ---------- 1. SCRAPING MULTI-PAGINA: Si una te bloquea, otra si te deja ----------
// Antes solo raspabamos AllDatasheet y te daba 403. Ahora probamos 6 paginas en orden
// Si una falla, seguimos con la siguiente, no nos detenemos
async function rasparAllDatasheet(q) {
  // Lista de paginas donde buscar datasheets, de la mas facil a la mas dificil
  const fuentes = [
    { nombre: 'DatasheetCatalog', url: 'https://www.datasheetcatalog.com/search?q=' + encodeURIComponent(q) },
    { nombre: 'DatasheetsPDF', url: 'https://www.datasheetspdf.com/pdf/search.php?sSearchword=' + encodeURIComponent(q) },
    { nombre: 'AllDatasheet', url: 'https://www.alldatasheet.com/search.jsp?searchword=' + encodeURIComponent(q) },
    { nombre: 'Octopart', url: 'https://octopart.com/search?q=' + encodeURIComponent(q) },
    { nombre: 'LCSC', url: 'https://www.lcsc.com/search?q=' + encodeURIComponent(q) },
    { nombre: 'Mouser', url: 'https://www.mouser.com/c/?q=' + encodeURIComponent(q) },
  ];

  let textos = [];
  let linksBuenos = [];
  let fuentesQueJalaron = [];
  let primerUrl = fuentes[0].url;

  for (const f of fuentes) {
    try {
      console.log('Raspando:', f.nombre, f.url);
      const res = await axios.get(f.url, {
        timeout: 5000,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9,es;q=0.8',
          'Accept': 'text/html,application/xhtml+xml',
        },
      });
      const $ = cheerio.load(res.data);
      $('script').remove();
      $('style').remove();
      let texto = $('body').text().replace(/\s+/g, ' ').trim().slice(0, 2000);
      // Si la pagina si trajo algo del componente, la guardamos
      if (texto && texto.toUpperCase().includes(q.toUpperCase())) {
        console.log('Si jalo scraping en:', f.nombre, 'trajo', texto.length, 'letras');
        textos.push('[' + f.nombre + '] ' + texto);
        fuentesQueJalaron.push(f.nombre);
        // Buscamos links que tengan el nombre del componente
        $('a').each((i, el) => {
          const txt = $(el).text().trim();
          const href = $(el).attr('href') || '';
          if (txt && txt.toUpperCase().includes(q.toUpperCase()) && linksBuenos.length < 5) {
            linksBuenos.push(f.nombre + ': ' + txt + ' -> ' + href);
          }
        });
        // Si ya tenemos 2 paginas que jalaron, ya no seguimos, para no tardar mucho
        if (fuentesQueJalaron.length >= 2) {
          break;
        }
      } else {
        console.log('Scraping en', f.nombre, 'no trajo nada de', q);
      }
    } catch (e) {
      console.log('Scraping fallo en', f.nombre, ':', e.message.slice(0, 100));
      continue;
    }
  }

  const textoFinal = textos.join('\n\n---\n\n');
  if (fuentesQueJalaron.length > 0) {
    return { ok: true, url: primerUrl, texto: textoFinal, links: linksBuenos, fuentes: fuentesQueJalaron };
  } else {
    console.log('Ninguna pagina jalo scraping, Gemini va a contestar con lo que sabe');
    return { ok: false, error: 'Todas las paginas dieron 403 o vacio', texto: '', links: [], fuentes: [] };
  }
}

// ---------- 1.5 BUSCAR COMO GOOGLE: busca cualquier frase, no solo codigo ----------
// Esto es lo que hace Google: busca la frase en un buscador, agarra los primeros 5 links, y raspa cada link
// Asi si buscas "como cambiar stick PS5 drift" o "potenciometro que es" tambien jala, no solo "BD139"
async function buscarComoGoogle(q) {
  const buscadores = [
    'https://html.duckduckgo.com/html/?q=' + encodeURIComponent(q),
    'https://www.bing.com/search?q=' + encodeURIComponent(q),
  ];
  let links = [];
  for (const buscUrl of buscadores) {
    try {
      console.log('Buscando como Google en:', buscUrl.slice(0, 60));
      const res = await axios.get(buscUrl, {
        timeout: 8000,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9,es;q=0.8',
          'Accept': 'text/html,application/xhtml+xml',
        },
      });
      const $ = cheerio.load(res.data);
      // DuckDuckGo: .result__a, Bing: h2 a
      $('a.result__a, h2 a, .b_title a').each((i, el) => {
        if (links.length >= 5) return;
        let href = $(el).attr('href') || '';
        let titulo = $(el).text().trim();
        if (!href) return;
        // DuckDuckGo pone /l/?uddg= link real
        if (href.includes('uddg=')) {
          try { href = decodeURIComponent(href.split('uddg=')[1].split('&')[0]); } catch (_) {}
        }
        if (href.startsWith('http') && !href.includes('duckduckgo') && !href.includes('bing.com') && !href.includes('microsoft')) {
          links.push({ titulo, url: href });
        }
      });
      if (links.length >= 3) break; // Ya tenemos suficientes, no seguimos con Bing
    } catch (e) {
      console.log('Buscador fallo:', buscUrl.slice(0, 30), e.message.slice(0, 100));
      continue;
    }
  }
  console.log('Google encontro', links.length, 'links para', q);
  // Ahora raspa cada link que encontro Google, igual que haciamos con datasheets
  let textosGoogle = [];
  for (const l of links.slice(0, 3)) { // Solo raspamos 3 para no tardar 1 min
    try {
      console.log('Raspando link de Google:', l.titulo.slice(0, 50), l.url.slice(0, 60));
      const r = await axios.get(l.url, {
        timeout: 5000,
        headers: { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36' },
      });
      const $$ = cheerio.load(r.data);
      $$('script').remove(); $$('style').remove();
      let txt = $$('body').text().replace(/\s+/g, ' ').trim().slice(0, 1500);
      if (txt.length > 200) textosGoogle.push('[' + l.titulo + ' - ' + l.url + '] ' + txt);
    } catch (e) {
      console.log('No se pudo raspar link Google:', l.url.slice(0, 50), e.message.slice(0, 80));
      continue;
    }
  }
  return { links, texto: textosGoogle.join('\n\n---\n\n') };
}


// ---------- V19 FIX BOB ESPONJA / MAQUINA INTRIDIMENSIONAL ----------
// Antes: si no era componente, lo tratabamos como EQUIPO y le inventabamos
// placa, pantalla, fuente, 300/350. Eso confundia.
// Ahora: 3 tipos.
//  - componente: IRFZ44N, BD139, 7805, potenciometro, stick
//  - dispositivo: equipo electronico REAL: control Xbox, tele, laptop, refri
//  - info_general: NO es electronica: bob esponja, maquina intradimensional,
//    tacos, goku, etc. Aqui SI damos info de que es, pero NO inventamos
//    componentes internos, NO damos temps de soldar, NO damos guia de soldar.
function _norm(q) { return (q || '').toString().toLowerCase().trim(); }
function esPareceComponente(q) {
  const s = _norm(q);
  // Codigo tipo IRFZ44N, BD139, 2N2222, BC547, 7805, NE555, 1N4007, TO-220
  if (/[a-z]{1,4}[- ]?\d{2,4}[a-z]{0,3}\b/.test(s)) return true;
  if (/\b\d{3,4}\b/.test(s)) return true;
  if (/to-220|to-126|soic|sot-23|dip-8|bga|do-41|smd/.test(s)) return true;
  const palabrasComp = ['transistor','mosfet','diodo','resistencia','capacitor','condensador','potenciometro','potenciometro','stick','joystick','boton','bateria','bobina','rele','relay','regulador','timer','opamp','eeprom','flux','soldar','desoldar','pinout','datasheet','placa','circuito','multimetro','cautin'];
  return palabrasComp.some(w => s.includes(w));
}
function esEquipoElectronicoReal(q) {
  const s = _norm(q);
  const equipos = ['control','mando','xbox','playstation','ps5','ps4','nintendo','switch','gamesir','tele','tv','monitor','laptop','celular','telefono','tablet','refrigerador','refri','lavadora','microondas','licuadora','ventilador','consola','audifonos','bocina','amplificador','fuente de poder','motherboard','mother','pc','computadora'];
  return equipos.some(w => s.includes(w));
}

function esBasura(q) {
  // V20: Teclazo loco como "hsadjfkbkeej", "asdfgh", "qwerty", "zzzzzz"
  // No es bob esponja (eso si es una frase real), es puras letras sin sentido.
  const s = _norm(q).replace(/\s+/g, '');
  if (s.length < 4) return false;
  if (/\d/.test(s)) return false; // Si tiene numeros, puede ser codigo como IRFZ44N, no es basura
  if (esPareceComponente(q)) return false;
  if (esEquipoElectronicoReal(q)) return false;
  // Si tiene 2+ palabras, es frase real (bob esponja), no basura. La basura es 1 sola palabra pegada
  if (_norm(q).trim().split(/\s+/).length >= 2) return false;
  // Heuristica de teclado loco:
  // 1) 3 consonantes seguidas: "hsd", "jfk", "bke" -> en español no pasa
  if (/[^aeiouáéíóú]{3,}/.test(s)) return true;
  // 2) Bigramas raros que no existen en español: hs, dj, fk, bk, jk, zx, etc.
  const raros = ['hs','dj','fk','bk','jk','zx','qv','hj','kj','sf','df','gf','zb','kq','wq','xj','bke','jfk','hsd'];
  if (raros.some(b => s.includes(b))) return true;
  // 3) Muy pocas vocales: hsadjfkbkeej tiene 3 vocales de 12 letras = 25%
  const vocales = (s.match(/[aeiouáéíóú]/g) || []).length;
  if (s.length >= 7 && vocales / s.length < 0.32) return true;
  // 4) Patrones de teclado
  if (['asdf','qwerty','zxcv','hsad','jfk','asdfgh','zzzz','xxxx'].some(p => s.includes(p))) return true;
  // 5) V23: Teclazo con vocales metidas como jeoifjewifej - parece palabra pero es puro azar
  // Tiene muchas letras raras j,k,w,x,z,q,y juntas y no es palabra de taller
  const raras = (s.match(/[jkwxzqy]/g) || []).length;
  if (s.length >= 9 && raras >= 3) return true;
  // Secuencias que no existen en español: jeo, jew, eji, ife, fej, oif, ewi, wif
  if (['jeo','jew','eji','ife','fej','oif','ewi','wif','eji','jewi','oifj'].some(p => s.includes(p))) return true;
  // La j aparece 2+ veces en una palabra de 9+ letras, en español casi no pasa (excepto jaja, jj)
  if (s.length >= 9 && (s.match(/j/g) || []).length >= 2 && (s.match(/f/g) || []).length >= 1) return true;
  return false;
}
function respuestaNoEncontrado(q) {
  return {
    id: q,
    manufacturer: 'No encontrado',
    location: 'N/A',
    pinout: 'N/A - No se encontro nada',
    package: 'N/A',
    temp_solder: 'N/A',
    temp_desolder: 'N/A',
    device_id: 'proyectos',
    category_id: 'no_encontrado',
    tipo: 'no_encontrado',
    componentes_internos: [],
    que_es: 'No encontramos nada para "' + q + '". Parece que fue un teclazo o el codigo esta mal escrito.',
    que_hace: 'Revisa que lo escribiste bien. Busca un codigo como IRFZ44N, 7805, BD139, o el nombre del componente, como potenciometro, stick, transistor.',
    como_probar: 'No hay nada que probar porque no se encontro ningun componente.',
    guia: { tool: 'N/A - No se encontro nada', tip: 'N/A', flux: 'N/A', time_sec: 0, airflow: 'N/A', wick: 'N/A', precaution: 'No intentes soldar algo que no existe', risk: 'Nada que soldar' },
    aviso_no_es_componente: true,
    aviso_no_encontrado: true
  };
}
function esNoElectronica(q) {
  const s = _norm(q);
  // Si parece componente o equipo electronico real, NO es no-electronica
  if (esPareceComponente(q)) return false;
  if (esEquipoElectronicoReal(q)) return false;
  // Si tiene 2+ palabras y ninguna es electronica, y no tiene numeros de codigo, es info general
  // Ej: bob esponja, maquina intradimensional deid, tacos, mi ex, goku
  // Tambien palabras claramente no-electronicas
  const noElec = ['bob esponja','patricio','calamardo','arenita','cangrejo','plankton','gary','intradimensional','intridimensional','deid','rick','morty','goku','naruto','pikachu','pokemon','minecraft','fortnite','tacos','torta','pizza','novia','ex','profesor','escuela','futbol','perro','gato','dinosaurio','fantasma','alien','ovni','magia','superheroe','batman','spiderman','barbie'];
  if (noElec.some(w => s.includes(w))) return true;
  // Regla general: si son 2 palabras o mas, sin numeros, sin palabra electronica -> info general
  // Esto cubre "maquina intradimensional", "bob esponja", "que es un taco"
  const palabras = s.split(/\s+/).filter(Boolean);
  if (palabras.length >= 2 && !/\d/.test(s)) return true;
  // Una sola palabra rara sin numeros y sin ser electronica, ej: "bobesponja", "deid"
  if (palabras.length === 1 && s.length >= 3 && !esPareceComponente(q)) {
    // Si no es equipo real y no es componente, lo tratamos como info general para no inventar
    // Pero ojo: "tele", "refri" ya estan en equipo real, no caen aqui
    return true;
  }
  return false;
}
function respuestaInfoGeneral(q) {
  return {
    id: q,
    manufacturer: 'Solo info',
    location: 'N/A',
    pinout: 'N/A - No tiene pinout, no es un componente',
    package: 'N/A',
    temp_solder: 'N/A',
    temp_desolder: 'N/A',
    device_id: 'proyectos',
    category_id: 'info_general',
    tipo: 'info_general',
    componentes_internos: [],
    que_es: 'Solo info general sobre "' + q + '". No es un componente para soldar.',
    que_hace: 'No es para reparar ni soldar. Si buscas reparar algo, busca un codigo como IRFZ44N o 7805.',
    como_probar: 'No se prueba con multimetro porque no es un componente. Busca el codigo del componente que si quieres reparar.',
    guia: { tool: 'N/A - No se suelda', tip: 'N/A', flux: 'N/A', time_sec: 0, airflow: 'N/A', wick: 'N/A', precaution: 'No intentes soldarlo, no es electronica', risk: 'Nada que soldar' },
    aviso_no_es_componente: true
  };
}


// ---------- V24: TABLA DE TEMPERATURAS REALES POR PAQUETE ----------
// Antes todo era 300 / 350 parejo, y eso esta mal.
// Cada paquete roba calor diferente: TO-220 tiene pestaña grande de metal, SMD chiquito se quema rapido.
function guiaRealPara({ paquete = '', categoria = '', id = '', nombre = '' }) {
  const P = (paquete || '').toUpperCase();
  const C = (categoria || '').toLowerCase();
  const N = (nombre || id || '').toLowerCase();
  if (N.includes('potenciometro') || N.includes('stick') || N.includes('joystick') || C === 'stick' || C === 'potenciometro') {
    return { temp_solder: '300', temp_desolder: '330', tool: 'Estación 60W + malla', tip: 'Punta C4 4mm', flux: 'AMTECH 559', time_sec: 6, airflow: 'Baja', wick: 'Malla 2mm', precaution: 'Kapton alrededor, el plastico se derrite', risk: 'Si te pasas de 330° derrites el plastico y ya no sirve', consejo: 'El stick y el potenciometro son de plastico, por eso van a 300°, no a 350°. Calienta solo 5-6 seg por pata, si huele a plastico ya te pasaste. Limpia el flux con alcohol al final.' };
  }
  if (P.includes('TO-220') || P.includes('TO-126') || P.includes('TO-247') || C === 'mosfet' || C === 'regulador') {
    return { temp_solder: '330', temp_desolder: '360', tool: 'Estación 60W + 858D', tip: 'Punta C4 4mm + Boquilla 10mm', flux: 'AMTECH 559', time_sec: 12, airflow: 'Media', wick: 'Malla 2mm', precaution: 'Kapton alrededor + quita el disipador primero', risk: 'Si calientas de mas levantas el pad, el TO-220 aguanta pero la placa no', consejo: 'El TO-220 tiene una pestaña grande de metal que roba calor, por eso necesita 330° para soldar y 360° para desoldar. Con 300° no se derrite bien y queda soldadura fria, se ve opaca y se despega. Calienta la pata Y el pad a la vez, no solo la pata.' };
  }
  if (P.includes('TO-92') || P.includes('DO-41') || P.includes('DO-15') || C === 'diodo') {
    return { temp_solder: '300', temp_desolder: '330', tool: 'Estación 60W', tip: 'Punta fina C1 1mm', flux: 'AMTECH 559', time_sec: 6, airflow: 'Baja', wick: 'Malla 1.5mm', precaution: 'No lo agarres con la mano, quema', risk: 'Si lo tienes mas de 6 seg se quema por dentro aunque por fuera se vea bien', consejo: 'Este es chiquito y se calienta rapido, por eso va a 300° y solo 5-6 seg por pata. Si tardas mucho, el diodo o transistor se daña por dentro aunque no se vea. Suelda rapido y deja que enfrie solo, no le soples.' };
  }
  if (P.includes('DIP')) {
    return { temp_solder: '310', temp_desolder: '340', tool: 'Estación 60W + malla', tip: 'Punta C2 2mm', flux: 'AMTECH 559', time_sec: 8, airflow: 'Baja', wick: 'Malla 2mm', precaution: 'Suelda una esquina y luego la otra para que quede derecho', risk: 'Si puenteas 2 pines, no le eches mas soldadura, pasa malla', consejo: 'Para DIP suelda primero un pin de cada esquina para que el chip quede derecho, luego los demas. Si se te puentean 2 pines, no le eches mas soldadura, limpia con malla y flux y vuelve a intentar. 310° es suficiente, a 350° levantas los pads.' };
  }
  if (P.includes('SOIC') || P.includes('SOT-23') || P.includes('SOT') || P.includes('0805') || P.includes('1206') || P.includes('0603') || C === 'smd' || C === 'opamp') {
    return { temp_solder: '320', temp_desolder: '350', tool: 'Estación 60W + 858D aire', tip: 'Punta fina + Boquilla 8mm', flux: 'AMTECH 559 generoso', time_sec: 8, airflow: 'Media', wick: 'Malla 1.5mm', precaution: 'Mucho flux, el flux es el que hace que corra la soldadura', risk: 'Sin flux te queda bola y no pega', consejo: 'Para SMD el truco no es mas calor, es mas flux. Echale flux generoso y la soldadura corre sola a 320°. Si le echas aire directo sin flux, vuelas el componente. Para desoldar usa aire a 350° y pinzas, no jales.' };
  }
  if (P.includes('BGA') || P.includes('QFN') || P.includes('QFP') || C === 'bga') {
    return { temp_solder: '340', temp_desolder: '380', tool: '858D + precalentador por abajo', tip: 'Boquilla 12mm', flux: 'AMTECH 559 + flux en pasta', time_sec: 20, airflow: 'Media-alta', wick: 'Malla 2mm + flux', precaution: 'Precalienta la placa por abajo, nunca solo por arriba', risk: 'Si calientas solo por arriba levantas pads y doblas la placa', consejo: 'El BGA no se suelda con cautin solo, necesita aire caliente y precalentar la placa por abajo. Si le das solo por arriba, la placa se dobla y levantas pads. Ve despacio, 340° para soldar y 380° con precalentador para desoldar, y deja que enfrie solo.' };
  }
  if (N.includes('usb') || N.includes('puerto') || N.includes('conector') || C.includes('puerto')) {
    return { temp_solder: '320', temp_desolder: '360', tool: '858D + Estación 60W', tip: 'Boquilla 10mm + Punta C4', flux: 'AMTECH 559', time_sec: 10, airflow: 'Media', wick: 'Malla 2mm', precaution: 'Kapton alrededor, hay plastico cerca', risk: 'La carcasa de metal roba calor, con cautin solo no sale', consejo: 'El USB-C tiene la carcasa de metal que roba mucho calor, por eso para desoldar va a 360° con aire, con cautin solo no sale y vas a forzar el pad. Limpia bien los pines viejos con malla antes de poner el nuevo.' };
  }
  if (N.includes('capacitor') || N.includes('condensador') || C === 'capacitor') {
    return { temp_solder: '300', temp_desolder: '330', tool: 'Estación 60W', tip: 'Punta C4 4mm', flux: 'AMTECH 559', time_sec: 8, airflow: 'Baja', wick: 'Malla 2mm', precaution: 'Fijate en la polaridad, la rayita es negativo', risk: 'Si lo pones al reves explota al prender', consejo: 'El capacitor tiene polaridad, la rayita blanca es negativo. Si lo pones al reves, al prender truena. Suelda a 300° max 8 seg, si lo calientas mucho se seca por dentro y ya no filtra.' };
  }
  if (C === 'transistor' || C === 'ic' || C === 'timer' || C === 'eeprom') {
    return { temp_solder: '310', temp_desolder: '340', tool: 'Estación 60W + malla', tip: 'Punta C2 2mm', flux: 'AMTECH 559', time_sec: 8, airflow: 'Baja', wick: 'Malla 2mm', precaution: 'Descarga estatica, toca tierra antes', risk: 'La estatica lo puede matar sin que se vea', consejo: 'Antes de tocar un IC, toca algo de metal para quitarte la estatica, un toque te lo puede matar sin que se vea quemado. Suelda a 310°, no a 350°, y no dejes el cautin pegado mas de 8 seg por pin.' };
  }
  return { temp_solder: '310', temp_desolder: '340', tool: 'Estación 60W + 858D', tip: 'Punta C2 2mm', flux: 'AMTECH 559', time_sec: 10, airflow: 'Media', wick: 'Malla 2mm', precaution: 'Kapton alrededor', risk: 'Si calientas de mas levantas el pad', consejo: 'Calienta la pata y el pad a la vez, no solo la soldadura. Si la soldadura queda opaca y con bolitas es soldadura fria, vuelve a calentar con flux. Limpia el flux con alcohol al final para que no se sulfate.' };
}
function aplicarGuiaReal(comp) {
  if (!comp || comp.tipo === 'info_general' || comp.tipo === 'no_encontrado') return comp;
  const g = guiaRealPara({ paquete: comp.package, categoria: comp.category_id, id: comp.id, nombre: comp.id });
  const esGenerica = (comp.temp_solder === '300' && comp.temp_desolder === '350') || !comp.temp_solder || comp.temp_solder === 'N/A';
  if (esGenerica && comp.tipo !== 'dispositivo') {
    comp.temp_solder = g.temp_solder;
    comp.temp_desolder = g.temp_desolder;
  }
  if (comp.tipo !== 'dispositivo') {
    comp.guia = { ...(comp.guia || {}), tool: g.tool, tip: g.tip, flux: g.flux, time_sec: g.time_sec, airflow: g.airflow, wick: g.wick, precaution: g.precaution, risk: g.risk, consejo: g.consejo };
  }
  if (Array.isArray(comp.componentes_internos)) {
    comp.componentes_internos = normalizarInternos(comp.componentes_internos);
    comp.componentes_internos = comp.componentes_internos.map((it) => {
      if (it.temp_solder === 'N/A') {
        it.consejo = it.nombre && it.nombre.includes('Bateria') ? 'La bateria no se suelda directo, se cambia el conector. Si la calientas se infla y es peligroso.' : (it.nombre && (it.nombre.includes('Boton') || it.nombre.includes('Membrana')) ? 'Los botones no se sueldan, se limpian con alcohol y cotonete. Si no responde, cambia la goma.' : 'Este no se suelda, se cambia o se limpia.');
        return it;
      }
      const gg = guiaRealPara({ paquete: '', categoria: '', id: it.nombre, nombre: it.nombre });
      const esGen = (it.temp_solder === '300' && it.temp_desolder === '350') || !it.temp_solder;
      if (esGen) { it.temp_solder = gg.temp_solder; it.temp_desolder = gg.temp_desolder; }
      it.consejo = gg.consejo;
      return it;
    });
  }
  return comp;
}


// ---------- V26: BLINDAJE INTERNOS + MODELOS REALES TIPO MERCADO LIBRE ----------
// V26 FIX CRASH: Gemini a veces manda componentes_internos como ["Compresor hermetico", "Relay..."] (strings)
// y Flutter hace Map.from(it as Map) y truena con "type String is not a subtype of Map".
// Esta funcion convierte cualquier string a objeto, siempre.
function sinAcentos(str) {
  return (str || '').toString().toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
}
function enriquecerInterno(it) {
  // V28: Gemini a veces manda {componente: "Stick", ...} o {name: "Stick"} o {nombre: "Componente"} sin nombre real.
  // Leemos TODOS los campos posibles, y si queda "Componente" generico, lo marcamos para que se reemplace por catalogo.
  let nombre = '', que_es = '', temp_solder = 'N/A', temp_desolder = 'N/A', tool = '', porque_falla = '', consejo = '';
  if (typeof it === 'string') {
    nombre = it.trim();
  } else if (it && typeof it === 'object') {
    nombre = (it.nombre || it.name || it.componente || it.pieza || it.titulo || it.item || it.id || '').toString().trim();
    // Si nombre es "Componente" generico pero que_es trae el nombre real, usamos que_es como nombre
    que_es = (it.que_es || it.descripcion || it.description || it.queEs || '').toString();
    // Si nombre es generico y que_es es corto y parece nombre (ej "Stick izquierdo"), usalo como nombre
    if ((nombre === '' || nombre.toLowerCase() === 'componente') && que_es && que_es.length < 60 && !que_es.toLowerCase().includes('componente de adentro')) {
      // Solo si que_es no es una oracion larga
      if (que_es.split(' ').length <= 5) { nombre = que_es; que_es = ''; }
    }
    temp_solder = it.temp_solder != null ? String(it.temp_solder) : (it.tempSoldar != null ? String(it.tempSoldar) : 'N/A');
    temp_desolder = it.temp_desolder != null ? String(it.temp_desolder) : (it.tempDesoldar != null ? String(it.tempDesoldar) : 'N/A');
    tool = (it.tool || it.herramienta || '').toString();
    porque_falla = (it.porque_falla || it.falla || it.falla_tipica || '').toString();
    consejo = (it.consejo || it.tip || '').toString();
  } else {
    nombre = String(it);
  }
  if (!nombre || nombre.toLowerCase() === 'componente') {
    // Marcamos como generico, el que llama lo va a tirar y poner catalogo real
    return { nombre: 'Componente', que_es: '', temp_solder: 'N/A', temp_desolder: 'N/A', tool: '', porque_falla: '', consejo: '', __generico: true };
  }
  const N = sinAcentos(nombre);
  const esPlaceholderQue = !que_es || que_es === 'Componente de adentro' || que_es === 'Componente de adentro de este equipo';
  const esPlaceholderFalla = !porque_falla || porque_falla === 'Falla tipica' || porque_falla === 'Falla tipica: Falla tipica';
  // Info real por nombre, SIN ACENTOS para que "Batería" y "Tarjeta madre" si entren
  if (N.includes('procesador') || N.includes('ryzen') || N.includes('intel') || N.includes('cpu') || N.includes('core i')) {
    if (esPlaceholderQue) que_es = 'Cerebro de la PC, va en socket en la placa madre, no se suelda, se cambia quitando el cooler.';
    if (esPlaceholderFalla) porque_falla = 'PC no prende, se apaga sola, se calienta mucho';
    if (!consejo) consejo = 'No lo sueldes. Va en socket: abre la palanca, levantalo con cuidado, no toques los pines. Usa pulsera antiestatica.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador + pulsera antiestatica';
  } else if (N.includes('tarjeta grafica') || N.includes('grafica') || N.includes('rtx') || N.includes('gtx') || N.includes('gpu')) {
    if (esPlaceholderQue) que_es = 'Da la imagen, va en slot PCIe, no se suelda directo, se saca quitando el seguro y el tornillo.';
    if (esPlaceholderFalla) porque_falla = 'Sin imagen, rayas, ventilador a tope';
    if (!consejo) consejo = 'No la sueldes. Se cambia quitando el seguro PCIe. Si es solo ventilador, ese si se puede cambiar.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador + pulsera antiestatica';
  } else if (N.includes('ram') || N.includes('memoria')) {
    if (esPlaceholderQue) que_es = 'Memoria temporal, va en slot, se saca abriendo las pestañas de los lados.';
    if (esPlaceholderFalla) porque_falla = 'Pantalla azul, no prende, pita al encender';
    if (!consejo) consejo = 'No se suelda. Se saca abriendo las pestañas. Limpia los contactos con borrador suave, no con lija.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Pulsera antiestatica';
  } else if (N.includes('ssd') || N.includes('disco') || N.includes('nvme') || N.includes('hdd')) {
    if (esPlaceholderQue) que_es = 'Disco donde va Windows, va en M.2 con tornillito o en SATA con cable.';
    if (esPlaceholderFalla) porque_falla = 'Windows lento, no arranca, no lo detecta';
    if (!consejo) consejo = 'No se suelda. Se cambia quitando el tornillo M.2. Clona antes de cambiarlo si puedes.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador chico';
  } else if (N.includes('placa madre') || N.includes('tarjeta madre') || N.includes('motherboard') || N.includes('tarjeta main') || N.includes('main board') || N.includes('placa base') || N.includes('mainboard') || N.includes('placa pcb') || N.includes('placa') || N.includes('tarjeta') && N.includes('madre')) {
    if (esPlaceholderQue) que_es = 'Base donde va todo conectado: procesador, RAM, GPU, SSD y fuente. Es la placa principal del equipo.';
    if (esPlaceholderFalla) porque_falla = 'No prende nada, no da video, no carga';
    if (!consejo) consejo = 'Esta SI se suelda. Revisa primero capacitores inflados y fusible, a veces solo es eso. Va a 310° / 340° con malla.';
    temp_solder = '310'; temp_desolder = '340'; tool = 'Estacion 60W + malla';
  } else if (N.includes('fuente') || N.includes('poder') || N.includes('psu')) {
    if (esPlaceholderQue) que_es = 'Convierte 110V a 12V/5V/3.3V para todo el equipo.';
    if (esPlaceholderFalla) porque_falla = 'No prende, se apaga, huele a quemado';
    if (!consejo) consejo = 'Cuidado: la fuente guarda carga. No la abras si no sabes. Primero prueba con otra fuente.';
    temp_solder = '300'; temp_desolder = '350'; tool = 'Estacion 60W + malla';
  } else if (N.includes('ventilador') || N.includes('cooler') || N.includes('disipador') || N.includes('fan')) {
    if (esPlaceholderQue) que_es = 'Enfria el procesador o el gabinete, va con tornillos, no soldado.';
    if (esPlaceholderFalla) porque_falla = 'Hace ruido, no gira, se calienta';
    if (!consejo) consejo = 'No se suelda, se cambia con destornillador. Limpia el polvo antes de cambiarlo.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador';
  } else if (N.includes('compresor')) {
    if (esPlaceholderQue) que_es = 'Motor que comprime el gas y hace el frio, es el corazon del refri.';
    if (esPlaceholderFalla) porque_falla = 'No enfria, hace clic';
    if (!consejo) consejo = 'El compresor no se suelda, se cambia completo. Si hace clic, revisa el relay PTC primero.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Llave + multimetro';
  } else if (N.includes('relay') || N.includes('ptc')) {
    if (esPlaceholderQue) que_es = 'Arranca el compresor, es una pastillita negra al lado del compresor.';
    if (esPlaceholderFalla) porque_falla = 'Hace clic y no arranca';
    if (!consejo) consejo = 'No se suelda, se quita a presion y se pone otro.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador + multimetro';
  } else if (N.includes('termostato')) {
    if (esPlaceholderQue) que_es = 'Detecta la temperatura y prende/apaga el compresor.';
    if (esPlaceholderFalla) porque_falla = 'No enfria o congela todo';
    if (!consejo) consejo = 'Va a 300°, no lo calientes mas de 8 seg.';
    temp_solder = '300'; temp_desolder = '330'; tool = 'Cautin 60W';
  } else if (N.includes('bateria') || N.includes('pila') || N.includes('cmos') || N.includes('ion de litio')) {
    if (esPlaceholderQue) que_es = 'Bateria recargable de ion de litio, guarda energia para el equipo. Se cambia, no se suelda directo.';
    if (esPlaceholderFalla) porque_falla = 'No carga, se infla, se apaga aunque marque bateria, pierde fecha';
    if (!consejo) consejo = 'No se suelda directo, se cambia el conector o la pila. Si esta inflada, no la piques, cambiala con cuidado.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador + multimetro';
  } else if (N.includes('usb') || N.includes('puerto') || N.includes('conector') || N.includes('hdmi') || N.includes('cargador')) {
    if (esPlaceholderQue) que_es = 'Puerto donde entra carga o video, si se suelda, es con aire caliente.';
    if (esPlaceholderFalla) porque_falla = 'No carga, cable flojo, no detecta';
    if (!consejo) consejo = 'Va a 320° / 360° con aire, con cautin solo no sale bien. Usa malla y flux.';
    temp_solder = '320'; temp_desolder = '360'; tool = 'Estacion 858D + malla';
  } else if (N.includes('stick') || N.includes('joystick') || N.includes('palanca')) {
    if (esPlaceholderQue) que_es = 'Potenciometro que detecta movimiento, es lo que mas falla por drift en controles.';
    if (esPlaceholderFalla) porque_falla = 'Drift, se mueve solo, no llega a una esquina';
    if (!consejo) consejo = 'Va a 300°, es plastico, si lo calientas a 350° lo derrites. Usa malla y flux.';
    temp_solder = '300'; temp_desolder = '330'; tool = 'Estacion 60W + malla';
  } else if (N.includes('boton') || N.includes('membrana') || N.includes('d-pad') || N.includes('cruceta') || N.includes('tecla')) {
    if (esPlaceholderQue) que_es = 'Botones de goma o membrana, no se sueldan, se limpian o se cambian.';
    if (esPlaceholderFalla) porque_falla = 'No responde, se queda pegado, hay que apretar fuerte';
    if (!consejo) consejo = 'No se suelda, se limpia con alcohol. Si la membrana esta rota, se cambia la membrana.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador + alcohol';
  } else if (N.includes('gatillo') || N.includes('trigger') || N.includes('lt') || N.includes('rt')) {
    if (esPlaceholderQue) que_es = 'Gatillo con potenciometro, detecta cuanto lo aprietas.';
    if (esPlaceholderFalla) porque_falla = 'No responde, se queda pegado, no llega al 100%';
    if (!consejo) consejo = 'Va a 300°, revisa el potenciometro con multimetro antes de cambiarlo.';
    temp_solder = '300'; temp_desolder = '330'; tool = 'Estacion 60W + malla';
  } else if (N.includes('motor') || N.includes('vibracion') || N.includes('rumble')) {
    if (esPlaceholderQue) que_es = 'Motorcito que hace vibrar el control, va con cables, no se suelda la carcasa.';
    if (esPlaceholderFalla) porque_falla = 'No vibra, vibra todo el tiempo';
    if (!consejo) consejo = 'No se suelda el motor, se cambian sus cables. Revisa que no este atorado.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador';
  } else if (N.includes('teclado') || N.includes('keyboard')) {
    if (esPlaceholderQue) que_es = 'Teclado completo, va con flex, no se suelda tecla por tecla.';
    if (esPlaceholderFalla) porque_falla = 'Teclas no responden, se repiten';
    if (!consejo) consejo = 'No se suelda, se cambia el flex o el teclado completo. Limpia con aire comprimido.';
    temp_solder = 'N/A'; temp_desolder = 'N/A'; tool = 'Destornillador';
  } else if (N.includes('pantalla') || N.includes('display') || N.includes('flex')) {
    if (esPlaceholderQue) que_es = 'Pantalla o cable flex que lleva imagen y datos, va con conector.';
    if (esPlaceholderFalla) porque_falla = 'Sin imagen, rayas, parpadea';
    if (!consejo) consejo = 'El flex no se suelda, se cambia. Limpia el conector con alcohol antes de cambiarlo.';
    temp_solder = '300'; temp_desolder = '330'; tool = 'Estacion 60W + malla';
  } else if (N.includes('bocina') || N.includes('parlante') || N.includes('altavoz') || N.includes('speaker')) {
    if (esPlaceholderQue) que_es = 'Bocina que da sonido, va con cables soldados a la placa.';
    if (esPlaceholderFalla) porque_falla = 'No suena, suena ronco';
    if (!consejo) consejo = 'Va a 300°, son cables delgaditos, no los calientes de mas.';
    temp_solder = '300'; temp_desolder = '330'; tool = 'Cautin 60W';
  } else if (N.includes('giroscopio') || N.includes('giroscopo') || N.includes('acelerometro') || N.includes('sensor de movimiento')) {
    if (esPlaceholderQue) que_es = 'Sensor que detecta movimiento y giro, va soldado en la placa como un chip SMD.';
    if (esPlaceholderFalla) porque_falla = 'No responde al movimiento, se mueve solo, vibra raro';
    if (!consejo) consejo = 'Va a 310°, es SMD chiquito, usa aire caliente con cuidado, no lo calientes mas de 8 seg.';
    temp_solder = '310'; temp_desolder = '340'; tool = 'Estacion 858D + malla';
  } else if (N.includes('bluetooth') || N.includes('wifi') || N.includes('antena') || N.includes('modulo')) {
    if (esPlaceholderQue) que_es = 'Modulo que da Bluetooth / WiFi, va soldado o en socket en la placa.';
    if (esPlaceholderFalla) porque_falla = 'No conecta, se desconecta solo';
    if (!consejo) consejo = 'Va a 310°, tiene componentes chiquitos, usa aire caliente con cuidado.';
    temp_solder = '310'; temp_desolder = '340'; tool = 'Estacion 858D + malla';
  } else if (N.includes('capacitor') || N.includes('resistencia') || N.includes('transistor') || N.includes('diodo') || N.includes('fusible') || N.includes('bobina')) {
    if (esPlaceholderQue) que_es = 'Componente chiquito en la placa que filtra, limita o protege.';
    if (esPlaceholderFalla) porque_falla = 'No prende, se calienta, huele a quemado';
    if (!consejo) consejo = 'Va a 310° / 340°, usa malla y no lo calientes mas de 8 seg.';
    temp_solder = '310'; temp_desolder = '340'; tool = 'Estacion 60W + malla';
  }
  // Si despues de todo sigue sin que_es, dejamos un que_es generico pero con nombre real, no "Componente"
  if (esPlaceholderQue && !que_es) que_es = 'Componente de adentro de ' + nombre + '.';
  if (esPlaceholderFalla && !porque_falla) porque_falla = '';
  // V28 FIX: Si es N/A, NUNCA Estacion. Si es soldable, NUNCA Destornillador solo.
  const esSuelda = temp_solder !== 'N/A' && temp_solder !== '' ;
  if (!esSuelda) {
    temp_solder = 'N/A'; temp_desolder = 'N/A';
    if (/estacion|cautin|858|malla|punta|flux/i.test(tool)) tool = 'Destornillador + pulsera antiestatica';
    if (!tool) tool = 'Destornillador + multimetro';
  } else {
    if (!tool) tool = 'Estacion 60W + malla';
  }
  // V29: Si es placa o fuente, le colgamos sus chiquitos con potencias
  let subcomponentes = [];
  const _N = sinAcentos(nombre);
  if (_N.includes('placa') || _N.includes('tarjeta madre') || _N.includes('motherboard') || _N.includes('main') || _N.includes('pcb') || _N.includes('fuente')) {
    subcomponentes = componentesChiquitos(nombre, '');
  }
  return { nombre, que_es, temp_solder, temp_desolder, tool, porque_falla, consejo, subcomponentes };
}
function ordenarInternos(lista) {
  // V27: Primero los que SI se sueldan, luego los que NO. Asi ves rapido que si puedes soldar.
  if (!Array.isArray(lista)) return [];
  const sueldan = [], noSueldan = [];
  for (const it of lista) {
    const t = (it.temp_solder || '').toString();
    if (t !== 'N/A' && t !== '') sueldan.push(it); else noSueldan.push(it);
  }
  return [...sueldan, ...noSueldan];
}
function normalizarInternos(lista) {
  if (!Array.isArray(lista)) return [];
  let norm = lista.map((it) => enriquecerInterno(it));
  // V28: Si Gemini mando 5x "Componente" sin nombre, esos no sirven, los tiramos. El que llama pone catalogo real.
  norm = norm.filter((x) => !x.__generico);
  return ordenarInternos(norm);
}
function componentesChiquitos(nombrePlaca, equipoQ) {
  // V29: Los chiquitos de la placa, los esenciales: con valor, potencia, voltaje, corriente.
  // Ejemplo: Resistencia 10k 1/4W, Capacitor 470uF 16V, MOSFET IRFZ44N 94W 49A.
  const N = sinAcentos(nombrePlaca || '');
  const Q = sinAcentos(equipoQ || '');
  const esPlaca = N.includes('placa') || N.includes('tarjeta madre') || N.includes('motherboard') || N.includes('main') || N.includes('pcb') || N.includes('tarjeta');
  const esFuente = N.includes('fuente') || N.includes('poder');
  const esControlPlaca = Q.includes('gamesir') || Q.includes('control') || Q.includes('mando');
  if (esFuente) {
    return [
      { nombre: 'Capacitor electrolitico 470uF 400V', valor: '470uF', potencia: 'Alta', voltaje: '400V', corriente: '2A', que_es: 'Filtra la corriente de entrada, es el mas grande de la fuente. Si esta inflado, la fuente no prende.', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W + malla', porque_falla: 'Fuente no prende, huele a quemado, se escucha pito', consejo: 'Descarga el capacitor antes de tocarlo, guarda carga. Va a 300°, no lo calientes mas de 8 seg.' },
      { nombre: 'MOSFET IRFZ44N', valor: '55V 49A', potencia: '94W', voltaje: '55V', corriente: '49A', que_es: 'Transistor de potencia que prende y apaga la corriente rapido. Es el que mas se quema en fuentes y placas.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No prende, se calienta, huele a quemado, en corto', consejo: 'Midelo con multimetro en diodo: si pita en los 3 pines, esta en corto. Ponle pasta termica si lleva disipador.' },
      { nombre: 'Diodo puente / Rectificador', valor: '600V 4A', potencia: '4W', voltaje: '600V', corriente: '4A', que_es: 'Convierte la corriente alterna en directa, son 4 diodos juntos.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No prende, fusible quemado', consejo: 'Si el fusible se quema otra vez, revisa este diodo primero, casi siempre es el.' },
      { nombre: 'Resistencia SMD 10k 1/4W', valor: '10k ohm', potencia: '1/4W', voltaje: '50V', corriente: '5mA', que_es: 'Limita la corriente, si le pones una de menor potencia se quema. La de 1/4W es la mas comun.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'No prende, valor cambiado, se ve negra', consejo: 'Si la cambias, que sea del mismo valor Y misma potencia o mayor. Una de 1/8W se va a quemar.' },
      { nombre: 'Fusible SMD 3A', valor: '3A', potencia: '3W', voltaje: '32V', corriente: '3A', que_es: 'Protege, si pasa mas corriente se quema para salvar lo demas.', temp_solder: '300', temp_desolder: '330', tool: 'Cautin 60W', porque_falla: 'No prende nada, abierto', consejo: 'No lo puentes con alambre. Si se quema otra vez, hay un corto abajo, busca el MOSFET.' },
      { nombre: 'Regulador 7812 12V 1A', valor: '12V', potencia: '15W', voltaje: '12V', corriente: '1A', que_es: 'Baja el voltaje a 12V fijos para los ventiladores y el control.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No da 12V, da 0V o da el voltaje de entrada', consejo: 'Midelo: entrada debe ser mayor a 14V, salida 12V. Si sale lo mismo que entra, esta en corto.' },
    ];
  }
  if (esControlPlaca || (esPlaca && Q.includes('gamesir'))) {
    return [
      { nombre: 'Potenciometro Stick 10k', valor: '10k ohm', potencia: '1/8W', voltaje: '5V', corriente: '0.5mA', que_es: 'El del drift. Es una resistencia variable que dice hacia donde mueves el stick.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'Drift, se mueve solo', consejo: 'Va a 300°, es plastico. Si lo calientas a 350° lo derrites. Usa flux y malla.' },
      { nombre: 'Resistencia SMD 1k 1/8W', valor: '1k ohm', potencia: '1/8W', voltaje: '5V', corriente: '5mA', que_es: 'Limita corriente para los LEDs y botones del control.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'Boton no responde, LED no prende', consejo: 'La de 1/8W es chiquita, usa punta fina C4 y no la calientes mas de 5 seg.' },
      { nombre: 'Capacitor ceramico 100nF 50V', valor: '100nF', potencia: 'Baja', voltaje: '50V', corriente: '10mA', que_es: 'Filtra ruido, va pegado a cada chip para que no se vuelva loco.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'Control se desconecta, se traba', consejo: 'Si esta en corto, el control no prende. Quitale uno por uno para encontrar el corto.' },
      { nombre: 'Regulador AMS1117 3.3V 1A', valor: '3.3V', potencia: '1.5W', voltaje: '3.3V', corriente: '1A', que_es: 'Baja de 5V a 3.3V para el Bluetooth y el chip del control.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No conecta Bluetooth, no prende', consejo: 'Entrada 5V, salida 3.3V. Si sale 5V, el chip ya se quemo, cambia el regulador.' },
      { nombre: 'Diodo LED / Indicador', valor: '2V 20mA', potencia: '0.04W', voltaje: '2V', corriente: '20mA', que_es: 'LED que indica que esta prendido o cargando.', temp_solder: '300', temp_desolder: '330', tool: 'Cautin 60W', porque_falla: 'No prende el LED, no carga', consejo: 'Tiene polaridad, la patita larga es +. Si lo pones al reves no prende.' },
    ];
  }
  if (esPlaca) {
    return [
      { nombre: 'MOSFET IRFZ44N', valor: '55V 49A', potencia: '94W', voltaje: '55V', corriente: '49A', que_es: 'Transistor de potencia que prende y apaga la corriente rapido. Es el que mas se quema en placas.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No prende, se calienta, en corto, huele a quemado', consejo: 'Midelo en diodo: si pita en los 3 pines, esta en corto. Si lo cambias, ponle pasta y disipador si tenia.' },
      { nombre: 'Regulador AMS1117 3.3V 1A', valor: '3.3V', potencia: '1.5W', voltaje: '3.3V', corriente: '1A', que_es: 'Baja el voltaje a 3.3V para el chip, el WiFi y el USB.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No prende, no da video, no conecta WiFi', consejo: 'Entrada 5V, salida 3.3V. Si sale 0V, esta quemado. Si sale 5V, ya quemo el chip de abajo.' },
      { nombre: 'Capacitor electrolitico 470uF 16V', valor: '470uF', potencia: 'Media', voltaje: '16V', corriente: '1A', que_es: 'Filtra el voltaje, si esta inflado o tira liquido, la placa falla.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'No prende, se reinicia, se ve inflado', consejo: 'Si lo cambias, que sea mismo uF y mismo voltaje o mayor. Nunca menor voltaje. Fijate en + y -.' },
      { nombre: 'Capacitor ceramico 100nF 50V', valor: '100nF', potencia: 'Baja', voltaje: '50V', corriente: '10mA', que_es: 'Filtra ruido pegado a cada chip, hay como 20 en la placa.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'Se calienta, en corto, no prende', consejo: 'Si hay corto, quita uno por uno con aire caliente hasta que se quite el corto.' },
      { nombre: 'Resistencia SMD 10k 1/4W', valor: '10k ohm', potencia: '1/4W', voltaje: '50V', corriente: '5mA', que_es: 'Limita corriente, la mas comun en placas. El codigo 103 = 10k.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'No prende, valor cambiado, se ve negra', consejo: 'Si la cambias, misma resistencia Y misma potencia o mayor. Una de 1/8W se quema si va una de 1/4W.' },
      { nombre: 'Resistencia SMD 1k 1/8W', valor: '1k ohm', potencia: '1/8W', voltaje: '50V', corriente: '5mA', que_es: 'Limita corriente para LEDs y sensores, codigo 102 = 1k.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'LED no prende, sensor no responde', consejo: 'Es chiquita, usa punta fina y no la calientes mas de 5 seg, se vuela.' },
      { nombre: 'Diodo Schottky 1N5819 1A 40V', valor: '1A 40V', potencia: '1W', voltaje: '40V', corriente: '1A', que_es: 'Deja pasar corriente en un solo sentido, protege contra voltaje al reves.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'No prende, en corto, fusible quemado', consejo: 'Midelo en diodo: un lado pita, el otro no. Si pitan los dos, esta en corto.' },
      { nombre: 'Transistor 2N2222 800mA 40V', valor: '40V 800mA', potencia: '500mW', voltaje: '40V', corriente: '800mA', que_es: 'Transistor chiquito que prende LEDs, ventiladores y relevadores.', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W + malla', porque_falla: 'Ventilador no prende, LED no prende', consejo: 'Si se calienta mucho, es porque le estas pidiendo mas de 500mW, pon un MOSFET.' },
      { nombre: 'Fusible SMD 3A 32V', valor: '3A', potencia: '3W', voltaje: '32V', corriente: '3A', que_es: 'Protege la placa, si pasa mas corriente se abre.', temp_solder: '300', temp_desolder: '330', tool: 'Cautin 60W', porque_falla: 'No prende nada, abierto', consejo: 'No lo puentes. Si se quema otra vez, busca el corto en MOSFET o capacitor.' },
      { nombre: 'Bobina / Inductor 10uH 3A', valor: '10uH', potencia: '3W', voltaje: '12V', corriente: '3A', que_es: 'Filtra y guarda energia para el regulador, va pegada al MOSFET.', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No da voltaje, se calienta, pita', consejo: 'Si esta quebrada o quemada, el voltaje no sale. Cambiala por una del mismo uH y misma corriente o mayor.' },
    ];
  }
  return [];
}
function mezclarCompletos(q, listaGemini) {
  // V30: SIEMPRE mezclar catalogo completo + lo nuevo de Gemini, no solo si vienen <3.
  // Antes solo completaba si venian <3, por eso GameSir con 5 de Gemini se quedaba en 5 y faltaban Placa, Sticks, etc.
  const catalogo = internosCompletosPorEquipo(q);
  if (catalogo.length === 0) return normalizarInternos(listaGemini || []);
  const gem = normalizarInternos(listaGemini || []);
  // Empezar con catalogo en orden fijo (placa primero, luego soldables en orden logico)
  let base = [...catalogo];
  // Si Gemini trae Bateria con capacidad (600mAh) que es mejor que la del catalogo, reemplazarla en su lugar
  for (const g of gem) {
    const GN = sinAcentos(g.nombre || '');
    // Bateria con mAh: Gemini trae "Bateria de litio 600mAh", catalogo trae "Bateria de litio 600mAh" ahora igual, pero si trae capacidad diferente, quedarnos con la de Gemini
    if (GN.includes('bateria') && /\d+\s*mah/i.test(g.nombre || '')) {
      const idx = base.findIndex((b) => sinAcentos(b.nombre || '').includes('bateria'));
      if (idx >= 0) { base[idx] = g; continue; }
    }
    // Checar si ya esta en catalogo por palabra clave (no por nombre exacto, porque "Gatillos analogicos" vs "Gatillo LT" son lo mismo)
    let yaEsta = false;
    for (const b of base) {
      const BN = sinAcentos(b.nombre || '');
      // Gatillo generico vs Gatillo LT/RT: ya esta, no agregar generico
      if (GN.includes('gatillo') && BN.includes('gatillo')) { yaEsta = true; break; }
      if (GN.includes('bateria') && BN.includes('bateria')) { yaEsta = true; break; }
      if ((GN.includes('motor') || GN.includes('vibracion')) && (BN.includes('motor') || BN.includes('vibracion'))) { yaEsta = true; break; }
      if (GN.includes('stick') && BN.includes('stick')) { yaEsta = true; break; }
      if (GN.includes('boton') && BN.includes('boton')) { yaEsta = true; break; }
      if (GN.includes('modulo') && BN.includes('modulo')) { yaEsta = true; break; }
      if (GN.includes('giroscopio') && BN.includes('giroscopio')) { yaEsta = true; break; }
      if (GN.includes('placa') && BN.includes('placa')) { yaEsta = true; break; }
      if (GN.includes('usb') && BN.includes('usb')) { yaEsta = true; break; }
      if (GN.includes('bocina') && BN.includes('bocina')) { yaEsta = true; break; }
      if (GN.includes('d-pad') && BN.includes('d-pad')) { yaEsta = true; break; }
      if (GN === BN) { yaEsta = true; break; }
    }
    if (!yaEsta) base.push(g); // Es nuevo de verdad, ej Sensor Hall, agregarlo al final
  }
  // Orden fijo: placa primero, luego en orden logico, no solo soldables primero al azar
  const ordenFijo = ['placa', 'tarjeta madre', 'main', 'stick', 'gatillo', 'usb', 'hdmi', 'modulo', 'giroscopio', 'bocina', 'motor', 'botones abxy', 'd-pad', 'bateria', 'boton home', 'boton', 'teclado', 'pantalla', 'ventilador', 'fuente', 'procesador', 'grafica', 'ram', 'ssd'];
  base.sort((a, b) => {
    const AN = sinAcentos(a.nombre || '');
    const BN = sinAcentos(b.nombre || '');
    const ia = ordenFijo.findIndex((k) => AN.includes(k));
    const ib = ordenFijo.findIndex((k) => BN.includes(k));
    const va = ia === -1 ? 99 : ia;
    const vb = ib === -1 ? 99 : ib;
    if (va !== vb) return va - vb;
    // Si mismo grupo, soldable primero
    const sa = (a.temp_solder || 'N/A') !== 'N/A' ? 0 : 1;
    const sb = (b.temp_solder || 'N/A') !== 'N/A' ? 0 : 1;
    return sa - sb;
  });
  // Regenerar chiquitos para placas/fuentes
  for (const _in of base) {
    const _nn = sinAcentos(_in.nombre || '');
    if (_nn.includes('placa') || _nn.includes('tarjeta madre') || _nn.includes('motherboard') || _nn.includes('main') || _nn.includes('pcb') || _nn.includes('fuente')) {
      _in.subcomponentes = componentesChiquitos(_in.nombre, q);
    }
  }
  return base;
}
function internosCompletosPorEquipo(q) {
  // V28: TODOS los componentes de la placa, no solo 5. Cada uno con su soldar / desoldar y su QUE es.
  const Q = (q || '').toLowerCase();
  const QL = sinAcentos(Q);
  if (QL.includes('pc') || QL.includes('gamer') || QL.includes('computadora') || QL.includes('ryzen') || QL.includes('xtreme') || QL.includes('pavilion') || QL.includes('laptop') || QL.includes('notebook') || QL.includes('hp')) {
    // Laptop / PC: placa completa
    if (QL.includes('pavilion') || QL.includes('laptop') || QL.includes('notebook') || QL.includes('hp')) {
      return normalizarInternos([
        'Tarjeta Madre', 'Puerto USB-C / Cargador', 'Puerto HDMI', 'Modulo WiFi / Bluetooth', 'Bocina',
        'Procesador Intel Core i5', 'Memoria RAM DDR4', 'Disco duro SSD M.2', 'Bateria de ion de litio', 'Ventilador / Cooler', 'Teclado', 'Pantalla / Flex',
      ]);
    }
    return normalizarInternos([
      'Placa Madre', 'Fuente de Poder 750W', 'Puerto USB-C', 'Modulo WiFi', 'Bocina',
      'Procesador AMD Ryzen 9', 'Tarjeta Grafica NVIDIA GeForce RTX 5070', 'Memoria RAM 32GB DDR5', 'SSD 1TB NVMe', 'Ventiladores / Cooler', 'Bateria CMOS CR2032',
    ]);
  }
  if (QL.includes('gamesir') || QL.includes('control') || QL.includes('mando') || QL.includes('t4') || QL.includes('xbox') || QL.includes('dualshock') || QL.includes('dualsense') || QL.includes('joy-con')) {
    // V30: Control GameSir T4 Pro completo, TODOS en orden: placa primero, luego soldables, luego los que se cambian. Incluye Giroscopio y Bateria 600mAh que Gemini si da.
    return normalizarInternos([
      'Placa PCB', 'Stick Izquierdo / Joystick', 'Stick Derecho / Joystick', 'Gatillo LT / Trigger', 'Gatillo RT / Trigger', 'Puerto USB-C', 'Modulo Bluetooth', 'Giroscopio de 6 ejes', 'Bocina', 'Motor de Vibracion',
      'Botones ABXY / Membrana', 'D-Pad / Cruceta', 'Bateria de litio 600mAh', 'Boton Home / Power',
    ]);
  }
  if (QL.includes('refrigerador') || QL.includes('refri')) {
    return normalizarInternos(['Tarjeta Main', 'Termostato', 'Ventilador evaporador', 'Compresor hermetico', 'Relay PTC', 'Sensor de temperatura', 'Bocina / Buzzer']);
  }
  if (QL.includes('tele') || QL.includes('tv') || QL.includes('monitor')) {
    return normalizarInternos(['Fuente de poder', 'Main Board', 'T-Con', 'Backlight LEDs', 'Bocina', 'Puerto HDMI', 'Modulo WiFi', 'Boton Power']);
  }
  if (QL.includes('celular') || QL.includes('telefono') || QL.includes('iphone') || QL.includes('samsung')) {
    return normalizarInternos(['Tarjeta Madre', 'Puerto USB-C', 'Bateria de ion de litio', 'Pantalla / Flex', 'Bocina', 'Modulo WiFi / Bluetooth', 'Camara', 'Boton Power']);
  }
  if (QL.includes('lavadora') || QL.includes('microondas')) {
    return normalizarInternos(['Tarjeta Main', 'Motor', 'Bomba de agua', 'Sensor', 'Boton / Membrana', 'Capacitor']);
  }
  return [];
}
function modelosRealesPorEquipo(q) {
  const Q = (q || '').toLowerCase();
  if (Q.includes('refrigerador') || Q.includes('refri') || Q.includes('fridge')) {
    const base = [
      { id: 'Refrigerador Whirlpool WT2213', manufacturer: 'Whirlpool', que_es: 'Refrigerador Top Mount 21 pies, 2 puertas con congelador arriba, el mas vendido en Mexico.' },
      { id: 'Refrigerador Samsung RS27T5200', manufacturer: 'Samsung', que_es: 'Refrigerador French Door 27 pies con pantalla tactil y dispensador de agua.' },
      { id: 'Refrigerador LG LM57SXT', manufacturer: 'LG', que_es: 'Refrigerador InstaView Door-in-Door, tocas 2 veces y se ve lo de adentro sin abrir.' },
      { id: 'Refrigerador Mabe RMA250', manufacturer: 'Mabe', que_es: 'Refrigerador automatico ciclico color blanco, 10 pies, para casa chica.' },
      { id: 'Refrigerador Hisense RS677', manufacturer: 'Hisense', que_es: 'Refrigerador Side by Side con dispensador, bueno y barato.' },
      { id: 'Refrigerador Bosch KGN39', manufacturer: 'Bosch', que_es: 'Refrigerador Bottom Freezer con tecnologia No Frost, congelador abajo.' },
      { id: 'Refrigerador Samsung RT38', manufacturer: 'Samsung', que_es: 'Refrigerador Top Mount 13 pies con Twin Cooling, no mezcla olores.' },
      { id: 'Refrigerador LG LT51', manufacturer: 'LG', que_es: 'Refrigerador Top Mount con compresor inverter, gasta menos luz.' },
      { id: 'Refrigerador Whirlpool WRX986', manufacturer: 'Whirlpool', que_es: 'Refrigerador French Door con hielo y agua en la puerta.' },
      { id: 'Refrigerador Mabe RME360', manufacturer: 'Mabe', que_es: 'Refrigerador de 14 pies con parrillas de cristal templado.' },
    ];
    const internosRefri = [
      { nombre: 'Compresor hermetico', que_es: 'Motor que comprime el gas y hace el frio, es el corazon del refri', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Llave + multimetro', porque_falla: 'No enfria, hace clic', consejo: 'El compresor no se suelda, se cambia completo. Si hace clic y no arranca, revisa el relay PTC primero.' },
      { nombre: 'Relay PTC', que_es: 'Arranca el compresor, es una pastillita negra al lado del compresor', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Desarmador + multimetro', porque_falla: 'Hace clic y no arranca', consejo: 'El relay no se suelda, se quita a presion y se pone otro. Pruebalo con multimetro, debe dar continuidad.' },
      { nombre: 'Termostato', que_es: 'Detecta la temperatura y prende/apaga el compresor', temp_solder: '300', temp_desolder: '330', tool: 'Cautin 60W', porque_falla: 'No enfria o congela todo', consejo: 'El termostato va a 300°, no lo calientes mas de 8 seg, si no lo dañas.' },
      { nombre: 'Ventilador evaporador', que_es: 'Mueve el aire frio adentro del refri', temp_solder: '300', temp_desolder: '330', tool: 'Cautin 60W', porque_falla: 'Enfria arriba pero no abajo', consejo: 'Si el ventilador no gira, revisa que no este atorado con hielo antes de cambiarlo.' },
      { nombre: 'Tarjeta Main', que_es: 'Placa que controla todo el refri, sensores y compresor', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W + malla', porque_falla: 'No prende nada', consejo: 'La tarjeta va a 310°, revisa primero fusible y varistor, a veces solo es eso.' },
    ];
    return base.map((b) => ({ ...b, location: 'Electrodomestico', pinout: 'N/A - Es un equipo, no un componente', package: 'N/A', temp_solder: 'N/A', temp_desolder: 'N/A', device_id: 'refri', category_id: 'placa_mando', tipo: 'dispositivo', componentes_internos: internosRefri, que_hace: 'Electrodomestico completo, abre la lista de componentes de adentro para ver que se suelda', como_probar: 'Primero revisa con multimetro que componente falla, luego sueldas ese componente.' }));
  }
  if (Q.includes('pc') || Q.includes('gamer') || Q.includes('computadora') || Q.includes('ryzen') || Q.includes('xtreme')) {
    const base = [
      { id: 'PC Gamer Xtreme Ryzen 9 RTX 5070 32GB 1TB SSD', manufacturer: 'Xtreme PC Gaming', que_es: 'Computadora de escritorio armada de alto rendimiento para gaming y creacion de contenido.' },
      { id: 'PC Gamer Ryzen 7 RTX 4060 16GB 512GB', manufacturer: 'Xtreme PC Gaming', que_es: 'PC Gamer media para jugar en 1080p sin tirones.' },
      { id: 'PC Gamer Intel i5 RTX 3050 16GB', manufacturer: 'DD Tech', que_es: 'PC Gamer de entrada con Intel i5 y RTX 3050.' },
      { id: 'PC Gamer Ryzen 5 GTX 1660 Super', manufacturer: 'Xtreme PC Gaming', que_es: 'PC Gamer basica para Fortnite y Valorant.' },
      { id: 'Laptop Gamer Lenovo LOQ Ryzen 7 RTX 4050', manufacturer: 'Lenovo', que_es: 'Laptop Gamer con Ryzen 7 y RTX 4050, buena para llevar.' },
      { id: 'Laptop Gamer HP Victus i5 RTX 3050', manufacturer: 'HP', que_es: 'Laptop Gamer HP Victus con pantalla 144Hz.' },
      { id: 'PC Gamer Ryzen 9 RTX 4090 64GB', manufacturer: 'Xtreme PC Gaming', que_es: 'PC tope de gama para 4K y streaming.' },
      { id: 'Mini PC Beelink Ryzen 7', manufacturer: 'Beelink', que_es: 'Mini PC chiquita para oficina y estudio.' },
      { id: 'PC Oficina Intel i3 8GB 256GB', manufacturer: 'HP', que_es: 'PC de oficina para Word y Excel.' },
      { id: 'All in One HP 24 Ryzen 5', manufacturer: 'HP', que_es: 'Computadora todo en uno con pantalla 24 pulgadas.' },
    ];
    const internosPC = internosCompletosPorEquipo(q);
    for (const _in of internosPC) { const _nn = sinAcentos(_in.nombre || ''); if (_nn.includes('placa') || _nn.includes('tarjeta madre') || _nn.includes('motherboard') || _nn.includes('main') || _nn.includes('pcb') || _nn.includes('fuente')) { _in.subcomponentes = componentesChiquitos(_in.nombre, q); } }
    return base.map((b) => ({ ...b, location: 'Ciudad de Mexico, Mexico', pinout: 'N/A - Es un equipo, no un componente', package: 'N/A', temp_solder: 'N/A', temp_desolder: 'N/A', device_id: 'pc', category_id: 'placa_mando', tipo: 'dispositivo', componentes_internos: internosPC, que_hace: 'Equipo completo, abre la lista de componentes de adentro para ver que se suelda', como_probar: 'Primero revisa con multimetro que componente falla, luego sueldas ese componente.' }));
  }
  if (Q.includes('tele') || Q === 'tv' || Q.includes('television') || Q.includes('monitor')) {
    const base = [
      { id: 'TV Samsung UN55CU7000', manufacturer: 'Samsung', que_es: 'TV 55 pulgadas 4K Crystal UHD, la mas vendida.' },
      { id: 'TV LG 55UR8750', manufacturer: 'LG', que_es: 'TV 55 pulgadas 4K con ThinQ y control magico.' },
      { id: 'TV Hisense 55A6H', manufacturer: 'Hisense', que_es: 'TV 55 pulgadas 4K barata y buena, con Google TV.' },
      { id: 'TV TCL 55S455', manufacturer: 'TCL', que_es: 'TV 55 pulgadas 4K con Roku integrado.' },
      { id: 'TV Sony X77L 55', manufacturer: 'Sony', que_es: 'TV 55 pulgadas 4K con Google TV y buen sonido.' },
      { id: 'TV Samsung UN65CU8000', manufacturer: 'Samsung', que_es: 'TV 65 pulgadas 4K Crystal UHD delgada.' },
      { id: 'TV LG 65UQ9050', manufacturer: 'LG', que_es: 'TV 65 pulgadas 4K con AI ThinQ.' },
      { id: 'Monitor LG 24MP400', manufacturer: 'LG', que_es: 'Monitor 24 pulgadas Full HD para compu.' },
      { id: 'TV Hisense 65U6H', manufacturer: 'Hisense', que_es: 'TV 65 pulgadas 4K ULED con Mini LED.' },
      { id: 'TV TCL 65Q650G', manufacturer: 'TCL', que_es: 'TV 65 pulgadas 4K QLED con Google TV.' },
    ];
    const internosTV = [
      { nombre: 'Fuente de poder', que_es: 'Convierte 110V a 12V/24V', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W + malla', porque_falla: 'No prende', consejo: 'La fuente va a 300°, revisa capacitores inflados primero.' },
      { nombre: 'Main Board', que_es: 'Placa principal con procesador y HDMI', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W', porque_falla: 'Sin imagen', consejo: 'La Main va a 310°, no la calientes de mas, tiene BGA.' },
      { nombre: 'T-Con', que_es: 'Controla el panel, si falla salen rayas', temp_solder: '310', temp_desolder: '340', tool: 'Estacion 60W', porque_falla: 'Rayas', consejo: 'La T-Con va a 310°, limpia el flex con alcohol antes de cambiarla.' },
      { nombre: 'Backlight LEDs', que_es: 'Tiras LED que iluminan la pantalla', temp_solder: '300', temp_desolder: '330', tool: 'Estacion 60W', porque_falla: 'Se escucha pero no se ve', consejo: 'Los LEDs van a 300°, si uno falla, cambia toda la tira.' },
    ];
    return base.map((b) => ({ ...b, location: 'Electrodomestico', pinout: 'N/A - Es un equipo, no un componente', package: 'N/A', temp_solder: 'N/A', temp_desolder: 'N/A', device_id: 'tv', category_id: 'placa_mando', tipo: 'dispositivo', componentes_internos: internosTV, que_hace: 'TV completa, abre la lista de componentes de adentro.', como_probar: 'Revisa fuente, luego Main, luego T-Con.' }));
  }
  if (Q.includes('control') || Q.includes('mando') || Q.includes('gamesir')) {
    const base = [
      { id: 'Control Xbox Series X', manufacturer: 'Microsoft', que_es: 'Control inalambrico de Xbox Series con gatillos con vibracion.' },
      { id: 'Control PS5 DualSense', manufacturer: 'Sony', que_es: 'Control de PS5 con gatillos adaptativos y vibracion haptica.' },
      { id: 'Control PS4 DualShock 4', manufacturer: 'Sony', que_es: 'Control de PS4 con touchpad y luz.' },
      { id: 'Control Nintendo Switch Pro', manufacturer: 'Nintendo', que_es: 'Control Pro de Switch con HD Rumble.' },
      { id: 'GameSir G7', manufacturer: 'GameSir', que_es: 'Control con cable para Xbox con sticks Hall Effect, no le da drift.' },
      { id: 'Control Xbox Elite Series 2', manufacturer: 'Microsoft', que_es: 'Control Elite con paletas traseras y sticks ajustables.' },
      { id: 'Control 8BitDo Ultimate', manufacturer: '8BitDo', que_es: 'Control con Hall Effect para Switch y PC.' },
      { id: 'Control PS5 DualSense Edge', manufacturer: 'Sony', que_es: 'Control Pro de PS5 con sticks cambiables.' },
      { id: 'Joy-Con Nintendo Switch', manufacturer: 'Nintendo', que_es: 'Controles chiquitos de Switch, les da drift seguido.' },
      { id: 'Control Logitech F310', manufacturer: 'Logitech', que_es: 'Control con cable barato para PC.' },
    ];
    const internosMando = mezclarCompletos(q, []); // V30: Todos los del catalogo, 13 en orden, no solo 5
    return base.map((b) => ({ ...b, location: 'Mando completo', pinout: 'N/A - Es un equipo, no un componente', package: 'N/A', temp_solder: 'N/A', temp_desolder: 'N/A', device_id: 'mando', category_id: 'placa_mando', tipo: 'dispositivo', componentes_internos: internosMando, que_hace: 'Mando completo, abre la lista de componentes de adentro.', como_probar: 'Primero revisa stick, luego botones, luego bateria.' }));
  }
  if (Q.includes('lavadora') || Q.includes('microondas') || Q.includes('laptop') || Q.includes('celular') || Q.includes('licuadora')) {
    return [];
  }
  return [];
}
function normalizarLista(lista) {
  if (!Array.isArray(lista)) return [];
  return lista.map((c) => {
    if (typeof c === 'string') return { id: c, manufacturer: 'Info', location: '', pinout: '', package: '', temp_solder: 'N/A', temp_desolder: 'N/A', tipo: 'componente', que_es: c, componentes_internos: [] };
    const m = { ...c };
    // Si Gemini invento CS-001, no lo borramos, pero le quitamos el codigo feo y dejamos el nombre real
    if (typeof m.id === 'string' && /^CS-\d+$/i.test(m.id.trim())) {
      m.id = (m.que_es || m.manufacturer || 'Equipo').toString();
    }
    if (m.tipo === 'dispositivo' || m.tipo === 'equipo') { m.componentes_internos = mezclarCompletos(m.id || '', m.componentes_internos); } else { m.componentes_internos = normalizarInternos(m.componentes_internos); }
    if (m.tipo === 'dispositivo' || m.tipo === 'equipo') {
      m.temp_solder = 'N/A'; m.temp_desolder = 'N/A'; m.pinout = 'N/A - Es un equipo, no un componente'; m.package = 'N/A';
    }
    return m;
  });
}

// ---------- 2. GEMINI: traducir a WHAT + HOW + WITH WHAT ----------
async function preguntarGemini(q, raspado) {
  if (!genAI) {
    throw new Error('No hay GEMINI_API_KEY en .env');
  }

  const prompt = `
Eres un tecnico que explica como estudiante, en español simple, sin palabras raras.

El usuario busca: ${q}
Esto puede ser 4 cosas, CLASIFICALO BIEN:
- Si NO es electronica en absoluto, ej: "bob esponja", "maquina intradimensional deid", "tacos", "goku" -> tipo = "info_general". En ese caso: SI explica que es bob esponja / esa cosa en 2-3 lineas simples, PERO NO inventes componentes internos, NO pongas "componentes_internos", NO pongas temps 300/350, NO pongas guia de soldar. Pon componentes_internos = [], temp_solder = "N/A", temp_desolder = "N/A", guia.tool = "N/A - No se suelda".
- Un codigo de componente, ej: BD139, IRFZ44N, Potenciometro 10k -> tipo = "componente", SI lleva temp_solder, pinout, etc.
- Una pregunta / frase como Google, ej: "como cambiar stick PS5 drift", "potenciometro que es" -> tipo = "componente" si es sobre un componente, o "dispositivo" si es sobre un equipo
- UN EQUIPO / DISPOSITIVO, ej: GameSir, control de Xbox, tele, TV, refrigerador, lavadora, laptop, celular -> tipo = "dispositivo", NO es un componente, NO le pongas pinout ni temp_solder como si fuera un transistor. El equipo NO se suelda directo, se sueldan sus componentes de adentro.

V19 REGLA DE ORO - NO INVENTES:
- Si es EQUIPO ELECTRONICO REAL (control Xbox, tele, laptop), tipo = "dispositivo", SI lleva componentes_internos.
- Si es NO ELECTRONICA (bob esponja, maquina intradimensional, tacos), tipo = "info_general", componentes_internos = [], NO soldar.
- NUNCA le pongas componentes internos a bob esponja ni a una maquina inventada.
V17 REGLA DE ORO: Si es EQUIPO, NO le inventes Pinout N/A + 300° / 350° al equipo. Pon:
- tipo = "dispositivo"
- pinout = "N/A - Es un equipo, no un componente"
- temp_solder = "N/A"
- temp_desolder = "N/A"
- componentes_internos = lista de 8-10 OBJETOS, TODOS los que lleva adentro, no solo 5. Si es PC Gamer, incluye Procesador, GPU, RAM, SSD, Placa Madre, Fuente, Ventiladores, USB, Bateria CMOS. NUNCA solo 5 {nombre, que_es, temp_solder, temp_desolder, tool, porque_falla}. NUNCA lista de strings como ["Compresor", "Relay"]. Si pones strings, la app truena.
  Ej para GameSir: Stick (300/350), Botones (N/A, no se suelda), Bateria (N/A), Placa PCB (300/350), Puerto USB-C (320/350), Motor vibracion (300/350)
  Ej para Tele: Fuente (300/350), Main Board, T-Con, Backlight LEDs, Capacitores
  Ej para Refrigerador: Compresor (N/A), Relay PTC (N/A), Termostato (300/350), Ventilador, Tarjeta de control
  Si un componente interno NO se suelda (bateria, botones, compresor), pon temp_solder = "N/A" y explicalo, no le inventes 300°.
Si es COMPONENTE, tipo = "componente", componentes_internos = [], y SI lleva pinout y temps normales.
Si es una pregunta como "que es potenciometro", "como cambiar stick", "para que sirve el flux", NO lo trates como codigo.
En ese caso:
- id = la pregunta tal cual, ej: "Que es potenciometro"
- manufacturer = "Info de taller"
- que_es = explicacion completa en 3-4 renglones, simple, como estudiante, con ejemplo real (ej: el B10K del volumen, el del stick)
- que_hace = para que sirve en la placa
- guia = paso a paso real para hacerlo, con herramientas, temperaturas y riesgos
- Si es codigo como BD139, contesta como componente normal.

Esto es lo que raspamos de datasheets + lo que encontro Google en varias paginas (puede venir incompleto):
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
  "device_id": "uno de estos: fuente, mother, proyectos, consola, audio, tv, mando. Elige el mas probable, si es mando pon mando",
  "category_id": "uno de estos: mosfet, transistor, diodo, ic, timer, opamp, eeprom, bga, regulador, stick, boton, gatillo, bateria_mando, motor, placa_mando, puerto_mando, potenciometro. Elige el mas probable",
  "tipo": "componente o dispositivo. Si es GameSir, tele, control, refri, etc pon dispositivo. Si es BD139, potenciometro, stick, etc pon componente",
  "componentes_internos": "SOLO si tipo es dispositivo: lista de 5-6 objetos {nombre, que_es, temp_solder, temp_desolder, tool, porque_falla}. Si tipo es componente, pon []",
  "que_es": "en 1 linea, que es este componente o equipo, en palabras de estudiante",
  "que_hace": "en 1 linea, para que sirve en la placa o que hace el equipo",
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
      return aplicarGuiaReal(datos);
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
  // V20: Si es teclazo, NO regreses Generico + 300/350
  if (esBasura(q)) {
    return respuestaNoEncontrado(q);
  }
  // V19: Si es bob esponja / maquina inventada, NO regreses plantilla de equipo con placa/pantalla/fuente
  if (esNoElectronica(q)) {
    const base = respuestaInfoGeneral(q);
    base.manufacturer = 'Solo info';
    base.que_es = '"' + q + '" no es un componente electronico. Es info general. Si buscas reparar algo, busca un codigo como IRFZ44N o 7805.';
    return base;
  }
  const Q = q.toUpperCase();
  // V18 FIX: Si es equipo, NO regreses 300/350 como si fuera componente
  const esEquipo = /GAMESIR|GAME SIR|CONTROL|MANDO|TELE|TV|REFRIGERADOR|REFRI|LAVADORA|MICROONDAS|XBOX|PLAYSTATION|NINTENDO|LAPTOP|CELULAR/.test(Q);
  if (esEquipo) {
    let internos = [];
    if (Q.includes('GAMESIR') || Q.includes('CONTROL') || Q.includes('MANDO')) {
      internos = [
        { nombre: 'Stick / Joystick', que_es: 'Potenciometro que detecta movimiento, es lo que mas falla por drift', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W + malla', porque_falla: 'Drift' },
        { nombre: 'Botones / Membrana', que_es: 'Botones de goma, no se sueldan, se limpian', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Destornillador chico + alcohol', porque_falla: 'No responde' },
        { nombre: 'Bateria Li-ion', que_es: 'Bateria recargable, se cambia, no se suelda directo', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Destornillador + conector', porque_falla: 'No carga' },
        { nombre: 'Placa PCB', que_es: 'Placa donde van soldados todos los componentes', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W + flux', porque_falla: 'Pads levantados' },
        { nombre: 'Puerto USB-C', que_es: 'Donde entra carga, se desuelda con aire caliente', temp_solder: '320', temp_desolder: '350', tool: 'Estacion 858D + malla', porque_falla: 'No carga' },
      ];
    } else if (Q.includes('TELE') || Q === 'TV') {
      internos = [
        { nombre: 'Fuente de poder', que_es: 'Convierte 110V a 12V/24V', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W + malla', porque_falla: 'No prende' },
        { nombre: 'Main Board', que_es: 'Placa principal con procesador y HDMI', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W', porque_falla: 'Sin imagen' },
        { nombre: 'T-Con', que_es: 'Controla el panel', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W', porque_falla: 'Rayas' },
        { nombre: 'Backlight LEDs', que_es: 'Tiras LED que iluminan', temp_solder: '300', temp_desolder: '350', tool: 'Estacion 60W', porque_falla: 'Se escucha pero no se ve' },
      ];
    } else if (Q.includes('REFRIGERADOR') || Q.includes('REFRI')) {
      internos = [
        { nombre: 'Compresor', que_es: 'Motor que comprime gas, no se suelda', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Llave + multimetro', porque_falla: 'No enfria' },
        { nombre: 'Relay PTC', que_es: 'Arranca el compresor', temp_solder: 'N/A', temp_desolder: 'N/A', tool: 'Desarmador + multimetro', porque_falla: 'Hace clic y no arranca' },
        { nombre: 'Termostato', que_es: 'Detecta temperatura', temp_solder: '300', temp_desolder: '350', tool: 'Cautin 60W', porque_falla: 'No enfria o congela todo' },
      ];
    }
    const _eq = { id: Q, manufacturer: 'Equipo', location: 'Equipo completo, no una placa', pinout: 'N/A - Es un equipo, no un componente', package: 'N/A', temp_solder: 'N/A', temp_desolder: 'N/A', device_id: 'mando', category_id: 'placa_mando', tipo: 'dispositivo', componentes_internos: internos, que_es: 'Equipo ' + q + ', no es un componente que se suelde directo. Se sueldan sus componentes de adentro.', que_hace: 'Equipo completo, abre la lista de componentes internos para ver que se suelda', como_probar: 'Primero revisa con multimetro y destornillador que componente falla, luego sueldas ese componente, no todo el equipo.', guia: { tool: 'Destornillador + multimetro primero', tip: 'N/A', flux: 'N/A', time_sec: 0, airflow: 'N/A', wick: 'N/A', precaution: 'Desconecta y descarga', risk: 'No calientes todo el equipo' } };
    return aplicarGuiaReal(_eq);
  }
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

  return aplicarGuiaReal({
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
  });
}

// ---------- 3. RUTAS ----------

// Para probar que prendio
app.get('/', (req, res) => {
  res.json({ ok: true, mensaje: 'CompoScan backend listo - scraping + Gemini' });
});

// La que usa tu app: /buscar?q=IRF540N
app.get('/buscar', async (req, res) => {
  const qCrudo = (req.query.q || '').trim();
  const q = limpiarQR(qCrudo); // V35: si viene link de QR, usa la marca, no el link

  if (!q) {
    return res.json({ ok: false, error: 'Falta ?q=, ejemplo: /buscar?q=IRF540N' });
  }

  console.log('Buscando:', q);

  try {
    // 1. Raspa datasheets como antes
    const raspado = await rasparAllDatasheet(q);
    // 2. ADEMAS busca como Google: cualquier frase, no solo codigo
    // Si buscas "potenciometro" o "como cambiar stick", Google te trae paginas de tutoriales, no solo datasheets
    // V20 ATAJO 1: si es teclazo loco como hsadjfkbkeej, NO inventes componente Generico con 300/350
    if (esBasura(q)) {
      console.log('V20: es basura / teclazo, no inventar:', q);
      return res.json({ ok: true, componente: respuestaNoEncontrado(q), lista: [], fuente: 'Local - No se encontro nada, no se invento componente', aviso: 'No se encontro nada para "' + q + '". Revisa que lo escribiste bien.' });
    }
    // V19 ATAJO: si es bob esponja / maquina inventada, NO hagas scraping de datasheet, NO inventes equipo
    if (esNoElectronica(q)) {
      console.log('V19: es info_general, no es componente ni equipo:', q);
      const info = await (async () => {
        try {
          // Pedimos a Gemini solo la explicacion, sin soldar
          const promptInfo = `Explica que es "${q}" en 2-3 lineas simples, como estudiante. Si es una marca o empresa (ej. Vanstone), explica que hace y que productos hace. Si es un equipo (ej. HP Pavilion 15), explica que es y para que sirve, como estudiante, sin palabras raras. Al final agrega: "Esto no es un componente electronico, si buscas reparar algo busca un codigo como IRFZ44N o 7805." NO inventes componentes internos, NO des temperaturas de soldar, NO des guia de soldar. Devuelve SOLO JSON asi: {"que_es":"...","que_hace":"..."}`;
          const r = await genAI.models.generateContent({ model: 'gemini-3.5-flash-lite', contents: promptInfo });
          let t = (r.text || '').trim().replace(/^```json/i,'').replace(/^```/,'').replace(/```$/,'').trim();
          const ini = t.indexOf('{'); const fin = t.lastIndexOf('}');
          if (ini !== -1 && fin !== -1) t = t.slice(ini, fin+1);
          const d = JSON.parse(t);
          const base = respuestaInfoGeneral(q);
          base.que_es = d.que_es || base.que_es;
          base.que_hace = d.que_hace || base.que_hace;
          return base;
        } catch (e) {
          console.log('Info general Gemini fallo, uso plantilla:', e.message.slice(0,120));
          return respuestaInfoGeneral(q);
        }
      })();
      return res.json({ ok: true, componente: info, lista: [], fuente: 'Gemini info general (no es componente, no se invento equipo)', aviso: 'Esto no es un componente. Busca un codigo como IRFZ44N o 7805 si quieres soldar.' });
    }
    const google = await buscarComoGoogle(q);
    // 3. Juntamos los 2 textos para que Gemini tenga mas info
    const textoCombinado = (raspado.texto || '') + '\n\n--- GOOGLE ---\n\n' + (google.texto || '');
    raspado.texto = textoCombinado;
    raspado.linksGoogle = google.links;
    if (google.links.length > 0) {
      raspado.fuentes = [...(raspado.fuentes || []), 'Google(' + google.links.length + ' links)'];
    }
    try {
      const componente = await preguntarGemini(q, raspado);
      componente.id = q.toUpperCase();
      // V14: En la MISMA respuesta regresamos componente + lista de 10
      // Antes la lista venia en otra peticion /buscar_lista y si esa fallaba te quedabas con 1 solo
      // Ahora siempre vienen juntos, aunque la segunda falle, te damos lista local de respaldo
      let lista = [];
      // V21: Si es basura o info general, NO generes los 10 numeros 1,2,3... con Generico-Plastico
      if (componente.tipo === 'no_encontrado' || componente.tipo === 'info_general' || esBasura(q) || esNoElectronica(q)) {
        lista = [];
      } else try {
        // V18 FIX: SDK NUEVO, ya no existe getGenerativeModel. Se usa genAI.models.generateContent
        const promptLista = 'Eres CompoScan. Usuario busco: "' + q + '". Genera 10 resultados REALES que existen, como si buscaras en Mercado Libre. Si busca refrigerador, genera 10 refrigeradores REALES: Whirlpool, Samsung, LG, Mabe, Hisense, Bosch con su modelo real, NO inventes codigos CS-001. Si busca control, 10 controles REALES. Cada uno con id = nombre real del modelo, manufacturer = marca real, tipo = dispositivo si es equipo, componentes_internos = lista de 5 OBJETOS (nunca strings). Genera 10 resultados relacionados, como Google, cada uno con forma CompoScan. IMPORTANTE V17: Clasifica cada uno con tipo: componente si es un componente que se suelda (BD139, potenciometro, stick), o dispositivo si es un equipo (GameSir, control, tele, refri). Si es dispositivo, pon temp_solder N/A y componentes_internos con sus 5 componentes de adentro, no le inventes pinout ni 300 grados al equipo. Texto: ' + textoCombinado.slice(0, 2000) + ' Devuelve SOLO JSON: {"lista": [{"id": "...", "manufacturer": "...", "location": "...", "pinout": "...", "package": "...", "temp_solder": "300", "temp_desolder": "350", "device_id": "mando", "category_id": "stick", "que_es": "1 linea", "tipo": "componente", "componentes_internos": []}]} Si busca control, genera 10 controles. Si busca que es potenciometro, genera 10 infos de potenciometro. Si busca con typo, genera 10 cercanos. Max 10, espanol simple.';
        const rLista = await genAI.models.generateContent({ model: 'gemini-3.5-flash-lite', contents: promptLista });
        const txtLista = (rLista.text || '').replace(/```json/g, '').replace(/```/g, '').trim();
        const parsedLista = JSON.parse(txtLista);
        lista = normalizarLista(parsedLista.lista || []);
        // V26: Si es equipo y Gemini dio CS-001 o lista vacia, usa modelos reales
        if ((q.toLowerCase().includes('refrigerador') || q.toLowerCase().includes('refri') || q.toLowerCase().includes('tele') || q.toLowerCase().includes('control') || q.toLowerCase().includes('mando')) && (lista.length === 0 || lista.some((x) => /^CS-/.test(x.id || '')))) {
          const reales = modelosRealesPorEquipo(q);
          if (reales.length > 0) lista = reales;
        }
      } catch (eLista) {
        console.log('Lista fallo, usando respaldo:', eLista.message.slice(0, 100));
        // Respaldo: genera lista desde el mismo componente + variaciones
        // V21: Pero si es basura/info_general, el respaldo es vacio, no 1,2,3... Generico-Plastico
        if (componente.tipo === 'no_encontrado' || componente.tipo === 'info_general' || esBasura(q)) {
          lista = [];
        } else {
        const base = q.trim();
        // V18: Si el componente principal es dispositivo, su lista de respaldo son sus internos, no 10 copias con 300 grados
        // V20: si Gemini invento un Generico Desconocido con 300/350 para algo que no es codigo, no lo muestres
        if ((componente.manufacturer === 'Generico' || componente.manufacturer === 'Desconocido') && componente.pinout === 'N/A' && !esPareceComponente(q) && !esEquipoElectronicoReal(q) && componente.tipo !== 'info_general') {
          componente = respuestaNoEncontrado(q);
        }
        const _realesFallback = modelosRealesPorEquipo(q);
        lista = _realesFallback.length > 0 ? _realesFallback : (componente.tipo === 'info_general' || componente.tipo === 'no_encontrado') ? [] : (componente.tipo === 'dispositivo' && componente.componentes_internos && componente.componentes_internos.length > 0)
          ? componente.componentes_internos.map((it) => ({ id: it.nombre, manufacturer: 'Componente de ' + base, location: componente.location || '', pinout: 'Ver en detalle', package: '', temp_solder: it.temp_solder, temp_desolder: it.temp_desolder, device_id: componente.device_id || 'mando', category_id: componente.category_id || 'stick', que_es: it.que_es, tipo: 'componente' }))
          : [1,2,3,4,5,6,7,8,9,10].map((n) => ({ id: base + ' ' + n, manufacturer: componente.manufacturer || 'Info', location: componente.location || '', pinout: componente.pinout || '', package: componente.package || '', temp_solder: '300', temp_desolder: '350', device_id: componente.device_id || 'mando', category_id: componente.category_id || 'stick', que_es: componente.que_es || '', tipo: componente.tipo || 'componente' }));
        // Si es pregunta, mejor lista de infos relacionadas
        if (/que es|como|para que/i.test(base)) {
          lista = [base, base + ' paso a paso', base + ' con multimetro', base + ' sin desoldar', base + ' herramientas', base + ' errores comunes', base + ' video', base + ' precio', base + ' donde va', base + ' como soldar'].map((s) => ({ id: s, manufacturer: 'Info de taller', location: componente.location || '', pinout: componente.pinout || '', package: componente.package || '', temp_solder: '300', temp_desolder: '350', device_id: componente.device_id || 'mando', category_id: componente.category_id || 'stick', que_es: componente.que_es || '' }));
        }
        } // cierre else V21
      }
      // V30: SIEMPRE mezclar catalogo completo + Gemini, no solo si vienen <3. Asi GameSir pasa de 5 a 13 en orden.
      if (componente && (componente.tipo === 'dispositivo' || componente.tipo === 'equipo' || (componente.componentes_internos && componente.componentes_internos.length > 0))) {
        componente.componentes_internos = mezclarCompletos(q, componente.componentes_internos);
      }
      return res.json({
        ok: true,
        fuente: raspado.ok ? 'scraping ' + (raspado.fuentes || []).join(' + ') + ' + Gemini' : 'Gemini (scraping fallo en todas, uso conocimiento)',
        url_raspada: raspado.url || null,
        componente,
        guia: componente.guia || null,
        lista, // V14: siempre 10 juntos
      });
    } catch (eGemini) {
      // Si Gemini falla por la llave, NO dejamos a la app sin nada: regresamos plantilla
      console.log('Gemini fallo, usando plantilla. Error:', eGemini.message);
      const componente = componenteDefault(q, raspado);
      // V14: Aunque Gemini falle, regresa lista de 10 con plantilla, no solo 1
      const baseF = q.trim();
      // V18: Si es equipo, la lista de respaldo son sus componentes internos, no 10 variaciones con 300 grados
      const _realesF = modelosRealesPorEquipo(q);
      const listaF = _realesF.length > 0 ? _realesF : (componente.tipo === 'no_encontrado' || componente.tipo === 'info_general') ? [] : componente.tipo === 'dispositivo' && componente.componentes_internos && componente.componentes_internos.length > 0
        ? componente.componentes_internos.map((it) => ({ id: it.nombre, manufacturer: 'Componente de ' + baseF, location: componente.location || '', pinout: 'Ver en detalle', package: '', temp_solder: it.temp_solder, temp_desolder: it.temp_desolder, device_id: componente.device_id || 'mando', category_id: componente.category_id || 'stick', que_es: it.que_es, tipo: 'componente' }))
        : [baseF + ' que es', 'Como cambiar ' + baseF, 'Como probar ' + baseF, baseF + ' datasheet', baseF + ' pinout', 'Como arreglar ' + baseF, baseF + ' precio', baseF + ' donde va', baseF + ' como soldar', baseF + ' herramientas'].map((s) => ({ id: s, manufacturer: componente.manufacturer || 'Desconocido', location: componente.location || '', pinout: componente.pinout || '', package: componente.package || '', temp_solder: '300', temp_desolder: '350', device_id: componente.device_id || 'mando', category_id: componente.category_id || 'stick', que_es: componente.que_es || '', tipo: 'componente' }));
      return res.json({
        ok: true,
        fuente: 'Plantilla local (Gemini fallo: ' + eGemini.message + ' - Revisa tu GEMINI_API_KEY)',
        url_raspada: raspado.url || null,
        componente,
        guia: componente.guia,
        lista: listaF,
        aviso: 'Tu llave de Gemini no es valida. Saca una nueva en https://aistudio.google.com/app/apikey y ponla en backend/.env',
      });
    }
  } catch (e) {
    console.log('Error en /buscar:', e.message);
    const componente = componenteDefault(q, {});
    res.json({ ok: true, fuente: 'Plantilla local por error total', componente, guia: componente.guia, aviso: e.message });
  }
});


// ---------- 3. SUGERENCIAS COMO GOOGLE: si buscas "control", te sugiere control de xbox, control remoto, etc ----------
// La IA genera 5 sugerencias relacionadas con lo que escribiste, en contexto de CompoScan (electronica + mandos)
app.get('/sugerencias', async (req, res) => {
  const q = limpiarQR((req.query.q || '').trim());
  if (!q || q.length < 2) return res.json({ ok: true, sugerencias: [] });
  // V21: Si es teclazo, no sugieras "hsadjfkbkeej que es" - eso tambien confunde
  if (esBasura(q)) return res.json({ ok: true, sugerencias: [], fuente: 'Vacia - es teclazo' });
  console.log('Sugerencias para:', q);
  // V13 Backend: Limpia base para que no se haga bola como en la foto
  // Si llega "Que necesito para pola datasheet que es con multimetro con multimetro...", la base es "pola datasheet"
  function limpiarBase(q) {
    let s = (q || '').toLowerCase().trim();
    const prefs = ['que necesito para', 'que necesito', 'como cambiar', 'como probar', 'como arreglar', 'como quitar', 'para que sirve', 'que es', 'qué es', 'como', 'que'];
    let cambio = true;
    while (cambio) { cambio = false; for (const pre of prefs) { if (s.startsWith(pre + ' ')) { s = s.substring(pre.length).trim(); cambio = true; } } }
    while (s.includes('con multimetro con multimetro')) s = s.replaceAll('con multimetro con multimetro', 'con multimetro');
    while (s.includes('sin desoldar sin desoldar')) s = s.replaceAll('sin desoldar sin desoldar', 'sin desoldar');
    const sufs = [' paso a paso', ' con multimetro', ' sin desoldar', ' datasheet', ' pinout', ' que es', ' herramientas', ' video', ' errores comunes'];
    for (const suf of sufs) { while (s.endsWith(suf)) s = s.substring(0, s.length - suf.length).trim(); }
    if (s.length > 60) s = s.substring(0, 60).trim();
    return s || q.trim();
  }
  const baseQ = limpiarBase(q);
  // V10: Sugerencias 100% dinamicas en base a lo que pongas, NADA definido
  // Si Gemini falla, igual generamos en base a tu texto, no de una lista fija
  // Ej: si escribes "control de ps", te da "control de ps que es", "como cambiar control de ps", etc.
  // Si escribes "zzzzz", te da "zzzzz que es", "como probar zzzzz", etc. - siempre en base a TU texto
  const qLimpio = baseQ; // V13: usa base limpia, no la bola
  const esCodigo = /^[A-Z0-9]{2,}-?[A-Z0-9]*$/i.test(qLimpio.replace(/\s/g, '')) && qLimpio.length <= 12 && !qLimpio.includes(' ');
  const esPregunta = qLimpio.toLowerCase().includes('como') || qLimpio.toLowerCase().includes('que es') || qLimpio.toLowerCase().includes('por que');
  let fallback = [];
  if (esPregunta) {
    // Si ya es pregunta, sugerimos variaciones de esa pregunta
    fallback = [qLimpio, qLimpio + ' paso a paso', qLimpio + ' con multimetro', qLimpio + ' sin desoldar', 'Que necesito para ' + qLimpio.toLowerCase(), qLimpio + ' herramientas', qLimpio + ' video', qLimpio + ' errores comunes'];
  } else if (esCodigo) {
    // Si es codigo como BD139, sugerimos cosas de ese codigo
    fallback = [qLimpio + ' que es', 'Como probar ' + qLimpio, 'Como cambiar ' + qLimpio, qLimpio + ' datasheet', qLimpio + ' pinout', qLimpio + ' precio', qLimpio + ' donde va', qLimpio + ' como soldar'];
  } else {
    // Si es palabra normal como "control", "potenciometro", "bateria", generamos en base a esa palabra
    // No usamos lista fija, usamos plantillas con TU palabra
    fallback = [qLimpio + ' que es', 'Como cambiar ' + qLimpio, 'Como probar ' + qLimpio, qLimpio + ' datasheet', 'Como arreglar ' + qLimpio, qLimpio + ' pinout', 'Donde comprar ' + qLimpio, qLimpio + ' precio'];
    // Si la palabra es corta, agregamos contexto de taller para que sea mas util
    // Ej: "control" -> "Control de Xbox", "Control de PS5" - pero eso lo genera Gemini, esto es solo respaldo
  }
  // Si no hay Gemini, regresa fallback local rapido
  if (!genAI) return res.json({ ok: true, sugerencias: fallback, fuente: 'local' });
  try {
    // V18 FIX: SDK nuevo, no getGenerativeModel
    const prompt = `Eres CompoScan. El usuario escribio en el buscador: "${q}".
Genera 10 sugerencias cortas, 100% en base a lo que escribio el usuario, no de una lista fija.
Si escribio "con", genera cosas que empiecen con "con", ej: "control de xbox", "condensador", "como cambiar stick".
Si escribio "control de x", genera "control de xbox", "control de xbox series", "control de xbox que es", etc.
Si escribio algo raro como "zzzzz", igual genera en base a eso: "zzzzz que es", "como probar zzzzz".
Nunca repitas la misma lista, siempre usa el texto exacto que escribio.
Ejemplos si escribe "control": "Control de Xbox Series", "Control de PS5 DualSense", "Control remoto TV", "Control de Nintendo Switch Pro", "Como arreglar control con drift".
Ejemplos si escribe "potenciometro": "Potenciometro 10k B10K", "Potenciometro Stick PS5", "Como probar potenciometro con multimetro".
Reglas: cada sugerencia max 6 palabras, en español simple, sin numeros, sin explicacion. Devuelve SOLO un JSON asi: {"sugerencias": ["...", "...", "...", "...", "...", "...", "...", "...", "...", "..."]}`;
    const result = await genAI.models.generateContent({ model: 'gemini-3.5-flash-lite', contents: prompt });
    const txt = (result.text || '').replace(/```json/g, '').replace(/```/g, '').trim();
    const parsed = JSON.parse(txt);
    const sugs = parsed.sugerencias || fallback;
    return res.json({ ok: true, sugerencias: [...new Set(sugs.map(s => s.length > 80 ? limpiarBase(s) : s))].slice(0, 10), fuente: 'Gemini' });
  } catch (e) {
    console.log('Sugerencias Gemini fallo, uso local:', e.message.slice(0, 100));
    return res.json({ ok: true, sugerencias: fallback, fuente: 'local (Gemini fallo)' });
  }
});


// ---------- 4. BUSCAR VARIOS: si buscas "control", te regresa 8 controles, no solo 1 ----------
// Asi se siente como Google, que te avienta varios resultados
app.get('/buscar_lista', async (req, res) => {
  const q = limpiarQR((req.query.q || '').trim());
  if (!q) return res.json({ ok: false, error: 'Falta ?q=' });
  // V21: Si es teclazo o bob esponja, NO generes los 10 numeros 1,2,3... Generico-Plastico
  if (esBasura(q) || esNoElectronica(q)) {
    console.log('V21 /buscar_lista: es basura/info_general, regreso lista vacia:', q);
    return res.json({ ok: true, lista: [], fuente: 'Vacia - No se inventan resultados para teclazo / no electronica' });
  }
  console.log('Buscar lista para:', q);
  if (!genAI) {
    // Sin Gemini, regresa los locales que coincidan
    return res.json({ ok: true, lista: [], fuente: 'Sin Gemini' });
  }
  try {
    const raspado = await rasparAllDatasheet(q);
    const google = await buscarComoGoogle(q);
    const texto = (raspado.texto || '') + '\n\n--- GOOGLE ---\n\n' + (google.texto || '');
    // V18 FIX: SDK nuevo, no getGenerativeModel
    const prompt = `Eres CompoScan. El usuario busco: "${q}".
Esto puede ser una palabra generica como "control", "potenciometro", "stick", o un codigo como "BD139".
Genera 10 resultados REALES que existen, como si buscaras en Mercado Libre. Si busca refrigerador, genera 10 refrigeradores REALES: Whirlpool, Samsung, LG, Mabe, Hisense, Bosch con su modelo real, NO inventes codigos CS-001. Si busca control, 10 controles REALES. Cada uno con id = nombre real del modelo, manufacturer = marca real, tipo = dispositivo si es equipo, componentes_internos = lista de 5 OBJETOS (nunca strings). Genera 10 resultados relacionados, como Google, cada uno con la misma forma de CompoScan.
Texto raspado: ${texto.slice(0, 3000)}
Devuelve SOLO un JSON asi, sin markdown:
{"lista": [{"id": "...", "manufacturer": "...", "location": "...", "pinout": "...", "package": "...", "temp_solder": "300", "temp_desolder": "350", "device_id": "mando", "category_id": "stick", "que_es": "1 linea"}, ...]}
Si busca "control", genera: Control de Xbox Series, Control de PS5 DualSense, Control remoto TV, Control de Switch Pro, Control de PS4, Control generico USB, Control de Xbox One, Como arreglar control con drift, Bateria control Xbox, Stick control Xbox. Si busca "que es potenciometro", genera: Que es potenciometro, Potenciometro 10k B10K, Potenciometro Stick PS5, Potenciometro Gatillo Xbox, Como probar potenciometro, Como cambiar potenciometro, Potenciometro volumen, Potenciometro 100k, Para que sirve potenciometro, Potenciometro lineal vs logaritmico. Si busca "control game sir" o algo con typo, genera igual 10 cosas cercanas, no digas que no existe.
Si busca codigo exacto como "BD139", genera solo ese + 2 parecidos.
Todo en español simple, max 10 resultados.`;
    const result = await genAI.models.generateContent({ model: 'gemini-3.5-flash-lite', contents: prompt });
    const txt = (result.text || '').replace(/```json/g, '').replace(/```/g, '').trim();
    const parsed = JSON.parse(txt);
    return res.json({ ok: true, lista: parsed.lista || [], fuente: 'Gemini + scraping + Google' });
  } catch (e) {
    console.log('Buscar lista fallo:', e.message.slice(0, 150));
    return res.json({ ok: true, lista: [], fuente: 'Fallo: ' + e.message });
  }
});

// V33: /ping ahora te dice LA IP QUE DEBES COPIAR EN LA APP, no 127.0.0.1. El 127.0.0.1 que te salio antes es tu propia compu, no sirve en el cel.
function ipsLocales() { try { const os2 = require('os'); const nets = os2.networkInterfaces(); const out = []; for (const name of Object.keys(nets)) { for (const net of nets[name] || []) { if (net.family === 'IPv4' && !net.internal) out.push(net.address); } } return out; } catch (_) { return []; } }
app.get('/ping', (req, res) => { const ips = ipsLocales(); res.json({ ok: true, mensaje: 'Backend prendido', tu_ip: req.ip, copia_esta_en_la_app: ips.length > 0 ? 'http://' + ips[0] + ':' + PORT : 'Mira la ventana negra de node', todas_las_ips: ips }); });
app.get('/ip', (req, res) => { res.json({ ok: true, ip: req.ip, puerto: PORT }); });

app.listen(PORT, '0.0.0.0', () => {
  console.log('CompoScan backend en http://localhost:' + PORT + ' y en tu IP para celular');
  try {
    const os2 = require('os');
    const nets = os2.networkInterfaces();
    console.log('--- COPIA ESTA IP EN LA APP (si tu cel dice Connection timed out, tu IP CAMBIO) ---');
    for (const name of Object.keys(nets)) { for (const net of nets[name] || []) { if (net.family === 'IPv4' && !net.internal) console.log('  Tu IP para el cel es: http://' + net.address + ':' + PORT + '  (WiFi: ' + name + ')'); } }
    console.log('--- Si en la app dice 192.168.1.2 y aqui sale otra IP, ESA es la causa. Cambia la IP en la app, no apagues el backend. ---');
  } catch (e) { console.log('Para celular usa tu IP de ipconfig, ejemplo: http://192.168.1.50:' + PORT); }
  console.log('Prueba en tu compu: http://localhost:' + PORT + '/ping  (debe salir ok:true)');
  console.log('Prueba: http://localhost:' + PORT + '/buscar?q=IRF540N');
  console.log('--- SI EN EL CEL DICE "No lo encontre en ninguna red", NO ES LA IP, ES FIREWALL O WIFI DIFERENTE ---');
  console.log('1) En tu compu Chrome: http://localhost:3000/ping  -> si NO sale ok:true, backend apagado');
  console.log('2) En tu compu Chrome: http://TU-IP:3000/ping  -> si localhost si jala pero esta NO, es Firewall');
  console.log('   Arreglo Firewall: Busca "Permitir una aplicacion a traves de Firewall" > Cambiar config > busca Node.js > palomea Privado y Publico. O en PowerShell como Admin: netsh advfirewall firewall add rule name="CompoScan 3000" dir=in action=allow protocol=TCP localport=3000');
  console.log('3) En Chrome de tu CEL: http://TU-IP:3000/ping  -> si en compu si jala pero en cel NO, estan en WiFi diferente o tu router tiene AISLAMIENTO / AP Isolation prendido');
  console.log('4) En cmd: netstat -ano | findstr :3000  -> debe salir LISTENING, si no sale, otro programa uso el puerto');
});
