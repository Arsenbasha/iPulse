# iPulse — Monitor de Rendimiento & Widgets en Tiempo Real para macOS

Monitor de sistema **100% nativo en Swift + SwiftUI + AppKit + C (`Mach`, `IOKit`, `libproc`)** para macOS (Apple Silicon & Intel). Diseñado para ser muy visual, ágil y ultraligero (**binario de ~700 KB** y **`~0.3%` de uso de CPU** en Apple M4, sin Electron ni subprocesos `top`/`ps`).

## Descarga rápida (`.dmg`)

Descarga **`iPulse.dmg`** desde la sección **[Releases](../../releases/latest)**, ábrelo y arrastra **`iPulse.app`** a la carpeta **`Applications`**.

---

## Características principales

- **Estudio Visual Pro & Personalización Total**:
  - **6 Paletas Pro integradas** (*Cyberpunk Neon*, *Apple Graphite*, *Matrix Phosphor*, *Sunset Synth*, *Arctic Nord* y *ROG Crimson*) + **Paleta Personalizada** con selectores de color nativos a medida.
  - **3 estilos de renderizado de gráficas en GPU** (*Curva Suave Bezier*, *Línea Técnica* y *Barras Digitales*), control de *Grid*, *Glow Neón*, *Opacidad de Cristal* (`40%–100%`) y escala de CPU por núcleo o por sistema total.
  - **Módulos de Barra de Menú configurables**: activa o desactiva individualmente *Mini-Barras*, *CPU*, *GPU*, *RAM*, *Vatios* y *Red*.
- **Barra de Menú en Tiempo Real (`NSStatusItem`)**:
  - 3 modos visuales seleccionables (*Completo*, *Compacto* y *Minimal*) renderizados en Retina con dígitos monoespaciados y caché de imagen.
  - Desplegable rápido con medidores circulares de neón (**CPU, GPU, RAM**), ecualizador por núcleos (`P-Cores` y `E-Cores`), tráfico de red, discos y Top Procesos.
- **4 Widgets de Escritorio en Vivo (`S` / `M` / `L`)**:
  - **Todo-en-Uno**, **CPU & GPU Pro**, **Red & Disco I/O** y **RAM, Swap & Discos**.
  - Cada widget cambia en caliente entre tamaño **Pequeño (`S`)**, **Mediano (`M`)** y **Grande (`L`)**.
  - **Botón `Pin` (`📌`) individual** en cada widget para fijarlo siempre visible encima de todas las ventanas (sobreposicionamiento / HUD) o dejarlo pegado sobre el fondo del Escritorio.
  - Modo **Clic-a-través** para que el ratón los atraviese sin estorbar y persistencia automática de posición.
- **iPulse Command Center (Dashboard completo)**:
  - **CPU**: Uso Usuario/Sistema/Libre, Carga (`1m / 5m / 15m`), gráfica de 60 muestras y matriz individual de núcleos de rendimiento (`P`) y eficiencia (`E`) detectados desde `IODeviceTree`.
  - **GPU & Energía**: Utilización de GPU (`Device`, `Renderer`, `Tiler` y VRAM unificada activa vía `IOAccelerator`), **consumo eléctrico real en Vatios (`W`), Voltaje y Amperaje**, estado térmico y salud de batería.
  - **Memoria Unificada & Swap Dinámico**: Apps, Wired, Comprimida, Caché, Libre, nivel de presión del kernel y estado real de Swap en SSD.
  - **Tráfico de Red & Disco I/O**: Velocidades `↓ Bajada / ↑ Subida` con picos, acumulado de sesión, interfaz activa + IP local, velocidad de Lectura/Escritura SSD + `IOPS` y unidades internas/externas en formato decimal Finder (`GB`/`TB`).
  - **Monitor de Procesos Interactivo**: Iconos reales de macOS, filtro instantáneo, ordenación por **Top CPU / Top RAM** y cierre limpio (`SIGTERM`) de procesos de usuario.

---

## Compilar desde código fuente

Requiere macOS 14+ y Xcode Command Line Tools (`xcode-select --install`):

```bash
chmod +x build_dmg.sh
./build_dmg.sh
```

Genera `build/iPulse.app` y el instalador comprimido `iPulse.dmg`.
