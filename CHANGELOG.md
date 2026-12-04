# Changelog

Formato: [Keep a Changelog](https://keepachangelog.com/es/1.1.0/). Versionado semántico.

Tipos de cambio: `motor`, `regla`, `esquema`, `seguridad`, `script`, `docs`.

## [1.2.0] - 2026-12-04

### regla
- `TIME-01` a `TIME-08`: el agente nunca usa el cronómetro nativo de ClickUp.
- Registro local por sesión y envío como entrada manual por API.
- Si hay un cronómetro activo en la misma tarea, no se registra tiempo para no duplicar.
- Una entrada por fase: planificación, desarrollo, pruebas.
- La fecha de planificación sale del inicio real del trabajo, no de la creación de la tarea.
- Duraciones exactas, sin redondeo.

### motor
- Sección de tiempo en `SKILL.md` y fila propia en la matriz de canales.
- `create-task.md` usa el inicio de la entrada de planificación.
- `close-task.md` cierra y envía el tiempo antes de la fecha de fin.

### esquema
- Bloque `time` en el perfil, con mínimo registrable y fases.

### script
- `ClickUpTime.ps1`: iniciar, cerrar, enviar, listar pendientes y leer el cronómetro nativo.
- `doctor` informa entradas sin enviar, entradas activas y cronómetro nativo activo.

### docs
- `workflows/track-time.md` con el procedimiento completo.
- `WELCOME.md` con el resumen para personas.

## [1.1.0] - 2026-12-04

### regla
- `GRD-07 · Precedencia`: skill del proyecto > skill global > defaults.
- La skill del proyecto se declara con `extends: clickup-noc`, no supera 60 líneas y no puede desactivar `GRD-04`.
- La precedencia se anuncia: "aplicando la skill del proyecto <slug>".

### motor
- Sección de precedencia en `SKILL.md`, antes de cualquier lectura.
- La entrevista registra qué proyectos tienen skill propia y no la crea sin pedido.

### esquema
- `proyectos[].skill` en el perfil.

### script
- `doctor` valida la skill de proyecto: `extends`, `requires`, tamaño y coherencia con el perfil.
- `doctor` avisa si hay un skill de ClickUp en el proyecto sin `extends`: no se mezcla.
- `install-project.ps1` escribe el esqueleto de skill de proyecto.

### docs
- Plantilla de skill de proyecto en `templates/project-skill/`.

## [1.0.0] - 2026-12-04

### motor
- Versión inicial de la skill: precondición de configuración, matriz de canales, rutas de lectura progresiva.

### regla
- Ocho reglas base con identificadores estables y manifiesto propio.
- Sin acciones proactivas; escritura solo con permiso explícito por lista y operación.
- Área propia con lista blanca; área ajena solo con autorización y anuncio.
- Evidencia en el cuerpo de la tarea, comentarios solo a pedido.
- Fechas de ciclo de vida con hora.
- Merge de cuerpo por sección.

### esquema
- Contrato de `profile.json`, `state.json` y `grants.json`, versión 1.

### script
- Cliente de API con guardas de transporte, UTF-8 explícito, paginación por endpoint de team y fechas con hora.
- Instalación, actualización por manifiesto, diagnóstico y escaneo de secretos.

### seguridad
- Separación estructural entre motor y configuración.
- El motor nunca escribe dentro de la configuración.
- La configuración puede restringir más que el motor, nunca menos.
