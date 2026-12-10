# CompoScan

[Logo](icon.png)

App para técnicos y estudiantes de electrónica. Busca un componente o un equipo por su modelo y te dice QUÉ es, CÓMO se cambia y CON QUÉ se cambia.

Ejemplo: `IRFZ44N`, `BD139`, `TO-220`, `HP Pavilion`, `refrigerador`, `GameSir`.

Funciona en Android y en iOS.

## Descargar

**Android, solo APK, sin Play Store:**

[Descargar CompoScan.apk](https://github.com/sjdkell829-gif/composcan_clean/releases/latest/download/CompoScan.apk)

> Si te pide permiso para instalar apps desconocidas, dale en Permitir. Es normal porque no es de Play Store.

**iOS, solo IPA, sin App Store:**

[Descargar CompoScan.ipa](https://github.com/sjdkell829-gif/composcan_clean/releases/latest/download/CompoScan.ipa)

> El IPA no se instala como el APK. Bájalo y lo instalas con AltStore o Sideloadly desde tu computadora. En tu iPhone ve a Ajustes > General > VPN y administración de dispositivos y confía en el certificado.

## Qué hace

- **Buscar como Google:** escribe cualquier componente, equipo o cosa y te da resultados reales. Si no existe, no inventa datos.
- **Componentes:** te da descripción, valor, potencia, voltaje, corriente, pines y temperaturas reales para soldar y desoldar.
- **Equipos:** si buscas un equipo como TV, refrigerador o control, no te da temperaturas directas. Te lista todos los componentes que lleva adentro, primero los que sí se pueden soldar, con su potencia y su temperatura. Puedes buscar adentro del equipo y abrir el detalle de cada componente.
- **Escanear QR:** apunta a un QR o a un componente y te da info de eso, como Google Lens. Si el QR es un link, te dice de qué es, no te busca el link como si fuera un componente.
- **Guardados e Historial:** guarda lo que buscas, funciona sin internet para lo local y lo guardado.
- **Sin internet:** si no tienes internet, solo te sale un aviso amarillo arriba. No hay botón feo de WiFi.
- **Ajustes:** en el engrane puedes cambiar tema claro / oscuro y tamaño de letra, y puedes copiar el texto con el dedo.

## Capturas

[Captura 1](Imagen1.jpg)
[Captura 2](Imagen2.jpg)
[Captura 3](Imagen3.jpg)
[Captura 4](Imagen4.jpg)
[Captura 5](Imagen%205.jpg)
[Captura 6](Imagen%206.jpg)
[Captura 7](Imagen7.jpg)
[Captura 8](Imagen8.jpg)

## Cómo funciona

- **App:** Flutter, Android y iOS.
- **Backend:** Node.js en Render, siempre prendido para que jale en cualquier cel sin meter IP.
- **Backend URL:** `https://composcan-clean.onrender.com`
- **Búsqueda nueva:** usa el backend + IA para traer info real.
- **Búsqueda local:** usa los componentes que ya trae la app, sin internet.
- **Cada Release:** cuando se sube un tag como `v1.0.5`, GitHub Actions arma los 2 archivos en automático, `CompoScan.apk` y `CompoScan.ipa`, y los publica en el mismo Release.

## Probar el backend

Si quieres ver que el backend está prendido, abre en el navegador:

`https://composcan-clean.onrender.com/ping`

Te debe salir algo como `{"ok":true,"mensaje":"CompoScan backend prendido"}`.
