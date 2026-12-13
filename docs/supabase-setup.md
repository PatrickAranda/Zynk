# Configuración de Supabase para Zynk

Guía paso a paso para dejar el backend listo: proyecto, claves, esquema con RLS,
login con **correo o Google** (Microsoft opcional) y **verificación multifactor (MFA)**.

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
- **Redirect URLs → Add URL:** `zynk://login-callback`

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

## 7. Login con Microsoft (opcional)

El esqueleto ya tiene el botón. Si lo quieres mantener:

1. <https://entra.microsoft.com> → **App registrations → New registration**:
   - **Supported account types:** *Accounts in any organizational directory and
     personal Microsoft accounts*.
   - **Redirect URI (Web):** `https://<ref>.supabase.co/auth/v1/callback`
2. **Certificates & secrets → New client secret** y copia el **Value** (no el ID).
3. En Supabase: **Authentication → Sign In / Providers → Azure** → activa, pega
   **Application (client) ID** y el secreto; deja **Azure Tenant URL** vacío
   (cuentas personales y de empresa).

## 8. Verificación multifactor (MFA)

**Authentication → Multi-Factor** (o *Sign In / Providers → Multi-Factor*):

- **App Authenticator (TOTP):** *Enabled* (gratis; funciona con Google
  Authenticator, Microsoft Authenticator, 1Password, etc.).
- **Phone (SMS):** déjalo desactivado (tiene coste y requiere proveedor SMS).
- **Maximum number of factors per user:** 10 (por si el usuario registra
  móvil y PC por separado).

Flujo en la app (siguiente PR):

1. Tras registrarse (correo o Google), la app obliga a activar MFA antes de
   entrar: muestra un QR (`auth.mfa.enroll`) y pide el primer código
   (`challengeAndVerify`).
2. En cada nuevo inicio de sesión la app pide el código de 6 dígitos antes de
   mostrar datos (sube la sesión a `aal2`).
3. La base de datos ya lo exige gracias a las políticas de la sección 3.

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
