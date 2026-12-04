# Plantilla de área

Cada área de ClickUp que el usuario quiera operar se declara en `profile.json` con esta forma. La plantilla no se instala como área activa: se copia y se completa durante la configuración.

## Identidad

| Campo | Descripción |
|---|---|
| `id` | Identificador corto, en minúsculas, sin espacios. Ej: `operaciones`, `desarrollo`, `documentacion` |
| `nombre` | Nombre visible del área |
| `alcance` | `propia` si el usuario trabaja en ella; `ajena` si es de otra área |

## Ubicación

| Campo | Descripción |
|---|---|
| `space_id` | Space que contiene la carpeta |
| `folder_ids` | Carpetas que agrupan las listas |
| `list_ids` | Listas donde se puede escribir |

Una tarea siempre se crea en una lista. Nunca en una carpeta. El alcance de un permiso se resuelve siempre a una lista.

## Semántica del área

| Campo | Descripción |
|---|---|
| `estados.abierto` | Estado inicial |
| `estados.en_curso` | Estado de trabajo activo |
| `estados.cerrado` | Estado terminal |
| `campos.tipo` | Campo que clasifica el trabajo, si existe |
| `campos.area_tecnica` | Campo de área técnica, si existe |
| `campos.fecha_inicio` | Campo de inicio de desarrollo |
| `campos.fecha_fin` | Campo de fin de desarrollo |
| `responsable_default` | Persona asignada por defecto |

## Reglas específicas del área

Opcional. Máximo 40 líneas, en imperativo, sin identificadores.

Qué se agrega acá:

- Qué tipo de trabajo vive en esta área.
- Qué estados se usan y cuáles no.
- Qué campos son obligatorios.
- Qué no se hace en esta área.

Qué no se agrega acá:

- Reglas que ya están en `rules/`.
- Listas de tareas.
- Nombres de personas.
- Credenciales o rutas.

## Ejemplo mínimo

```json
{
  "id": "operaciones",
  "nombre": "Operaciones",
  "alcance": "propia",
  "space_id": "<space>",
  "folder_ids": ["<carpeta>"],
  "list_ids": ["<lista>"],
  "estados": { "abierto": "<estado inicial>", "cerrado": "<estado terminal>" },
  "campos": {},
  "responsable_default": "<usuario>"
}
```
