# Crear una tarea

## Precondiciones

1. `setup.completo = true`.
2. `doctor.ps1` en verde.
3. Permiso `crear` vigente sobre la lista destino, confirmado con `scripts/check-write.ps1`.
4. La lista existe y pertenece a un área declarada.
5. Permiso `time_tracking` vigente sobre la lista destino. Si falta, se pide antes de crear; sin permiso ni dispensa explícita no se inicia el trabajo (`rules/08-time.md`).

Si falta cualquiera, no se crea.

## Pasos

### 1. Resolver la lista

La lista sale del perfil, no de una suposición. Si el usuario no dijo dónde, preguntar y ofrecer las listas del área correspondiente.

Nunca crear en la primera lista que aparezca.

### 2. Resolver el estado inicial

Del perfil del área: `estados.abierto`. Verificar que exista en la lista antes de usarlo.

### 3. Armar el cuerpo

```
- [ ] Describir escenario y objetivo
- [ ] Planificar
- [ ] Implementar
- [ ] Verificar
- [ ] Documentar

## Escenario
## Objetivo
## Alcance
## Criterios de aceptación
## Evidencia
```

Sin contenido inventado. Lo que falta se deja como pendiente explícito, no como relleno.

### 4. Fechas

La fecha de planificación es el **inicio real del trabajo**, no el momento de creación:

1. Si hay una entrada de tiempo en fase `planificacion`, usar su inicio.
2. Si no, usar el momento actual.

Se escribe con hora y zona del usuario. Los campos de inicio y fin de desarrollo quedan vacíos hasta que corresponda.

Si la tarea se crea después de haber planificado, vincular la entrada de tiempo a la tarea creada.

Si no hay una entrada `planificacion` abierta, abrirla antes de crear la tarea y vincularla al identificador creado. El registro de tiempo no es opcional.

### 5. Mostrar y confirmar

Antes de escribir, mostrar:

- Nombre.
- Lista y área.
- Estado inicial.
- Responsable.
- Cuerpo completo.

Una sola confirmación. Si el usuario cambia algo, se vuelve a mostrar el cuerpo completo.

### 6. Ejecutar y verificar

Crear la tarea. Leer la tarea creada y confirmar tres datos: identificador, estado y lista.

No se crean comentarios de confirmación.

## Qué no se hace

- No se crean tareas "de paso" para completar una estructura.
- No se crean subtareas sin pedido.
- No se asignan personas sin confirmación.
- No se pone estimación si el usuario no la dio.

## Varias tareas

Si son más de tres, se muestra la lista completa primero y se confirma una sola vez. Cada tarea conserva su propio cuerpo.
