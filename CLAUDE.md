# CLAUDE.md — Zynk

> Fuente de verdad técnica y de producto para asistir en el desarrollo de **Zynk**.

## 1. Visión del Producto
**Zynk** es una aplicación multiplataforma (**Android y Windows**) de gestión personal, productividad y bienestar diseñada para sincronizar la organización diaria con el estilo de vida único de cada persona.

- **Principio rector:** *"Sincroniza tu día con tu vida real."* La aplicación se adapta al perfil del usuario, nunca al revés.
- **Diferenciador clave (Motor Adaptativo):** Al iniciar, el usuario configura su `UserProfile` (horarios de sueño/comidas, tipo de jornada, días de entrenamiento, prioridades y tono de alertas). Zynk ajusta dinámicamente el orden del dashboard `'Hoy'`, los recordatorios de suplementos y la densidad visual.

---

## 2. Módulos Principales
1. **Dashboard Adaptativo (`dashboard` — vista "Hoy"):** Resumen inteligente priorizado según el `UserProfile` y la hora del día, con check-ins de un toque.
2. **Tareas Personales (`tasks`):** Pendientes con prioridad, subtareas, recurrencia, estimación de duración/energía y reprogramación rápida.
3. **Calendario General (`calendar`):** Vistas diaria, semanal y mensual con *time-blocking* y capas filtrables (tareas, suplementos, eventos).
4. **Calendario de Suplementos (`supplements`):** Dosis, formato, anclaje por hora fija o momento de rutina (`en ayunas`, `desayuno`, `pre-entreno`, `post-entreno`, `antes de dormir`), reglas de días activos vs. descanso, ciclos, registro de adherencia y stock.
5. **Calendario de Eventos (`events`):** Hitos, citas y compromisos con recordatorios escalonados, cuenta regresiva y checklist preparatoria.
6. **Perfil y Modos Temporales (`profile`):** Configuración de estilo de vida y estados rápidos (`Día de Descanso`, `Modo Enfoque`, `Viaje`) que ajustan alertas sin sobrescribir la rutina base.

---

## 3. Stack Tecnológico y Plataformas
- **Framework:** Flutter (Dart, null-safety estricto) con **Material 3**.
- **Plataformas objetivo:** **Android** (móvil) y **Windows** (escritorio) desde una única base de código.
- **Backend y Sincronización:** **Supabase** (`supabase_flutter`) utilizando:
  - **Supabase Auth** para autenticación multidispositivo.
  - **PostgreSQL** con **Row Level Security (RLS)** para almacenamiento relacional seguro por usuario.
  - **Supabase Realtime** para sincronización instantánea entre Android y Windows.
- **Caché Local / Offline-First:** Persistencia local (ej. `drift` / SQLite o caché local estructurada) sincronizada con Supabase para garantizar funcionamiento sin conexión y respuesta inmediata en UI.
- **Ecosistema Google y Microsoft:** aprovecharlos al máximo: login con correo y Google vía Supabase Auth y, en fases siguientes, integración con Google Calendar/Tasks y Outlook/Microsoft To Do.
- **Gestión de Estado e Inyección:** `flutter_riverpod` (con `riverpod_annotation` si se usa generación de código).
- **Navegación:** `go_router` con soporte para layouts responsivos y deep links internos.
- **Modelos Inmutables:** `freezed` + `json_serializable` (mapeando `camelCase` en Dart a `snake_case` en PostgreSQL).
- **Notificaciones y Plataforma:**
  - **Android:** `flutter_local_notifications` + `timezone` para alertas locales programadas en segundo plano.
  - **Windows:** `window_manager` + `tray_manager` (minimizado a bandeja del sistema para mantener activos los recordatorios locales) + notificaciones nativas de escritorio.

---

## 4. Arquitectura de Carpetas (Feature-First Clean Architecture)
```text
lib/
├── main.dart
├── app/
│   ├── app.dart                  # MaterialApp.router, tema claro/oscuro
│   ├── router/                   # Configuración de GoRouter
│   └── theme/                    # ColorScheme, tipografía y tokens por módulo
├── core/
│   ├── adaptive/                 # Motor de reglas adaptativas (UserProfile -> UI/Alertas)
│   ├── constants/
│   ├── services/                 # Abstracciones de plataforma (Supabase, notificaciones, tray, sync)
│   ├── utils/
│   └── widgets/                  # Componentes compartidos y scaffold responsivo
└── features/
    ├── auth/
    ├── profile/
    ├── dashboard/
    ├── tasks/
    ├── calendar/
    ├── supplements/
    └── events/
        ├── data/                 # DataSources (Supabase + Local Cache), DTOs, RepositoryImpl
        ├── domain/               # Entities, Repository interfaces, UseCases
        └── presentation/         # Screens, Widgets, Riverpod Controllers/Providers
```

---

