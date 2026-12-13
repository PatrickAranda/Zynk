<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/branding/readme-hero-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="assets/branding/readme-hero-light.svg">
  <img src="assets/branding/readme-hero-dark.svg" alt="Zynk: sincroniza tu día con tu vida real. Calendario mensual en Windows y Android." width="100%">
</picture>

<br>

### Gestión personal, productividad y bienestar que se adapta a ti

<p>
  <img alt="Flutter 3.50" src="https://img.shields.io/badge/Flutter-3.50-02569B?style=for-the-badge&logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-null--safety-0175C2?style=for-the-badge&logo=dart&logoColor=white">
  <img alt="Supabase" src="https://img.shields.io/badge/Supabase-Auth%20%C2%B7%20RLS%20%C2%B7%20Realtime-3FCF8E?style=for-the-badge&logo=supabase&logoColor=white">
</p>
<p>
  <img alt="Android" src="https://img.shields.io/badge/Android-3DDC84?style=flat-square&logo=android&logoColor=white">
  <img alt="Windows" src="https://img.shields.io/badge/Windows-0078D4?style=flat-square&logo=windows11&logoColor=white">
  <img alt="Material 3" src="https://img.shields.io/badge/Material%203-757575?style=flat-square&logo=materialdesign&logoColor=white">
  <img alt="Riverpod" src="https://img.shields.io/badge/Riverpod-3-00B4AB?style=flat-square">
  <img alt="MFA obligatorio" src="https://img.shields.io/badge/MFA-TOTP%20obligatorio-8A63D2?style=flat-square">
</p>

<a href="#-qué-es-zynk">Qué es</a> ·
<a href="#-capturas">Capturas</a> ·
<a href="#-funciones">Funciones</a> ·
<a href="#-puesta-en-marcha">Puesta en marcha</a> ·
<a href="#-arquitectura">Arquitectura</a> ·
<a href="#-hoja-de-ruta">Hoja de ruta</a> ·
<a href="#-cómo-contribuir">Contribuir</a>

</div>

---

## ✦ Qué es Zynk

**Zynk** es una app para **Android y Windows**, con una sola base de código, que reúne tu día en un mismo lugar: tareas, calendario, suplementos y eventos. Su principio es simple:

> **La app se adapta a tu vida, nunca al revés.**

Al crear tu cuenta, un cuestionario de bienvenida aprende tu rutina: a qué hora despiertas y duermes, si estudias o trabajas, qué días entrenas, si tomas suplementos y cómo prefieres los recordatorios. Con eso, el **motor adaptativo** reordena la pantalla **Hoy** según la hora y tus prioridades, y ajusta el tono de las alertas y la densidad visual.

Lo que haces en el teléfono aparece en el computador y al revés, sincronizado en tiempo real con **Supabase**.

## ✦ Capturas

<div align="center">
<table>
  <tr>
    <td align="center"><img src="docs/screenshots/phone_today.png" alt="Pantalla Hoy en Android" width="250"><br><sub><b>Hoy</b> · Android</sub></td>
    <td align="center"><img src="docs/screenshots/phone_calendar.png" alt="Calendario mensual en Android" width="250"><br><sub><b>Calendario</b> · Android</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/screenshots/desktop_calendar.png" alt="Calendario mensual con panel del día en Windows" width="760"><br><sub><b>Calendario con panel del día</b> · Windows</sub></td>
  </tr>
</table>
<sub>Tema oscuro, paleta índigo. Datos de ejemplo.</sub>
</div>

## ✦ Funciones

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>☀️ Hoy, el dashboard adaptativo</h3>
      Saludo según la hora y una barra de progreso de tu día entre que despiertas y te acuestas. Las tarjetas (agenda, tareas, suplementos, entrenamiento) se ordenan por puntaje según la hora, tus prioridades y el modo activo. En día de descanso se oculta el entrenamiento.
    </td>
    <td width="50%" valign="top">
      <h3>📅 Calendario de mes completo</h3>
      Cuadrícula de 6 semanas con navegación por mes, botón <b>Hoy</b>, deslizar a los lados y atajos de teclado (flechas, RePág/AvPág, Inicio). En el teléfono los días con eventos llevan puntos de color y la lista del día va debajo. En el escritorio verás títulos en cada día y un panel lateral.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h3>🔄 Calendario del teléfono, también en Windows</h3>
      Android lee tus calendarios (Google, Outlook, Samsung…) y, con sesión iniciada, los comparte con tu cuenta: de 45 días atrás a 120 adelante. Windows los muestra en vivo vía Realtime, sin configurar nada más. Si quieres, Windows también puede conectarse directo a Outlook con Microsoft Graph.
    </td>
    <td valign="top">
      <h3>👤 Perfil, foto y datos de Google</h3>
      Nombre completo, foto y fecha de nacimiento importados de Google. La foto se guarda en un bucket privado. Incluye los <b>modos temporales</b> (Descanso, Enfoque, Viaje), que cambian las alertas sin tocar tu rutina base.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h3>🎨 Temas y apariencia</h3>
      Claro, oscuro o según el sistema, con 7 paletas: índigo, océano, esmeralda, atardecer, rosa, lavanda y grafito. También hay modo compacto y movimiento reducido. Cada dispositivo recuerda su apariencia y la guarda en tu perfil para los equipos nuevos.
    </td>
    <td valign="top">
      <h3>🔐 Seguridad primero</h3>
      Entras con correo y contraseña (código de 6 dígitos) o con Google. La <b>verificación en dos pasos (TOTP) es obligatoria</b>. Cada tabla tiene Row Level Security por usuario y exige sesión <code>aal2</code>. El cliente solo usa la clave pública, y el token de Outlook se cifra con DPAPI de Windows.
    </td>
  </tr>
