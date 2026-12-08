# Autenticación por MCP

> Reglas `AUTH-01` a `AUTH-04`.

## AUTH-01 · El MCP es el canal primario

La conexión MCP se configura en el cliente del agente, no en esta skill. La skill no guarda credenciales de MCP.

Verificación mínima al configurar:

- La herramienta responde.
- Devuelve el usuario autenticado.
- El usuario tiene zona horaria definida.

Si la zona horaria no es la esperada, se detiene la configuración: todas las fechas dependen de eso.

## AUTH-02 · Identidad antes de operar

La primera llamada de cada sesión es una lectura de identidad. Se registra en `state.json` el usuario, el workspace y la zona horaria.

Si el usuario autenticado no es el que configura la skill, se avisa antes de continuar. Un agente operando con la identidad equivocada escribe en nombre de otra persona.

## AUTH-03 · El MCP no es obligatorio si hay API

Si el MCP no está disponible pero hay token de API validado, la skill opera por API. Nunca por los dos a la vez para la misma operación.

Si no hay ninguno de los dos, la skill queda en modo lectura y lo informa.

## AUTH-04 · Compuerta antes de mutar por MCP

Antes de crear, actualizar, cerrar, comentar, documentar, registrar tiempo, archivar o eliminar por MCP, se ejecuta `scripts/check-write.ps1` con el destino y la operación.

La herramienta MCP no consulta `grants.json`: el cliente lo hace con un hook pre-tool o el agente ejecuta la compuerta antes de la llamada. Un resultado denegado detiene la operación; uno permitido no reemplaza la confirmación de `GRD-04` ni la verificación posterior.

Sin hook del cliente, la compuerta es precondición verificable y evidencia, no intercepción. Omitirla es violar `GRD-02`.
