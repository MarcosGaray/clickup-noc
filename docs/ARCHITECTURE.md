# Arquitectura

## Principio

Motor y configuración viven en árboles separados. La actualización solo sabe tocar uno.

```
Instalación (motor, reemplazable)
  %USERPROFILE%\.config\opencode\skill\clickup-noc\
    SKILL.md
    rules/
    workflows/
    areas/_template.md
    scripts/
    reference/
    rules-manifest.json
    MANIFEST.json
    VERSION

Configuración (usuario, intocable)
  %USERPROFILE%\.config\clickup-noc\
    profile.json
    grants.json
    state.json
    proposals/
    pending_registry/
    _conflicts/
```

`MANIFEST.json` declara qué archivos pertenecen al motor, con su hash. Lo que no está en el manifiesto no se lee, no se escribe y no se borra durante una actualización. La separación es estructural: aunque el manifiesto estuviera mal armado, la configuración está en otra carpeta y en otro árbol.

## Manifiesto

```json
{
  "version": "1.0.0",
  "generated": "2026-12-04T12:00:00-03:00",
  "files": {
    "SKILL.md": "sha256...",
    "rules/00-principles.md": "sha256..."
  }
}
```

- Lo genera `scripts/build-manifest.ps1`. Nunca se edita a mano.
- Se genera antes de publicar y se instala junto con el motor.
- No se incluye a sí mismo.

## Algoritmo de actualización

```
1. Leer VERSION y MANIFEST.json instalados.
2. Comparar cada archivo del manifiesto viejo contra su hash en disco.
   - Si difiere: el usuario lo editó. Copiarlo a _conflicts/<archivo>.<timestamp>.
3. Borrar del destino los archivos que estaban en el manifiesto viejo y no están en el nuevo.
4. Copiar los archivos nuevos.
5. Escribir MANIFEST.json y VERSION nuevos.
6. Migrar profile.json de forma aditiva (solo agrega claves con default).
7. Comparar rules-manifest.json contra las reglas aceptadas en state.json.
   - Regla nueva o modificada: exigir aceptación antes de habilitar escrituras.
8. Ejecutar doctor. Si falla, la skill queda en modo lectura.
```

## Migración de esquema

- `profile.json` tiene su propio `schema_version`, independiente de la versión del motor.
- Una migración **solo agrega** claves con valores por defecto. Nunca reescribe un valor existente.
- Si el perfil es más nuevo que el motor, el motor se niega a ejecutar y lo informa. No hay downgrade silencioso.

## Manifiesto de reglas

```json
{
  "version": "1.0.0",
  "rules": [
    {
      "id": "GRD-01",
      "file": "rules/00-principles.md",
      "title": "Sin acciones proactivas",
      "immutable": true,
      "since": "1.0.0"
    }
  ]
}
```

- `id` es estable entre versiones. No se reutiliza.
- `immutable: true` significa que la configuración local no puede relajarla. Puede restringir más, nunca menos.
- Cambiar la versión del manifiesto obliga a re-aceptar.

## Capas y precedencia

```
skill del proyecto  >  skill global  >  defaults del motor
```

- La skill del proyecto vive en `<repo>/.agents/skills/clickup-noc-<slug>/` y declara `extends: clickup-noc`.
- Gana en reglas de dominio: qué se hace, dónde, con qué estados y con qué nombres.
- La global retiene el piso de plataforma: transporte, credenciales, codificación y `GRD-04`.
- Una skill de ClickUp sin `extends` no se mezcla: se pregunta.

## Por qué dos árboles
| Escenario | Sin separación | Con separación |
|---|---|---|
| Actualizar el motor | Riesgo de pisar configuración | Imposible: otra carpeta |
| Desinstalar y reinstalar | Se pierde la configuración | La configuración sobrevive |
| Editar una regla a mano | Se pierde en el próximo update | Se respalda en `_conflicts/` |
| Versionar el repo | Aparecen datos reales | Cero datos reales |
