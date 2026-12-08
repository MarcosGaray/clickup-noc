# Registrar tiempo

## Regla base

El agente **no usa el cronómetro nativo** de ClickUp. Es único por usuario: arrancar uno detiene el anterior, sin aviso. Si dos agentes o una persona lo usan, el registro se pierde.

El agente registra **localmente** y envía **entradas manuales** por API.

## Cuándo se registra

| Momento | Acción |
|---|---|
| Antes de crear la tarea | Verificar `time_tracking` y abrir `planificacion` |
| Empieza la planificación | Abrir entrada `planificacion` |
| Pasa a desarrollo | Cerrar `planificacion`, abrir `desarrollo`, escribir fecha de inicio |
| Pasa a pruebas | Cerrar `desarrollo`, abrir `pruebas` |
| Cierra la tarea | Cerrar la última, escribir fecha de fin, enviar |
| El usuario lo pide | Cerrar y enviar lo que esté abierto |

## Antes de abrir una entrada

```
1. Leer el cronómetro nativo. Solo lectura.
2. ¿Activo en la misma tarea?
   - Sí: no registrar. Avisar que duplicaría el cómputo.
3. ¿Activo en otra tarea?
   - No tocarlo. Registrar local igual.
4. Compuerta: check-write.ps1 -TargetId <lista> -Operation time_tracking -Json
5. Abrir la entrada local.
```

Si la compuerta niega, no se abre la entrada ni se inicia el trabajo: se pide autorización y se registra el permiso. La única excepción es una dispensa explícita del usuario, que se escribe en `## Evidencia`.

## Comandos

```powershell
. dist\scripts\ClickUpConfig.ps1
. dist\scripts\ClickUpApi.ps1
. dist\scripts\ClickUpTime.ps1

# Abrir planificación (la tarea puede no existir todavía)
Start-ClickUpTimeEntry -WorkId 'propuesta-x' -Phase planificacion -Description 'Planificación'

# Al crear la tarea: vincularla

# Cambio de fase
Stop-ClickUpTimeEntry
Start-ClickUpTimeEntry -TaskId '<id>' -ListId '<lista>' -Phase desarrollo -Description 'Implementación'

# Cerrar y enviar
Stop-ClickUpTimeEntry
Send-ClickUpTimeEntry -Id '<id>' -DryRun     # revisar payload
Send-ClickUpTimeEntry -Id '<id>'             # enviar
```

## Fechas

- `Fecha Planificación` = inicio de la entrada de planificación. Si la tarea no existe, se usa el inicio guardado con el identificador de trabajo.
- `Fecha Inicio Desarrollo` = cambio a la fase de desarrollo.
- `Fecha Fin Desarrollo` = cierre de la tarea.

Nunca se usa el momento de creación de la tarea como inicio de planificación.

## Pendientes

Al iniciar sesión:

```powershell
Get-ClickUpPendingTimeEntries
```

Se informan con tarea, fase y duración. No se envían solos: cada uno se confirma.

## Gate de cierre

Una tarea no pasa a estado terminal sin al menos una entrada enviada o una dispensa explícita en `## Evidencia`.

Al cerrar:

1. Cerrar la entrada activa.
2. Enviar todas las entradas cerradas de la tarea.
3. Escribir en `## Evidencia` el total, el desglose por fase y los identificadores de ClickUp.

Si el usuario dispensa el registro, se escribe `Tiempo: dispensa (motivo)` y no se inventan duraciones.

## Errores

| Error | Causa | Qué hacer |
|---|---|---|
| Ya hay una entrada activa | Se abrió otra sin cerrar | Cerrar la anterior |
| La entrada no tiene tarea | Se planificó antes de crear la tarea | Vincular la tarea y reintentar |
| Sin permiso `time_tracking` | Falta el permiso en la lista | Pedir autorización y registrarla |
| Cronómetro activo en la misma tarea | El usuario está cronometrando | No registrar; avisar |
