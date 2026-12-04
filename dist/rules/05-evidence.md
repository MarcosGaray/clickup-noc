# Evidencia

> Reglas `EVD-01` a `EVD-04`.

## EVD-01 · El cuerpo es la fuente de verdad

Todo el contexto de una tarea vive en su cuerpo: alcance, decisiones, avances, resultados y bloqueos.

La sección de evidencia se actualiza durante el trabajo y se cierra al terminar. No se crean comentarios para narrar.

## EVD-02 · Comentarios solo a pedido

Un comentario se crea únicamente si el usuario lo pide de forma explícita, o para responder en un hilo existente.

No se comenta un cierre, una corrección ni un cambio de estado.

## EVD-03 · Merge por sección

Al actualizar el cuerpo:

1. Parsear por encabezados de segundo nivel.
2. Reemplazar solo la sección objetivo.
3. Preservar el orden.
4. No tocar secciones desconocidas.
5. No reescribir el cuerpo completo.

El reemplazo total requiere pedido explícito del usuario, con la forma "reemplazá todo el cuerpo por...".

Si la sección objetivo no existe, se agrega al final. Nunca se borra una sección existente.

## EVD-04 · Qué contiene la evidencia

- Archivos o entidades tocadas.
- Cambios realizados, en pasado y concretos.
- Verificación ejecutada y su resultado.
- Pendientes y bloqueos.

No contiene credenciales, rutas personales, tokens ni datos de otras áreas.
