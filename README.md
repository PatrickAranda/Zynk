# Zynk

> *Sincroniza tu día con tu vida real.*

Zynk es una app multiplataforma (**Android y Windows**) de gestión personal, productividad y bienestar que se adapta al estilo de vida de cada usuario mediante un **motor adaptativo** basado en su perfil (horarios, tipo de jornada, entrenamientos, prioridades).

## Módulos

- **Hoy (dashboard adaptativo):** resumen priorizado según el perfil y la hora del día.
- **Tareas:** prioridad, subtareas, recurrencia y reprogramación rápida.
- **Calendario general:** vistas día/semana/mes con time-blocking.
- **Suplementos:** dosis, anclaje a rutinas, ciclos, adherencia y stock.
- **Eventos:** citas e hitos con recordatorios escalonados y cuenta regresiva.
- **Perfil y modos temporales:** Descanso, Enfoque, Viaje.

## Stack

Flutter 3.50 (Material 3) · Supabase (Auth, PostgreSQL con RLS, Realtime) · Riverpod · go_router · freezed.
Login con **correo** o **Google** vía Supabase Auth, con **verificación en dos pasos (TOTP) obligatoria**; integración futura con Google Calendar/Tasks y Outlook/Microsoft To Do.

## Puesta en marcha

0. Configura Supabase siguiendo [docs/supabase-setup.md](docs/supabase-setup.md) (proyecto, claves, esquema con RLS, login con correo/Google y MFA).
1. Copia `config/dev.example.json` a `config/dev.json` y rellena la URL y la *publishable/anon key* de tu proyecto Supabase. Ese archivo está ignorado por git; nunca subas la `service_role` key.
2. Ejecuta:

   ```bash
   flutter pub get
   flutter run -d windows --dart-define-from-file=config/dev.json
   flutter run -d android --dart-define-from-file=config/dev.json
   ```

   Sin `config/dev.json` la app arranca en modo local (sin login ni sincronización).
3. En Windows, compilar con plugins requiere activar el **Modo de desarrollador** (Configuración → Sistema → Para desarrolladores).

## Cómo contribuir

Todo cambio entra por **pull request** hacia `main`: se trabaja en una rama, el PR incluye los comandos para probarlo, y Patrick lo revisa y prueba antes de fusionar. Detalles en la sección 10 de [`CLAUDE.md`](CLAUDE.md).

## Estado

🚧 Esqueleto: shell responsivo (NavigationBar en móvil, NavigationRail en escritorio), tema por módulo y pantalla de login. El contexto técnico y de producto está en [`CLAUDE.md`](CLAUDE.md) y `Zynk_Contexto_Proyecto-v3.docx`.
