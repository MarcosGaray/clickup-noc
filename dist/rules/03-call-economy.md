# Economía de llamadas

> Reglas `ECO-01` a `ECO-04`.

## ECO-01 · Una lectura ancha por lote

Para inventarios y auditorías se lee una vez, paginado, y se razona en memoria. Nunca una lectura por tarea.

Paginación: 100 elementos por página. Se corta cuando la respuesta indica última página o trae menos de 100.

## ECO-02 · Una escritura por tarea

Cada tarea se escribe una vez, con todos los cambios juntos.

No hay escrituras de verificación después de cada cambio: se verifica con un barrido final.

## ECO-03 · Cero comentarios de cortesía

La evidencia va en el cuerpo. No se comenta para narrar avances, cierres ni resultados.

## ECO-04 · Degradación ordenada

| Situación | Acción |
|---|---|
| El MCP agota su límite | Un reintento; si persiste, API por el resto de la sesión |
| La API devuelve 429 | Un reintento con la espera indicada; si persiste, se informa |
| Ningún canal disponible | Modo lectura, se informa |
| El diagnóstico falla | Modo lectura, se informa |

Cambiar de canal se informa al usuario. No se hace en silencio.