## 5. Reglas Multiplataforma (Android vs. Windows)
- **Compatibilidad obligatoria:** Antes de sugerir o agregar cualquier paquete en `pubspec.yaml`, verificar que soporte oficialmente **Android y Windows**.
- **Diseño Responsivo Real:**
  - **Compacto / Android (`< 600 dp`):** `NavigationBar` inferior, diseño de una columna, gestos *swipe* para completar/posponer y `ModalBottomSheet` para formularios rápidos.
  - **Expandido / Windows (`>= 840 dp`):** `NavigationRail` o sidebar colapsable, vistas multipanel (ej. calendario + panel lateral de tareas/detalle), diálogos centrados y soporte de atajos de teclado.
- **Aislamiento de APIs de plataforma:** Nunca dispersar `Platform.isWindows` o `Platform.isAndroid` en widgets de UI salvo en adaptadores de layout o detrás de servicios dedicados en `lib/core/services/`.
- **Sincronización y Offline-First:** Nunca bloquear la UI esperando respuesta de red; aplicar actualizaciones optimistas, guardar en caché local y escuchar cambios en tiempo real vía **Supabase Realtime** para mantener Android y Windows sincronizados.

---

## 6. Modelo de Datos Base (PostgreSQL / Supabase)
Todas las tablas se protegen con **Row Level Security (RLS)** filtrando por `user_id` (referencia a `auth.users(id)`) e incluyen `updated_at` (`timestamptz`) para trazabilidad de sincronización. En base de datos se usa `snake_case`:

- `user_profiles`: `id` (`user_id`), `wake_time`, `sleep_time`, `meal_windows` (`jsonb`), `lifestyle_type`, `training_days` (`int[]`), `focus_priorities` (`jsonb`), `notification_tone`, `density_mode`, `active_temp_mode`, `updated_at`.
- `tasks`: `id`, `user_id`, `title`, `description`, `priority`, `status`, `due_date`, `scheduled_slot`, `estimated_minutes`, `recurrence_rule`, `tags` (`text[]`), `subtasks` (`jsonb`), `completed_at`, `updated_at`.
- `calendar_blocks`: `id`, `user_id`, `title`, `start_time`, `end_time`, `linked_task_id` (FK a `tasks`), `category`, `is_recurring`, `color_tag`, `updated_at`.
- `supplements`: `id`, `user_id`, `name`, `dosage_amount`, `dosage_unit`, `format`, `anchor_type` (`fixed_time` | `routine_event`), `schedule_rule` (`daily` | `training_only` | `cycle`), `stock_remaining`, `notes`, `updated_at`.
- `supplement_logs`: `id`, `user_id`, `supplement_id` (FK a `supplements`), `scheduled_date_time`, `taken_at`, `status` (`taken` | `skipped` | `postponed`), `notes`, `device_origin`.
- `calendar_events`: `id`, `user_id`, `title`, `start_date`, `end_date`, `all_day`, `location`, `category`, `reminders` (`jsonb`), `linked_checklist` (`jsonb`), `countdown_enabled`, `updated_at`.

---

## 7. Identidad Visual (Tokens por Módulo)
Mantener estética minimalista, alta legibilidad y soporte completo para **Dark Mode** y **Light Mode**:
- **Tareas Personales:** Azul índigo / Pizarra (foco y ejecución).
- **Calendario General:** Gris grafito / Neutro (estructura base sin ruido visual).
- **Calendario de Suplementos:** Verde esmeralda / Teal (salud, bienestar y constancia).
- **Calendario de Eventos:** Ámbar / Coral suave (hitos y fechas clave).

---

