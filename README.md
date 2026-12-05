# clickup-noc

Skill genérica de ClickUp para agentes. Operatoria segura, permisos explícitos y actualizaciones que no tocan tu configuración.

¿Primera vez? Empezá por [`WELCOME.md`](WELCOME.md): qué cubre y para qué sirve, en lenguaje llano.

¿Qué cambió? Ver [`RELEASES.md`](RELEASES.md).

## Qué resuelve

- Un agente que **pregunta antes de escribir** y no actúa por iniciativa propia.
- Permisos por **lista y operación**, otorgados uno por uno.
- **Evidencia en el cuerpo** de la tarea, no en comentarios.
- Fechas de ciclo de vida **con hora**.
- Actualizaciones que **reemplazan el motor** y dejan intacta tu configuración.

## Requisitos

- Windows con PowerShell 5.1 o superior.
- Un workspace de ClickUp con acceso por MCP o por token personal de API.

## Instalación

```powershell
git clone <url-del-repo> clickup-noc
cd clickup-noc
scripts\install.ps1
```

Después, pedile a tu agente:

> Ayudame a configurar la skill que está en `C:\ruta\a\clickup-noc`.

El agente ejecuta la entrevista de configuración: conecta el MCP, verifica una lectura, define áreas y permisos. Hasta que la entrevista no termina, la skill no escribe nada.

## Actualización

```powershell
cd clickup-noc
git pull
scripts\update.ps1
```

El motor se reemplaza. Tu configuración no se toca. Si editaste un archivo del motor a mano, se respalda en `_conflicts/` antes de continuar.

## Dónde vive tu configuración

```
%USERPROFILE%\.config\clickup-noc\
  profile.json     empresa, áreas, listas, proyectos
  grants.json      permisos otorgados
  state.json       estado de la configuración y reglas aceptadas
```

Fuera de todo repositorio. Nunca se sincroniza. Nunca se versiona.

## Para agentes

- Operar: `dist/SKILL.md`.
- Mantener este repositorio: `AGENTS.md` y `docs/MAINTENANCE.md`.

## Estado

Versión inicial. El registro de gobernanza de permisos está diseñado pero no implementado.
