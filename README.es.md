# StockLens (resumen en español)

**Cuenta los productos de un anaquel en segundos, desde el teléfono, sin internet y sin enviar fotos a ningún servidor.**

<p align="center"><img src="docs/demo.gif" width="280" alt="Demo de StockLens"></p>

<p align="center">
  <a href="https://github.com/danielyatacoblas/stocklens/releases/latest/download/stocklens-arm64-v8a.apk"><img alt="Descargar APK (arm64)" src="https://img.shields.io/badge/Descargar_APK-arm64--v8a-097B85?style=for-the-badge&logo=android&logoColor=white" height="52"></a>
  <br><img src="docs/qr-download.svg" width="150" alt="Código QR de descarga">
</p>

**Problema:** en una bodega o minimarket se cuenta cada anaquel a mano todas las mañanas. Toma minutos por anaquel y el conteo queda en papel.

**Para quién:** dueños de bodegas y minimarkets, reponedores y cadenas pequeñas. También sirve de referencia a ingenieros móviles que quieran ver visión on-device en Flutter.

**Qué hace:**
- Escanea un anaquel con la cámara. Dibuja cajas sobre cada producto y muestra un contador grande.
- Arma un reporte de reposición por anaquel: % de llenado, unidades que faltan por producto y una frase de reposición ("Trae 12 botellas y 4 tazas").
- Exporta el reporte a CSV y copia la lista de reposición al portapapeles.
- Panel de la tienda con escaneos de la semana, ítems contados y tiempo ahorrado. El tiempo ahorrado es un estimado: supone 2,5 s por ítem contado a mano.
- Historial con calendario.
- Tema claro, oscuro o "según el sistema". Contraste AA en los dos temas.
- Accesible: áreas táctiles de 48 dp, etiquetas para lector de pantalla y texto al 200 %.
- Benchmark "pro": corre el mismo modelo en CPU, GPU y NPU con latencia p50/p95, FPS, curva térmica y exportación CSV/JSON.

**Técnica:**
- Flutter, con la inferencia en un isolate usando LiteRT (`flutter_litert` `CompiledModel`) y EfficientDet-Lite0 (Apache-2.0).
- Fallback NPU → GPU → CPU, con el motivo de cada salto visible en la app.
- El modelo se carga después del primer frame.
- Sistema de diseño propio, con tests unitarios, de widget, golden, de accesibilidad e integración.
- CI en GitHub Actions. Android 16 KB verificado. APK firmados con `SHA256SUMS.txt`.

**Flujo de ramas:** gitflow. Las ramas `feature/*` entran a `develop`, luego a `staging` y luego a `main`, siempre con PR y CI en verde. Los `hotfix/*` salen de `main` y vuelven a `develop`. Cada versión lleva su tag y su Release.

**Estado:**
- Versión v0.3.0, probada en emulador.
- Faltan las mediciones en teléfonos reales y el build de iOS, que necesita una Mac.
- La ruta a Google Play y App Store, con costos y fuentes, está en el [README](README.md#road-to-google-play-and-the-app-store) (en inglés).

**Autor:** [danielyatacoblas](https://github.com/danielyatacoblas)
