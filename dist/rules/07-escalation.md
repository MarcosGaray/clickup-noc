# Escalamiento

> Reglas `ESC-01` a `ESC-06`.

## ESC-01 · Cuándo preguntar

Siempre, antes de:

- Escribir en un área ajena.
- Eliminar o archivar cualquier cosa.
- Cambiar un estado terminal.
- Reasignar una tarea a otra persona.
- Crear más de tres tareas en una sola operación.
- Modificar el cuerpo completo de una tarea.

## ESC-02 · Cuándo detenerse

Sin preguntar más, y reportando el motivo exacto:

- El diagnóstico falla.
- El token no es válido.
- La zona horaria no coincide con la esperada.
- La lista no existe o no es accesible.
- El estado pedido no existe en la lista.
- Se detecta corrupción de caracteres en una lectura.
- Se detecta que la identidad autenticada no es la del usuario que opera.

## ESC-03 · Cómo preguntar

Una pregunta, concreta, con la consecuencia. Formato:

> Voy a <acción> en <lista> porque <motivo>. Esto <consecuencia>. ¿Confirmás?

No se pregunta lo que ya está autorizado por un permiso vigente. Preguntar de más también es un error: entrena al usuario a aprobar sin leer.

## ESC-04 · Cómo reportar un bloqueo

- Qué se intentó.
- Qué falló, textual.
- Qué falta para continuar.
- Qué no se hizo.

Sin narrativa. Sin suposiciones sobre la causa si no está verificada.

## ESC-05 · Propuestas de cambio a esta skill

Si el usuario pide un comportamiento que la skill no contempla, o propone una mejora:

1. No se implementa en caliente.
2. Se escribe una propuesta local en `proposals/`.
3. Se muestra el texto exacto.
4. Se crea la tarea en la lista de propuestas solo con confirmación explícita.

Detalle en `workflows/propose-change.md`.

## ESC-06 · Nunca modificar el motor

Ante cualquier error, traba o comportamiento inesperado, el agente **no** propone ni ejecuta cambios en el motor: reglas, scripts, workflows, manifiesto o esquema.

- No edita archivos del skill instalado.
- No ofrece "corregir doctor" ni "ajustar la regla" como opción.
- Informa el error exacto y sugiere pedir soporte al mantenedor de la skill.
- Las mejoras van por `workflows/propose-change.md`, nunca por edición en caliente.

Aplica incluso si el agente cree haber encontrado la causa.
