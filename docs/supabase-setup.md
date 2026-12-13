# Configuración de Supabase para Zynk

Guía paso a paso para dejar el backend listo: proyecto, claves, esquema con RLS,
login con **correo o Google** y **verificación multifactor (MFA) obligatoria**.

> Las claves secretas (`service_role` / `sb_secret_...`, secretos de OAuth)
> **nunca** van al repo, a `config/dev.json` ni al chat. En la app solo vive la
> *publishable key*.

---

## 1. Organización y proyecto

1. En <https://supabase.com/dashboard> → **New organization**: nombre `Zynk`, plan **Free**.
2. **New project**:
   - **Name:** `zynk`
   - **Database password:** genera una fuerte y guárdala en tu gestor de contraseñas.
   - **Region:** la más cercana a ti (para Chile: `South America (São Paulo)`).
   - **GitHub (optional):** no lo conectes por ahora; las migraciones se aplican a mano.
   - **Data access:** deja marcado *Enable Data API*, marca *Enable RLS on new
     tables automatically* y deja **sin marcar** *Grant API access to new tables
     automatically* (la migración da los permisos justos de forma explícita).
3. Espera a que el proyecto termine de crearse (1–2 min).

## 2. Claves para la app (`config/dev.json`)

1. **Project Settings → API Keys**.
2. Copia la **Publishable key** (`sb_publishable_...`). Si tu proyecto solo
   muestra claves *legacy*, usa la `anon` key.
3. **Project Settings → Data API** (o la página principal del proyecto): copia la
   **Project URL** (`https://<ref>.supabase.co`).
4. En tu PC:

   ```bash
   copy config\dev.example.json config\dev.json   # Windows
   ```

   y rellena:

   ```json
   {
     "SUPABASE_URL": "https://<ref>.supabase.co",
     "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_...",
     "AUTH_REDIRECT_URL": "zynk://login-callback"
   }
   ```

## 3. Esquema de base de datos

> **Con la integración de GitHub activada** (*Project Settings → Integrations →
> GitHub*, directorio `.`, rama `main`), la migración se aplica sola al fusionar
> el PR en `main`. En ese caso no la pegues a mano: fallaría porque las tablas
> ya existirían. Sin la integración, sigue estos pasos:

1. **SQL Editor → New query**.
2. Pega todo el contenido de
   [`supabase/migrations/20261213000000_initial_schema.sql`](../supabase/migrations/20261213000000_initial_schema.sql)
   y pulsa **Run**.
3. Comprueba en **Table Editor** que existen las 7 tablas
   (`user_profiles`, `tasks`, `calendar_blocks`, `supplements`,
   `supplement_logs`, `calendar_events`, `adaptive_rules`) y que cada una muestra
   **RLS enabled**.

Qué hace la migración:

- Cada fila pertenece a un `user_id` y RLS solo deja leer/escribir las propias.
- `updated_at` se actualiza solo (trigger) para la sincronización.
- Todas las tablas se publican en **Realtime** (Android ↔ Windows).
- **MFA obligatorio en la base de datos:** los datos solo son accesibles con una
  sesión `aal2`, es decir, después de introducir el código TOTP. Una cuenta que
  aún no configuró MFA no ve ni guarda nada. Aunque alguien robe la contraseña,
  sin el segundo factor no ve nada.

## 4. URLs de autenticación

**Authentication → URL Configuration**:

- **Site URL:** `zynk://login-callback`
- **Redirect URLs → Add URL:**
  - `zynk://login-callback` (Android)
  - `http://127.0.0.1:47683/**` (Windows: la app escucha en ese puerto local
    mientras dura el login con Google)

## 5. Registro con correo electrónico

**Authentication → Sign In / Providers → Email**:

- **Enable Email provider:** activado.
- **Confirm email:** activado (el usuario confirma su correo antes de entrar).
- **Secure email change:** activado.
- **Minimum password length:** 10 y en **Password requirements** elige
  *letras minúsculas, mayúsculas y dígitos*.
- **Leaked password protection:** actívalo si tu plan lo permite.

Confirmación por **código** (recomendado, funciona igual en Android y Windows sin
depender del deep link): **Authentication → Emails → Templates → Confirm signup**
y añade el código al cuerpo:

```html
<h2>Confirma tu cuenta de Zynk</h2>
<p>Tu código de verificación es: <strong>{{ .Token }}</strong></p>
```