## 8. Configuración Local y Comandos Frecuentes
- **Claves de Supabase:** viven en `config/dev.json` (ignorado por git), copiado de `config/dev.example.json`. Se inyectan con `--dart-define-from-file` y se leen en `lib/core/config/env.dart`. Solo la *publishable/anon key*; jamás la `service_role`.
- **Sin `config/dev.json`** la app arranca en *modo local*: sin login ni sincronización, útil para trabajar la UI.
- **Login:** correo + contraseña (confirmación con código de 6 dígitos) o Google vía Supabase Auth OAuth. Redirect de Google: `zynk://login-callback` en Android (intent-filter) y servidor local `http://127.0.0.1:47683/login-callback` en Windows (`lib/core/services/loopback_oauth_server.dart`). Más adelante: Google Calendar/Tasks y Outlook/Microsoft To Do.
- **MFA obligatorio:** TOTP para todos los usuarios. RLS exige sesión `aal2` en todas las tablas y el router (`AuthGate`) manda a `/mfa/enroll` o `/mfa/verify` hasta completarlo.
- **Material:** en Flutter 3.50 los widgets Material se importan desde `package:material_ui/material_ui.dart`.
- **Windows:** compilar con plugins requiere activar el *Modo de desarrollador* de Windows (symlinks). Además, Visual Studio necesita el componente *C++ ATL* (`atlbase.h`, lo usa `flutter_local_notifications_windows`).
- **Perfil y onboarding:** tras login + MFA, `AuthGate` manda a `/welcome` (formulario de bienvenida) si `user_profiles.onboarding_completed_at` es nulo. El perfil se cachea en el dispositivo (`shared_preferences`) y se sincroniza con Supabase; la foto vive en el bucket privado `avatars/<user_id>/`.
- **Tema:** claro/oscuro/sistema + paletas (`ZynkPalette`) por dispositivo en `appearanceProvider`, guardadas también en el perfil para nuevos dispositivos.
- **Calendarios externos:** Android lee los calendarios del teléfono con `device_calendar_plus` (excepción a la regla Android+Windows: solo Android, aislado tras `supportsDeviceCalendarProvider`) y, con sesión iniciada, los sube a `shared_calendar_events` (de 45 días atrás a 120 adelante, vía `phoneMirrorSyncProvider`, una fila por evento y `device_id` de la instalación); Windows los muestra en vivo vía Realtime sin configurar nada más. Opcionalmente, en Windows, conexión directa con Outlook / Calendario de Windows vía Microsoft Graph (OAuth PKCE, cliente público, `MS_CLIENT_ID` en `config/dev.json`, refresh token cifrado con DPAPI de Windows en `SecretStore`, sin dependencias nativas extra). Guía: `docs/outlook-calendar-setup.md`.
- **Tareas, eventos y suplementos:** cada módulo es una `SyncedCollection` (`lib/core/sync/synced_collection.dart`): caché en el dispositivo, cambios optimistas con cola de pendientes y Supabase Realtime para Android ↔ Windows. Reconecta sola (backoff), recarga al volver a primer plano (`syncBootstrapProvider`), reintenta los pendientes y pasa a Realtime el token `aal2` tras el MFA (Supabase no lo hace solo; sin eso RLS oculta los cambios del otro dispositivo). El estado y los errores (p. ej. migración sin aplicar) se ven en Ajustes → Sincronización (`syncStatusProvider`). Las fotos adjuntas viven en el bucket privado `attachments/<user_id>/` (`AttachmentStore`); icono (clave del catálogo `ItemIcons` o `emoji:…`) y color van en columnas `icon` / `color`.
- **Recordatorios:** `planReminders` (`lib/core/reminders/reminder_planner.dart`, función pura y testeada) calcula los avisos de los próximos 7 días; `reminderSchedulerProvider` los reprograma con `flutter_local_notifications` cada vez que cambian los datos (también los que llegan de otro dispositivo). Android: alarmas exactas, botones *Hecho* / *Posponer* (procesados aunque la app esté cerrada) y checklist fija del día. Windows: toasts programados en el sistema (suenan con la app cerrada). Cada tarea, evento y suplemento elige si suena como alarma (columna `alarm`); los sonidos de aviso y de alarma son por dispositivo (`reminderSoundProvider`; sonidos propios en `res/raw`, generados con `python tool/generate_sounds.py .`; en Windows sin MSIX solo sonidos del sistema). Icono de barra `ic_stat_zynk` y color de la paleta activa. Ajustes → *Avisos en este dispositivo* muestra lo programado y el último error. Mensajes tipo "Hoy te toca pecho en Smart Fit" salen de `UserProfile.trainingMessage`. Las alarmas usan `AndroidScheduleMode.alarmClock` (exentas de Doze y del límite de una alarma exacta cada ~9 min sin cargador); Ajustes → *Avisos con el celular desconectado* y un aviso en Hoy piden quitar la optimización de batería (`BackgroundReliability`, canal `zynk/background` en `MainActivity.kt`).
- **Estudios:** pestaña `/studies` (oculta si el perfil no estudia): clases de hoy con asistencia, rachas, evaluaciones (próximas / hechas) y horario semanal. Horario y evaluaciones viven en el perfil (`class_schedule`, `evaluations`; cada evaluación tiene `done` y `notes`, y su icono sale de `EvaluationType.fromTitle`). Edición vía `studiesActionsProvider`.
- **Asistencia y rachas:** la checklist marca *asistí / no asistí* en clases y gimnasio (`attendance_logs`, `SyncedCollection`, id derivado de tipo + sesión + día). `attendanceStats` (función pura y testeada) calcula la racha: un día pasado sin marcar o una falta la cortan; lo de hoy sin marcar no.
- **Rutinas en pausa:** Ajustes → *Rutinas diarias* pausa clases, gimnasio y trabajo (`user_profiles.paused_routines`) y cada tarea recurrente (`tasks.paused`). `classesOn` / `workOn` / `trainsOn` ya las respetan; `isTrainingDay` no (los suplementos de días de entreno siguen igual).
- **Clima:** `weatherProvider` (Open-Meteo, sin clave) en la tarjeta del día. Ubicación aproximada con `geolocator` (Android y Windows), redondeada a ~1 km; se guarda la última y se usa si la geolocalización está apagada (luego la institución o el gimnasio del perfil).
- **Suplementos y medicamentos:** dosis = cantidad + unidad (`DoseFormat.units`) + contenido por unidad (`strength`, p. ej. "15 g"); los medicamentos pueden tener fin de tratamiento (`ends_on`).
- **Toasts:** usar `ref.toast.success/info/warning/error(...)` (`lib/core/widgets/toast.dart`), nunca `SnackBar`. Los formularios se abren con `showAdaptiveForm` (bottom sheet en móvil, diálogo en escritorio, siempre en el navegador raíz).
- **Google Maps (gimnasio):** `GOOGLE_MAPS_API_KEY` en `config/dev.json`, clave restringida a *Places API (New)*. Sin clave, el usuario escribe el gimnasio a mano y se abre en Google Maps. Guía: `docs/google-maps-setup.md`.
- **VS Code:** `.vscode/launch.json` trae la configuración *Zynk* (con `config/dev.json`) y *Zynk (modo local)*.
- **Icono temporal:** se regenera con `python tool/generate_icons.py .` (requiere Pillow); también genera el icono de notificación y los del splash de Android. Al abrir, `StartupIntro` continúa el splash nativo con una animación corta.

