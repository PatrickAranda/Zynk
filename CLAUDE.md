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
- **Backend y Sincronización:** **Firebase** (`firebase_auth`, `cloud_firestore`) con persistencia offline nativa (*offline-first*) y sincronización en tiempo real entre dispositivos.
- **Gestión de Estado e Inyección:** `flutter_riverpod` (con `riverpod_annotation` si se usa generación de código).
- **Navegación:** `go_router` con soporte para layouts responsivos y deep links internos.
- **Modelos Inmutables:** `freezed` + `json_serializable` (o clases inmutables limpias con `copyWith` / `toJson` / `fromJson`).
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
│   ├── services/                 # Abstracciones de plataforma (notificaciones, tray, sync)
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
        ├── data/                 # DataSources (Firestore), DTOs, RepositoryImpl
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
- **Offline-First:** Nunca bloquear la UI esperando confirmación de red en Firestore; confiar en la caché local y los *streams* en tiempo real para reflejar cambios al instante entre teléfono y PC.

---

## 6. Modelo de Datos Base (Firestore)
Todas las colecciones de usuario viven bajo `users/{userId}/...` e incluyen `updatedAt` (timestamp) para trazabilidad de sincronización:
- `UserProfile`: `wakeTime`, `sleepTime`, `mealWindows[]`, `lifestyleType`, `trainingDays[]`, `focusPriorities`, `notificationTone`, `densityMode`, `activeTempMode`, `updatedAt`.
- `Task`: `id`, `title`, `description`, `priority`, `status`, `dueDate`, `scheduledSlot`, `estimatedMinutes`, `recurrenceRule`, `tags[]`, `subtasks[]`, `completedAt`, `updatedAt`.
- `CalendarBlock`: `id`, `title`, `startTime`, `endTime`, `linkedTaskId`, `category`, `isRecurring`, `colorTag`, `updatedAt`.
- `Supplement`: `id`, `name`, `dosageAmount`, `dosageUnit`, `format`, `anchorType` (`fixed_time` | `routine_event`), `scheduleRule` (`daily` | `training_only` | `cycle`), `stockRemaining`, `notes`, `updatedAt`.
- `SupplementLog`: `id`, `supplementId`, `scheduledDateTime`, `takenAt`, `status` (`taken` | `skipped` | `postponed`), `notes`, `deviceOrigin`.
- `CalendarEvent`: `id`, `title`, `startDate`, `endDate`, `allDay`, `location`, `category`, `reminders[]`, `linkedChecklist[]`, `countdownEnabled`, `updatedAt`.

---

## 7. Identidad Visual (Tokens por Módulo)
Mantener estética minimalista, alta legibilidad y soporte completo para **Dark Mode** y **Light Mode**:
- **Tareas Personales:** Azul índigo / Pizarra (foco y ejecución).
- **Calendario General:** Gris grafito / Neutro (estructura base sin ruido visual).
- **Calendario de Suplementos:** Verde esmeralda / Teal (salud, bienestar y constancia).
- **Calendario de Eventos:** Ámbar / Coral suave (hitos y fechas clave).

---

## 8. Comandos Frecuentes
```bash
# Ejecutar en Windows (escritorio)
flutter run -d windows

# Ejecutar en Android (dispositivo o emulador)
flutter run -d android

# Análisis estático y tests
flutter analyze
flutter test

# Generación de código (Freezed / Riverpod / JSON)
dart run build_runner build --delete-conflicting-outputs
```

---

## 9. Directrices de Trabajo para Claude
1. **Rol:** Actúa como Arquitecto de Producto, Diseñador UX/UI Responsivo y Desarrollador Senior en Flutter (Android y Windows).
2. **Coherencia adaptativa:** Al diseñar una pantalla o flujo, pregúntate cómo se adapta al `UserProfile` y cómo se comporta tanto en móvil como en escritorio.
3. **Pragmatismo MVP:** Prioriza soluciones limpias, simples y funcionales para la Fase 1 (MVP) antes de añadir abstracciones o dependencias complejas.
4. **Idioma y estilo:** Responde y explica decisiones en **español** claro y directo; escribe todo el código, identificadores, nombres de archivos y comentarios técnicos en **inglés**.
5. **Calidad de código:** Evita widgets monolíticos (extrae sub-widgets reutilizables), usa `const` siempre que sea posible y mantén la lógica de negocio fuera de los widgets (en controladores/providers o casos de uso).