</table>

<details>
<summary><b>📱 Diseño responsivo: cómo se ve en cada plataforma</b></summary>
<br>

| | Android (compacto, &lt; 600 dp) | Windows (expandido, ≥ 840 dp) |
|---|---|---|
| Navegación | Barra flotante tipo píldora con desenfoque | `NavigationRail` con logo y avatar |
| Calendario | Mes arriba, día abajo, deslizar entre meses | Mes y panel lateral del día, atajos de teclado |
| Formularios | Pantalla completa y hojas inferiores | Panel lateral y atajos (Ctrl+Enter, Alt+←) |
| Calendarios externos | Calendarios del teléfono | Los del teléfono vía tu cuenta, o Outlook directo |

</details>

## ✦ Puesta en marcha

> [!IMPORTANT]
> Solo la **publishable/anon key** va en el cliente. La `service_role` key **nunca** se sube al repo ni se pone en la app.

1. **Supabase:** crea el proyecto y configura el login con correo y Google y el MFA siguiendo [`docs/supabase-setup.md`](docs/supabase-setup.md). El esquema y sus políticas RLS están en [`supabase/migrations`](supabase/migrations) y se aplican solos al fusionar en `main`.
2. **Claves locales:** copia `config/dev.example.json` a `config/dev.json` (está ignorado por git) y rellena `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`.
3. **Ejecuta:**

   ```bash
   flutter pub get
   flutter run -d windows --dart-define-from-file=config/dev.json
   flutter run -d <id-del-telefono> --dart-define-from-file=config/dev.json   # ver ids con: flutter devices
   ```

   En VS Code, elige la configuración **Zynk** en *Run and Debug*. Sin `config/dev.json` la app arranca en **modo local**: sin cuenta ni sincronización, útil para trabajar la UI.

<details>
<summary><b>🪟 Notas para Windows</b></summary>
<br>

- Compilar con plugins requiere activar el **Modo de desarrollador** (Configuración → Sistema → Para desarrolladores).
- Si `git pull` choca con `windows/flutter/generated_plugin_registrant.cc` o `generated_plugins.cmake`, ejecuta `git restore windows/flutter`. Flutter los regenera en cada compilación.
- Outlook directo es opcional: [`docs/outlook-calendar-setup.md`](docs/outlook-calendar-setup.md).

</details>

<details>
<summary><b>🧪 Análisis, tests y utilidades</b></summary>
<br>

```bash
flutter analyze
flutter test
dart run build_runner build --delete-conflicting-outputs   # código generado
python tool/generate_icons.py .                            # regenerar el icono (requiere Pillow)
```

</details>

## ✦ Arquitectura

Feature-first con capas *data / domain / presentation*:

```text
lib/
├── app/            # MaterialApp.router, tema, paletas y rutas (go_router)
├── core/
│   ├── adaptive/   # Motor adaptativo: UserProfile → orden del dashboard y alertas
│   ├── services/   # Supabase, OAuth loopback, DPAPI, almacenamiento, plataforma
│   ├── utils/      # Fechas en español, imágenes
│   └── widgets/    # Shell responsivo, barra flotante, animaciones de entrada
└── features/
    ├── auth/       # Correo, Google y MFA
    ├── profile/    # Perfil, foto, onboarding y modos temporales
    ├── settings/   # Apariencia y calendarios conectados
    ├── dashboard/  # Hoy
    ├── calendar/   # Vista mensual, teléfono, Outlook y espejo en la nube
    ├── tasks/ · supplements/ · events/
```

| Capa | Tecnología |
|---|---|
| UI | Flutter 3.50 · Material 3 · animaciones con respeto a *reduce motion* |
| Estado | Riverpod 3 |
| Navegación | go_router con redirecciones de auth, MFA y onboarding |
| Backend | Supabase: Auth, PostgreSQL con RLS, Storage y Realtime |
| Offline | Caché local de perfil, tareas, eventos y suplementos con cola de cambios y Realtime |
| Notificaciones | `flutter_local_notifications` + `timezone` (Android y Windows) |
| Plataforma | `device_calendar_plus` (Android), Microsoft Graph y DPAPI vía FFI (Windows) |

## ✦ Hoja de ruta

- [x] Login con correo y Google + MFA obligatorio
- [x] Onboarding adaptativo, perfil con foto y datos de Google
- [x] Temas claro/oscuro con 7 paletas
- [x] Calendario mensual y sincronización del calendario del teléfono con Windows
- [x] Tareas: prioridades, subtareas, recurrencia y reprogramación rápida
- [x] Suplementos y medicación: dosis, anclaje a rutinas, adherencia y stock
- [x] Eventos con recordatorios escalonados, checklist y cuenta regresiva
- [x] Foto, nota e icono personalizado en tareas, eventos y suplementos
- [x] Notificaciones locales en Android y Windows con checklist del día
- [ ] Bandeja del sistema (Windows) y ciclos de suplementos
- [ ] Google Calendar/Tasks y Microsoft To Do

## ✦ Cómo contribuir

Todo cambio entra por **pull request** hacia `main`:

1. Trabaja en una rama propia (`feature/…`, `fix/…`, `docs/…`).
2. Antes de abrir el PR, `flutter analyze` y `flutter test` tienen que pasar. El CI los repite.
3. El PR incluye los comandos exactos para probarlo en Windows y Android.
4. Patrick lo revisa y lo prueba antes de fusionar.

Commits en estilo *Conventional Commits* (`feat:`, `fix:`, `docs:`…). La guía técnica y de producto completa está en [`CLAUDE.md`](CLAUDE.md).

<div align="center">
<br>
<sub>Hecho con 💜 · <b>Zynk</b>, sincroniza tu día con tu vida real.</sub>
</div>