> El correo integrado de Supabase sirve para pruebas pero tiene un límite muy
> bajo de envíos por hora. Antes de abrir la app a más gente, configura un SMTP
> propio en **Project Settings → Authentication → SMTP Settings** (Resend,
> Brevo, etc.).

## 6. Login con Google

**En Google Cloud Console** (<https://console.cloud.google.com>):

1. Crea un proyecto `Zynk`.
2. **APIs & Services → OAuth consent screen** (Google Auth Platform):
   tipo **External**, nombre `Zynk`, tu correo de soporte; scopes
   `openid`, `email`, `profile`. Mientras esté en *Testing*, añade tu cuenta
   como *test user*.
3. **Clients → Create client** → tipo **Web application**:
   - **Authorized redirect URIs:** `https://<ref>.supabase.co/auth/v1/callback`
4. Copia **Client ID** y **Client secret**.

**En Supabase:** **Authentication → Sign In / Providers → Google** → activa,
pega Client ID y Client secret → **Save**.

### 6.1 Datos del perfil desde Google (nombre, foto y cumpleaños)

Nombre completo y foto llegan solos con los scopes `email profile`. La **fecha de
nacimiento** necesita un permiso extra que la app ya pide al iniciar sesión
(`https://www.googleapis.com/auth/user.birthday.read`):

1. **APIs & Services → Library** → busca **Google People API** → **Enable**.
2. **Google Auth Platform → Data access → Add or remove scopes** → marca
   `.../auth/user.birthday.read` → **Update** → **Save**.
3. Mientras la app esté en *Testing* no hace falta verificación de Google;
   la pantalla de consentimiento mostrará el permiso de cumpleaños.

Si no haces estos pasos el login sigue funcionando: la fecha simplemente no se
autocompleta y el usuario la escribe en el formulario de bienvenida. La fecha
solo se lee si la cuenta de Google la tiene completa (con año).

## 7. Verificación multifactor (MFA)

**Authentication → Multi-Factor** (o *Sign In / Providers → Multi-Factor*):

- **App Authenticator (TOTP):** *Enabled* (gratis; funciona con Google
  Authenticator, Microsoft Authenticator, 1Password, etc.).
- **Phone (SMS):** déjalo desactivado (tiene coste y requiere proveedor SMS).
- **Maximum number of factors per user:** 10 (por si el usuario registra
  móvil y PC por separado).

Flujo en la app:

1. Tras registrarse (correo o Google), la app obliga a activar MFA antes de
   entrar (`/mfa/enroll`): muestra un QR y la clave para escribirla a mano, y
   pide el primer código.
2. En cada nuevo inicio de sesión la app pide el código de 6 dígitos
   (`/mfa/verify`) antes de mostrar datos (sube la sesión a `aal2`).
3. La base de datos ya lo exige gracias a las políticas de la sección 3.

## 8. Fotos de perfil (Storage)

La migración `20261214000000_profile_onboarding_and_avatars.sql` crea el bucket
privado **`avatars`** (PNG/JPEG/WebP, máx. 2 MB) y sus políticas: cada usuario
solo lee y escribe dentro de su carpeta `<user_id>/` y, como en las tablas, solo
con sesión `aal2`. Con la integración de GitHub se aplica sola al fusionar; sin
ella, pégala en **SQL Editor** como en la sección 3. Comprueba en **Storage**
que aparece el bucket `avatars` marcado como privado.

## 8b. Tareas, eventos, suplementos y fotos adjuntas

La migración `20261216000000_planner_items.sql` agrega a `tasks`,
`calendar_events` y `supplements` las columnas de icono, color, nota y foto,
la medicación (`supplements.kind`), varias tomas al día (`dose_times`), la
rutina de entrenamiento, el gimnasio, las clases, las evaluaciones y el horario
laboral en `user_profiles`, y el bucket privado **`attachments`** (PNG/JPEG/WebP,
máx. 5 MB) con las mismas reglas que `avatars`.

Se puede ejecutar dos veces sin error: si quieres probar un PR antes de
fusionarlo, pégala en **SQL Editor** y la integración de GitHub la volverá a
aplicar sin problemas al fusionar.

## 9. Verificación rápida

1. **Authentication → Users → Add user → Create new user** con un correo de
   prueba, o regístrate desde la app.
2. Ejecuta la app:

   ```bash
   flutter run -d windows --dart-define-from-file=config/dev.json
   ```

3. En **SQL Editor**, como `postgres`, comprueba que no hay filas huérfanas:

   ```sql
   select count(*) from public.tasks where user_id is null;
   ```
