# Auditoría

> Reglas `AUD-01` a `AUD-04`.

## AUD-01 · Diagnóstico primero

`doctor.ps1` valida, en orden:

1. Perfil: forma y esquema.
2. Token: presencia y validez.
3. Identidad: usuario y zona horaria.
4. Workspace: pertenencia al workspace principal o a uno habilitado.
5. Áreas: cada lista existe y pertenece al space declarado.
6. Estados: los estados del perfil existen en cada lista.
7. Campos: los campos del perfil existen en cada lista.
8. Reglas: manifiesto aceptado.
9. Versión: motor instalado coincide con el manifiesto.

Cualquier fallo deja la skill en modo lectura.

## AUD-02 · Jerarquía desde abajo

La jerarquía se resuelve desde una lista conocida hacia arriba, leyendo la lista y su carpeta. **No** se listan spaces para descubrirlo: en algunos workspaces el contenedor de elementos compartidos no aparece en el listado de spaces y el resultado es una jerarquía vacía que parece un error.

Si una lista declarada no se puede leer, se informa la lista exacta y se detiene.

## AUD-03 · Auditoría de contenido

Un barrido se hace con una lectura paginada y se revisa:

- Tareas cerradas sin fecha de fin.
- Tareas en curso sin responsable.
- Tareas sin estimación.
- Nombres con prefijos prohibidos.
- Estados inexistentes.
- Duplicados por título.
- Fechas de ciclo de vida sin hora.

Se informa. No se corrige sin pedido.

## AUD-04 · Frecuencia

La auditoría no es automática. Se ejecuta cuando el usuario la pide o al cerrar un ciclo de trabajo acordado.

Un agente que audita por iniciativa propia y "arregla" lo que encuentra viola `GRD-01`.
