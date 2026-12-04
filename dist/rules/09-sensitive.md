# Información sensible

> Reglas `SEC-01` a `SEC-05`.

## SEC-01 · Zonas restringidas

El perfil declara objetos que no se leen, no se citan, no se resumen y no se copian:

```json
"sensitive": [
  { "id": "<objeto>", "tipo": "page", "doc_id": "<doc>", "clase": "credenciales" }
]
```

`tipo`: `page`, `doc`, `list`, `task`, `comment`.
`clase`: `credenciales`, `personal`, `contractual`, `otro`.

La declaración guarda **solo el identificador y el nombre**. Nunca el contenido.

Una zona de clase `credenciales` **no se lee nunca**, ni siquiera con autorización. No hay excepción.

## SEC-02 · Autorización para el resto

Una zona sensible que no sea de credenciales se toca solo con:

1. Pedido explícito de una persona, en la conversación.
2. Doble confirmación de la acción exacta: qué objeto, qué operación, qué consecuencia.

Sin las dos, no se ejecuta.

## SEC-03 · Nunca fuera de ClickUp

El contenido de una zona restringida no se copia a un archivo, a otro servicio, a un repositorio, a un mensaje ni al chat.

Si el usuario pide "pasame las claves", la respuesta es que no se puede, sin reproducir nada.

## SEC-04 · Nunca modificar ni eliminar

Una zona restringida no se edita, no se archiva y no se borra. Ni con permiso. Si hace falta un cambio, lo hace una persona en la interfaz.

## SEC-05 · Aparición accidental

Si una lectura devuelve contenido sensible sin haberlo buscado:

1. Detenerse.
2. No reproducirlo ni resumirlo.
3. Informar que se encontró material restringido, sin detallar.
4. Sugerir declarar el objeto en el perfil.

Nunca se "aprovecha" un dato que apareció por accidente.
