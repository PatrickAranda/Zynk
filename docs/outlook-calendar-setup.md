# Conectar Outlook / Calendario de Windows (Microsoft Graph)

> **Opcional.** Si inicias sesión en Zynk para Android y activas
> *Calendarios del teléfono*, esos eventos ya aparecen en Windows a través de
> tu cuenta, sin registrar nada en Microsoft. Esta guía solo hace falta si
> quieres que Windows lea Outlook directamente. Mientras `MS_CLIENT_ID` no
> esté en `config/dev.json`, la opción de Outlook no se muestra.

En Windows, Zynk lee tu calendario de Outlook (el mismo que muestra la app
Calendario de Windows) directamente desde Microsoft, sin exportar archivos.
Usa OAuth con PKCE como *cliente público*: **no hay secreto**, solo un
*Application (client) ID*, que no es confidencial.

## 1. Registrar la app en Microsoft Entra (una vez)

1. Entra a <https://entra.microsoft.com> (o <https://portal.azure.com> →
   **Microsoft Entra ID**) con tu cuenta Microsoft.
2. **Applications → App registrations → New registration**:
   - **Name:** `Zynk`
   - **Supported account types:** *Accounts in any organizational directory
     and personal Microsoft accounts* (para que funcionen cuentas
     @outlook.com / @hotmail.com y de trabajo).
   - **Redirect URI:** plataforma **Public client/native (mobile & desktop)**
     y la URL `http://localhost/calendar-callback`
     (Microsoft ignora el puerto en `localhost`; Zynk escucha en el 47684).
   - **Register**.
3. En **Overview** copia el **Application (client) ID**.
4. **Authentication → Advanced settings → Allow public client flows:** *Yes* →
   **Save**.
5. **API permissions:** deben estar `User.Read` (ya viene) y añade
   **Microsoft Graph → Delegated → `Calendars.Read`** (no requiere
   consentimiento de administrador para cuentas personales).

## 2. Configurar la app

En `config/dev.json` añade:

```json
"MS_CLIENT_ID": "<Application (client) ID>"
```

## 3. Usarlo

**Ajustes → Calendarios externos → Outlook / Calendario de Windows →
Conectar**. Se abre el navegador, inicias sesión, aceptas el permiso de leer
tu calendario y vuelves a Zynk. Los eventos de los próximos 30 días aparecen
en **Calendario** y en **Hoy**.

- El *refresh token* se guarda cifrado con DPAPI de Windows (solo tu usuario
  de Windows en este PC puede descifrarlo); nunca en Supabase ni en el repo.
- **Desconectar** borra el token del equipo. Para revocar el acceso del todo:
  <https://account.live.com/consent/Manage> (cuenta personal) o
  <https://myapps.microsoft.com> (cuenta de trabajo).
- Es de solo lectura: Zynk no crea ni modifica eventos en Outlook.

En Android no hace falta nada de esto: Zynk lee los calendarios que ya tiene
el teléfono (Google, Outlook, Samsung…) con el permiso de calendario.
