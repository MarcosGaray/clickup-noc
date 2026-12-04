# Documentación

> Reglas `DOC-01` a `DOC-04`.

## DOC-01 · Vive en Docs

La documentación del equipo vive en documentos de ClickUp, no se replica en listas de tareas.

El perfil declara cada documento:

```json
"docs": [
  { "id": "<doc>", "nombre": "<nombre visible>", "uso": "documentacion" }
]
```

No se inventa un documento. Si no está declarado, no se escribe.

## DOC-02 · Nunca eliminar

Un documento o una página no se elimina ni se archiva. Ni con permiso ni con confirmación.

Si una página está de más, se propone moverla o marcarla. La eliminación la hace una persona en la interfaz.

## DOC-03 · Escritura con permiso

Crear o actualizar una página requiere el permiso `documentar` sobre el documento destino.

Sin permiso: lectura.

Se prefiere agregar antes que reemplazar. Un reemplazo total del contenido exige pedido explícito, igual que en el cuerpo de una tarea.

## DOC-04 · Páginas restringidas

Una página declarada en `sensitive` sigue `SEC-01`: no se lee, no se cita, no se copia.

Esto incluye no abrirla "solo para verificar". La verificación de existencia se hace con el listado de páginas, sin leer el contenido.
