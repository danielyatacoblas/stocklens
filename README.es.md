# StockLens (resumen en español)

**Cuenta los productos de un anaquel en segundos, desde el teléfono, sin internet y sin enviar fotos a ningún servidor.**

![StockLens](docs/showcase.png)

**Para quién:** bodegas, minimarkets y reponedores que cuentan stock a mano cada mañana.

**Problema:** contar un anaquel a mano toma minutos, todos los días, y queda en papel.

**Qué hace:**
- Escanea un anaquel con la cámara: cajas sobre cada producto y un contador grande.
- Arma un reporte de reposición por anaquel: % de llenado, unidades que faltan por producto y una frase de reposición ("Trae 12 botellas y 4 tazas").
- Panel de la tienda: escaneos de la semana, ítems contados y tiempo ahorrado (estimado con 2,5 s por ítem contado a mano), filtros por categoría.
- Historial con calendario.
- Benchmark "pro": el mismo modelo en CPU, GPU y NPU con latencia p50/p95, FPS, curva térmica y exportación CSV/JSON.

**Técnica:** Flutter, inferencia en un isolate con LiteRT (`flutter_litert`) y EfficientDet-Lite0 (Apache-2.0). Fallback NPU → GPU → CPU con el motivo de cada salto. Sistema de diseño propio en `lib/core/design`. Tests unitarios, de widget y golden. Android 16 KB verificado.

**Estado:** MVP completo con tienda de ejemplo (modo demo). Faltan las mediciones en teléfonos reales y el build de iOS en una Mac. Detalle en [README.md](README.md) (inglés) y en `../PROGRESO.md`.
