# Actualizar el motor

## Cuándo

Cuando el usuario lo pide explícitamente, incluso si la skill acaba de avisar que hay una versión nueva. Nunca de forma automática, nunca en medio de una tarea.

## Aviso de versión nueva

`scripts\check-updates.ps1` compara la versión instalada con la remota. Si hay una nueva, la skill avisa y pregunta. El aviso no actualiza nada: la actualización se ejecuta solo con confirmación.

## Qué se reemplaza y qué no

| Se reemplaza | No se toca |
|---|---|
| `SKILL.md`, `rules/`, `workflows/`, `areas/`, `scripts/`, `reference/` | `profile.json` |
| `rules-manifest.json`, `MANIFEST.json`, `VERSION` | `grants.json` |
| | `state.json` |
| | `proposals/`, `_conflicts/` |

La separación es estructural: la configuración vive en otra carpeta.

## Pasos

### 1. Verificar el estado

- `git status` limpio en el repositorio de la skill.
- Si la carpeta no es un repositorio git, ejecutar `scripts\ensure-repo.ps1 -RepoRoot <ruta>` antes de continuar. No seguir si falla.
- Sin tareas en curso que dependan del motor actual.

### 2. Traer la versión nueva

```powershell
git pull
```

### 3. Ejecutar la actualización

```powershell
scripts\update.ps1
```

El script:

1. Compara cada archivo del motor instalado contra el manifiesto viejo.
2. Si alguno fue editado a mano, lo copia a `_conflicts/` y avisa.
3. Borra los archivos que ya no existen en la versión nueva.
4. Copia los nuevos.
5. Migra el perfil de forma aditiva.
6. Compara el manifiesto de reglas.

### 4. Reglas nuevas

Si el manifiesto de reglas subió de versión, el script lo informa y la skill queda en **modo lectura**.

Mostrar al usuario:

- Qué reglas cambiaron.
- Qué implican.

Pedir aceptación explícita. Si rechaza, la skill queda en lectura hasta que acepte.

Nunca se acepta en nombre del usuario.

### 5. Diagnóstico

```powershell
doctor.ps1
```

Si falla, la skill queda en lectura y se informa el error exacto.

### 6. Informar

- Versión anterior y nueva.
- Archivos reemplazados.
- Configuración: sin cambios.
- Reglas: sin cambios, o aceptadas.

## Si algo sale mal

La configuración no se toca en ningún paso. Para volver atrás:

```powershell
git checkout v<version-anterior>
scripts\install.ps1 -Force
```

Los archivos editados a mano quedan en `_conflicts/`.
