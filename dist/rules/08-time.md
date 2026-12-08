# Tiempo

> Reglas `TIME-01` a `TIME-08`.

## TIME-01 · El cronómetro nativo no se toca

ClickUp tiene **un solo cronómetro por usuario**. Iniciar uno detiene el anterior, sin aviso y sin posibilidad de recuperarlo.

El agente **nunca** inicia, detiene ni modifica el cronómetro nativo. Puede consultarlo, solo lectura, para informar.

## TIME-02 · Registro local primero, envío después

Cada sesión escribe su propio archivo:

```
%USERPROFILE%\.config\clickup-noc\time\<sesión>.json
```

El envío a ClickUp es una **entrada manual** con inicio y fin explícitos. No crea, no detiene y no consulta el cronómetro.

Dos agentes pueden registrar en paralelo sin pisarse: el único estado compartido es la tarea, y eso ya está cubierto por permisos.

**Gate de permiso.** Antes de abrir una entrada se consulta la compuerta de escritura sobre la lista destino y la operación `time_tracking` (`scripts/check-write.ps1 -TargetId <lista> -Operation time_tracking`). Si la decisión es negativa, se pide autorización y se registra el permiso. Sin permiso ni dispensa explícita del usuario, no se abre la entrada ni se inicia el trabajo.

## TIME-03 · Cronómetro activo

Si al iniciar el trabajo hay un cronómetro nativo activo:

- Se informa en qué tarea está y cuánto lleva.
- **No se detiene.**
- **No se modifica.**

El cronómetro puede ser del usuario o de otro agente. En cualquiera de los dos casos, no es del agente que está operando.

## TIME-04 · Misma tarea: no se duplica

Si el cronómetro activo pertenece a la **misma tarea** que se va a registrar, no se crea entrada.

Se avisa: registrar tiempo en paralelo duplicaría el cómputo. La decisión de qué hacer es del usuario.

## TIME-05 · Una entrada por fase

Fases válidas: `planificacion`, `desarrollo`, `pruebas`.

Una sola entrada activa por sesión. Al cambiar de fase se cierra la anterior y se abre la siguiente.

**Gate de cierre.** Al pasar a un estado terminal se cierra la última entrada y se envían todas las pendientes de la tarea. Sin al menos una entrada enviada o una dispensa explícita registrada en `## Evidencia`, la tarea no se cierra.

## TIME-06 · Las fechas salen del registro real

| Fecha | Origen |
|---|---|
| Fecha de planificación | Inicio de la entrada de planificación |
| Fecha de inicio de desarrollo | Cambio a la fase de desarrollo |
| Fecha de fin de desarrollo | Cierre de la tarea |

La planificación puede empezar **antes de que la tarea exista**. En ese caso el inicio se guarda localmente con un identificador de trabajo y se usa al crear la tarea.

Prohibido usar el momento de creación de la tarea como inicio de planificación.

## TIME-07 · Exactas, sin redondear

La duración registrada es la real, en milisegundos. Si se muestra en minutos, el redondeo es solo de presentación y no se guarda.

## TIME-08 · Entradas pendientes

Al iniciar sesión se listan las entradas cerradas sin enviar, con tarea, fase y duración.

Se informan. **No se envían solas**: cada envío se confirma, porque una entrada mal atribuida es más difícil de corregir que de crear.

Al cerrar una tarea no puede quedar ninguna entrada cerrada sin enviar: se envían en la misma sesión.

## Evidencia del tiempo

El cuerpo de la tarea incluye, en `## Evidencia`, el total registrado y el desglose por fase con los identificadores de las entradas de ClickUp. Si el usuario dispensa el registro, se escribe `Tiempo: dispensa (motivo)` con sus palabras.

Sin ese bloque la tarea no se considera documentada, aunque el estado permita cerrarla.
