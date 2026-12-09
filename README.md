# CompoScan

![CompoScan](icon.png)

CompoScan es una app móvil para técnicos que ayuda a encontrar componentes electrónicos por modelo, por ejemplo `IRFZ44N` o `BD139`, y te dice QUÉ es, CÓMO cambiarlo y CON QUÉ hacerlo, con fotos, pinout, encapsulado y temperaturas reales de soldar y desoldar.

También funciona como Google Lens lite: le tomas foto o escaneas un QR a un componente, a un equipo o a una PCB y te dice qué es y qué piezas tiene adentro.

## Por qué CompoScan y no otra idea

Se hizo esta idea porque en el taller el problema real no es comprar un componente, es saber cuál es, dónde va y cómo cambiarlo sin quemarlo. Las apps de tienda solo te venden, y los datasheets están en inglés y con mucho texto. CompoScan traduce eso a palabras de estudiante, con WHAT + HOW + WITH WHAT, y con la info de soldar que sí se usa en el taller. No se hizo otra idea como una red social o un juego porque no resuelve un problema de taller.

## Qué hace

- Buscar por código, por ejemplo `BD139`, `IRF540N`, `TO-220`.
- Buscar como Google: `como cambiar stick PS5 drift`, `que es potenciometro`.
- Ver info completa: qué es, pinout, encapsulado, temperatura de soldar y desoldar, dónde va.
- Listar todos los componentes de un equipo, con los soldables primero y los pequeños con su potencia.
- Escanear QR y foto tipo Lens: si es un QR de una página, te dice de qué es la página, no busca la URL como código.
- Guardados e Historial en local con SQLite.
- Buscar dentro de un solo equipo.
- Ver equipos reales parecidos, estilo 【entity-Mercado Libre¦canonical_name=Mercado Libre】.
- Tema claro y oscuro, tamaño de letra y texto copiable.
- Funciona sin internet con la biblioteca local, y con internet con la biblioteca en línea.

## Cómo funciona

Es Offline-First, como mochila y biblioteca:

- **Mochila (offline):** primero busca en `componentes.json` local. Si lo tienes, te lo muestra sin internet.
- **Biblioteca (online):** si no lo tienes, va al backend en Render, que hace scraping y le pregunta a Gemini, y te regresa el componente en el mismo formato. Luego lo guarda en local para la próxima.
- **Backend:** Node.js en Render: `https://composcan-clean.onrender.com`
- **Sin inventar:** si buscas algo raro como `zzzz`, no inventa un componente, te dice que no hay info.

## Stack tecnológico

**App:**
- Flutter / Dart
- `mobile_scanner` para QR y Lens lite
- `sqflite` para Guardados e Historial
- `http` y `shared_preferences` para backend y configuración

**Backend:**
- Node.js + 【entity-Express¦canonical_name=Express】
- `axios` + `cheerio` para scraping
- `@google/genai` con Gemini para traducir el scraping a WHAT + HOW + WITH WHAT
- Deploy en Render, plan Free

**Desarrollo:**
- VS Code + GitHub Desktop + Git con ramas feature
- Pruebas en Xiaomi con USB debugging y en Chrome

## Prerequisitos

- Flutter SDK instalado (stable)
- Android Studio o Android SDK para compilar APK
- Node.js 20 para correr el backend en local
- Un celular Android o emulador
- Git

## Cómo instalarla (Android)

1. Ve a Releases y descarga el APK más reciente:
   `https://github.com/sjdkell829-gif/composcan_clean/releases/latest/CompoScan.apk`
2. En tu celular, permite instalar de orígenes desconocidos si te lo pide.
3. Instala el APK y abre CompoScan.
4. Busca `BD139` con datos o WiFi. No tienes que poner ningún link, ya trae el backend de Render por defecto.

Esta versión es solo Android nativo. No hay versión iOS / IPA.

## Cómo desarrollar la app

```bash
git clone https://github.com/sjdkell829-gif/composcan_clean.git
cd composcan_clean
flutter pub get
flutter run