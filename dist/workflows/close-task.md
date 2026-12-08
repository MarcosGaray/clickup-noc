# Cerrar una tarea

## Precondiciones

1. `setup.completo = true`.
2. `doctor.ps1` en verde.
3. Permiso `cerrar` vigente sobre la lista, confirmado con `scripts/check-write.ps1`.
4. El usuario pidió cerrar, o confirmó que corresponde.
5. Tiempo registrado: al menos una entrada enviada para la tarea o una dispensa explícita del usuario registrada en `## Evidencia`.

## Pasos

### 1. Verificar el estado actual

Leer la tarea. Si ya está en un estado terminal, informarlo y no hacer nada.

### 2. Verificar el trabajo

Antes de cerrar, confirmar con el usuario:

- ¿Está terminado lo que la tarea pedía?
- ¿Queda algo pendiente?

Si queda algo pendiente, no se cierra: se documenta el pendiente en el cuerpo.

### 3. Actualizar la evidencia

Merge por sección. Se reemplaza solo `## Evidencia`; el resto del cuerpo queda intacto.

La evidencia contiene, en pasado y concreto:

- Qué se hizo.
- Qué se verificó y con qué resultado.
- Qué queda pendiente, si algo.
- Total de tiempo y desglose por fase con los identificadores de ClickUp, o `Tiempo: dispensa (motivo)`.

Sin credenciales, sin rutas personales, sin datos de otras áreas.

### 4. Cerrar el tiempo

Si hay una entrada activa:

1. Cerrarla.
2. Vincular la tarea si no la tenía.
3. Enviarla como entrada manual.

Si el cronómetro nativo está activo sobre esta tarea, no se registra tiempo: se avisa del riesgo de duplicar. Detalle en `track-time.md`.

Sin al menos una entrada enviada o una dispensa explícita del usuario en el cuerpo, la tarea no pasa a estado terminal. No se cierra "para después".

### 5. Estado terminal

Del perfil del área: `estados.cerrado`. Verificar que exista antes de escribir.

### 6. Fecha de fin con hora

Escribir la fecha de fin de desarrollo con fecha **y** hora, en la zona del usuario.

El campo solo muestra la hora si el payload lo declara:

```json
{ "value": 1796215500000, "value_options": { "time": true } }
```

### 7. Verificar

Leer la tarea y confirmar: estado, fecha de fin con hora y longitud del cuerpo. No se lee la tarea completa para "comprobar" si el cuerpo no cambió.

### 8. Informar

Tres líneas: estado, fecha de cierre, evidencia actualizada.

## Qué no se hace

- No se crea un comentario de cierre.
- No se cierra una tarea con pendientes sin decirlo.
- No se reabre una tarea cerrada sin pedido explícito.
- No se completa la fecha de cierre automática como sustituto de la fecha de fin.