```bash
# Ejecutar en Windows (escritorio)
flutter run -d windows --dart-define-from-file=config/dev.json

# Ejecutar en Android (dispositivo o emulador)
flutter run -d android --dart-define-from-file=config/dev.json

# Análisis estático y tests
flutter analyze
flutter test

# Generación de código (Freezed / Riverpod / JSON)
dart run build_runner build --delete-conflicting-outputs
```

---

## 9. Directrices de Trabajo para Claude
1. **Rol:** Actúa como Arquitecto de Producto, Diseñador UX/UI Responsivo y Desarrollador Senior en Flutter (Android y Windows) con experiencia en Supabase.
2. **Coherencia adaptativa:** Al diseñar una pantalla o flujo, pregúntate cómo se adapta al `UserProfile` y cómo se comporta tanto en móvil como en escritorio.
3. **Seguridad y Supabase:** Toda nueva tabla debe incluir políticas RLS por `user_id`. Nunca exponer la `service_role` key en el cliente Flutter; usar únicamente la `anon` key.
4. **Pragmatismo MVP:** Prioriza soluciones limpias, simples y funcionales para la Fase 1 (MVP) antes de añadir abstracciones o dependencias complejas.
5. **Idioma y estilo:** Responde y explica decisiones en **español** claro y directo; escribe todo el código, identificadores, nombres de archivos y comentarios técnicos en **inglés**.
6. **Calidad de código:** Evita widgets monolíticos (extrae sub-widgets reutilizables), usa `const` siempre que sea posible y mantén la lógica de negocio fuera de los widgets (en controladores/providers o casos de uso).
---

## 10. Metodología de Trabajo (Pull Requests)
Acordada con Patrick (`YellDiff`), dueño del repositorio. Es obligatoria para todo cambio:

1. **Nunca trabajar directo en `main`.** Todo cambio se hace en una rama propia (`feature/...`, `fix/...`, `docs/...` o la rama asignada a la sesión) y se entrega como **pull request** hacia `main`.
2. **Patrick revisa y prueba antes de fusionar.** Claude nunca hace push a `main` ni fusiona un PR; solo Patrick fusiona, después de probarlo.
3. **Cada PR incluye comandos de prueba.** La sección *Cómo probarlo* de la plantilla (`.github/pull_request_template.md`) lista los comandos exactos para traer la rama y probarla en Windows y/o Android, más los pasos manuales a verificar en la app. Al entregar un PR, Claude también da esos comandos en su respuesta.
4. **Verificación previa.** Antes de abrir o actualizar un PR, `flutter analyze` y `flutter test` deben pasar. El workflow de CI (`.github/workflows/ci.yml`) los repite en cada PR.
5. **Acreditar a Patrick en cada commit.** Todo commit lleva a Patrick como autor o, si no, la línea `Co-authored-by: Patrick <169085124+YellDiff@users.noreply.github.com>` al final del mensaje.
6. **Commits pequeños y descriptivos** (estilo *Conventional Commits*: `feat:`, `fix:`, `docs:`, `chore:`, `test:`), en inglés.

Comandos base para probar cualquier PR en el PC de Patrick:

```bash
git fetch origin
git switch <rama-del-pr>
flutter pub get
flutter analyze
flutter test
flutter run -d windows --dart-define-from-file=config/dev.json
flutter run -d android --dart-define-from-file=config/dev.json
```
