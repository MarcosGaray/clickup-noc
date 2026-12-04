# Entrevista de configuración

Se ejecuta la primera vez y cada vez que `state.completo` sea `false`. Es la **única** acción permitida hasta terminar.

## Reglas de la entrevista

1. **Un paso por vez.** No se avanza sin verificación del paso actual.
2. **Se guarda después de cada paso** en `state.json`. Si se interrumpe, se retoma desde el último paso confirmado.
3. **No se escribe nada en ClickUp** durante la entrevista, salvo la lectura de prueba del paso 2.
4. **No se piden credenciales en el chat.** Se pide la ruta del archivo.
5. **Si un paso falla, no se saltea.** Se explica el motivo y se detiene.

## Paso 0 · Entorno

Detectar y confirmar, en una sola respuesta:

- Sistema operativo y versión de PowerShell.
- Directorio del motor instalado.
- Directorio de configuración.
- Si existe `profile.json`: mostrar empresa, áreas y estado de configuración, y preguntar si se continúa o se reconfigura.

Reconfigurar **no borra permisos**. Los permisos se revocan explícitamente.

Al confirmar:

```json
{ "setup": { "paso": "no_iniciado", "completo": false, "fecha": null } }
```

## Paso 1 · Conectar el MCP

Objetivo: que el usuario entienda qué autoriza y por qué.

Explicación mínima, en lenguaje llano:

> El MCP es un conector entre tu agente y ClickUp. Se autoriza una vez con OAuth2: vos iniciás sesión en ClickUp y aprobás el acceso. El agente recibe un permiso temporal y no ve tu contraseña. Podés revocarlo cuando quieras desde tu cuenta de ClickUp.

Después:

1. Verificar que la herramienta MCP responde.
2. Leer la identidad: usuario, email y zona horaria.
3. Confirmar con el usuario que esa identidad es la correcta.
4. Si la zona horaria no es la esperada, **detenerse**. Todas las fechas dependen de ella.

Al confirmar: `setup.paso = "mcp_ok"`, y guardar usuario, workspace y zona en el perfil.

## Paso 2 · Lectura de prueba

Objetivo: probar identidad, workspace y permisos en una sola operación, sin dejar rastro.

Pedir al usuario:

> Pedime leer algo del espacio. Cualquier cosa que veas: una lista, una tarea, una carpeta.

Ejecutar la lectura y devolver **tres datos concretos**: nombre del elemento, ubicación y estado. No resumir ni interpretar.

Si la lectura falla: no se avanza. Se informa el error exacto.

Al confirmar: `setup.paso = "lectura_ok"`.

## Paso 3 · Rol

Pregunta única:

> ¿Trabajás en desarrollo de sistemas?

- **No:** se continúa con configuración de operación. Sin API obligatoria, sin proyectos.
- **Sí:** se habilita la rama de proyectos y se ofrece configurar el canal API.

Nunca se asume por el directorio, por el correo ni por el nombre del equipo.

Al confirmar: `setup.paso = "rol"`.

## Paso 4 · Áreas

Objetivo: declarar qué áreas son propias y cuáles ajenas.

1. Pedir al usuario que indique las carpetas o listas donde trabaja habitualmente.
2. Resolver cada una **desde la lista hacia arriba**: leer la lista, obtener su carpeta y su space. No listar spaces.
3. Confirmar el nombre visible de cada una.
4. Marcar `alcance: propia` o `ajena` según lo que diga el usuario.
5. Para cada área propia, resolver estados y campos desde la lista real.

Prohibido inventar un área, una lista o un estado. Si no se puede leer, no se declara.

Al confirmar: `setup.paso = "areas"`.

## Paso 5 · Proyectos (solo si es desarrollador)

1. Preguntar en qué proyectos trabaja.
2. Pedir el directorio local de cada uno.
3. Verificar que el directorio existe.
4. Guardar `slug`, `root`, `area` y las listas asociadas.
5. Revisar si el proyecto ya tiene skill propia en `.agents/skills/clickup-noc-<slug>/SKILL.md`.
   - Si existe y declara `extends: clickup-noc`: registrarla en `proyectos[].skill`.
   - Si existe sin `extends`: informar que no se mezcla y preguntar si se usa igual.
   - Si no existe: ofrecer crearla con `scripts\install-project.ps1`. No crearla sin pedido.
6. Si se crea, el usuario completa los identificadores. La entrevista no los inventa.

Los directorios son de la máquina. No se sincronizan, no se publican, no se comparten.

Si un directorio no existe, se advierte pero no se bloquea: puede estar en otro equipo.

Al confirmar: `setup.paso = "proyectos"`.

## Paso 6 · Permisos iniciales

Preguntar, uno por uno, qué quiere habilitar. Nunca otorgar por defecto.

| Operación | Pregunta |
|---|---|
| `crear` | ¿Querés que pueda crear tareas en `<lista>`? |
| `actualizar` | ¿Querés que pueda modificar tareas existentes? |
| `cerrar` | ¿Querés que pueda cerrar tareas? |
| `comentar` | ¿Querés que pueda comentar? (por defecto no) |
| `time_tracking` | ¿Querés que registre tiempo en tareas de desarrollo? |
| `archivar` | No se ofrece. Se pide en el momento. |
| `eliminar` | No se ofrece. Se pide en el momento. |

Cada permiso se registra con fecha, motivo y alcance.

## Paso 7 · Cierre

1. Ejecutar `doctor.ps1`.
2. Si falla, no se marca completo.
3. Si pasa, escribir `setup.completo = true`, `setup.paso = "completo"` y la fecha.
4. Informar en tres líneas: áreas configuradas, permisos otorgados, cómo se revoca un permiso.
5. Recordar una sola cosa: la skill no va a actuar sin pedido.

## Reanudación

| Estado guardado | Se retoma en |
|---|---|
| `no_iniciado` | Paso 0 |
| `mcp_ok` | Paso 2 |
| `lectura_ok` | Paso 3 |
| `rol` | Paso 4 |
| `areas` | Paso 5, o paso 6 si no es desarrollador |
| `proyectos` | Paso 6 |
| `completo` | Nada: ya está configurada |
