# Buscar el gimnasio con Google Maps

Zynk usa la **Places API (New) → Text Search** para encontrar el gimnasio del
usuario (perfil → Actividad → *¿Dónde entrenas?*) y así poder recordarle
"Hoy te toca pecho en Smart Fit". Es opcional: sin clave se puede escribir el
nombre a mano y abrirlo en Google Maps.

1. Entra a [Google Cloud Console](https://console.cloud.google.com/) y crea (o
   elige) un proyecto con facturación activa. Places tiene una cuota mensual
   gratuita.
2. **APIs y servicios → Biblioteca →** activa **Places API (New)**.
3. **APIs y servicios → Credenciales → Crear credenciales → Clave de API**.
4. Edita la clave:
   - **Restricciones de API:** solo *Places API (New)*.
   - Opcional: un límite diario de solicitudes en *Cuotas*.
5. Copia la clave en `config/dev.json`:

   ```json
   "GOOGLE_MAPS_API_KEY": "AIza..."
   ```

6. Vuelve a ejecutar la app con `--dart-define-from-file=config/dev.json`.

La clave viaja dentro de la app (como cualquier clave de cliente), por eso debe
quedar restringida a Places API (New). Solo se piden los campos `id`,
`displayName`, `formattedAddress` y `location`.
