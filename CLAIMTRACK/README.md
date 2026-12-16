# CLAIMTRACK

**[Read this documentation in English](README.en.md)**

**Seguimiento batch de reclamaciones y contracargos**

CLAIMTRACK procesa expedientes de reclamación a partir de un fichero delimitado por `|`, valida sus campos y fechas, calcula los días hasta el vencimiento y genera un informe clasificando cada expediente.

## Clasificaciones

| Clasificación | Regla |
|---|---|
| `CLOSED` | El estado de negocio es `CLOSED`; no genera alerta de plazo. |
| `OVERDUE` | Expediente abierto cuyo vencimiento es anterior a la fecha de proceso. |
| `DUE_SOON` | Expediente abierto con vencimiento entre hoy y los próximos cinco días, ambos incluidos. |
| `OPEN` | Expediente abierto con más de cinco días hasta el vencimiento. |
| `INVALID_DATE` | La fecha de apertura o vencimiento no es una fecha calendario válida. |
| `INVALID_RECORD` | Estructura, longitudes, estado o relación entre fechas no válidos. |

La fecha de proceso se obtiene mediante `CURRENT-DATE`. Las fechas se validan antes de invocar `INTEGER-OF-DATE`, evitando que fechas numéricas imposibles provoquen errores durante el cálculo.

## Requisitos

- GNU/Linux.
- GnuCOBOL con el comando `cobc`.
- Bash y utilidades estándar de GNU para ejecutar las pruebas.

## Compilar y ejecutar

Desde este directorio:

```bash
./build.sh
./run.sh
```

O mediante Make:

```bash
make build
make run
make test
```

El ejecutable se genera en `bin/CLAIMTRACK`. El informe se escribe en `output/claims_status.dat`.

## Formato de entrada

Fichero: `data/claims.dat`

Cada línea debe contener exactamente seis campos, sin cabecera:

```text
CLAIM_ID|TRANSACTION_ID|OPEN_DATE|DUE_DATE|STATUS|REASON_CODE
```

| Campo | Longitud máxima | Regla |
|---|---:|---|
| `CLAIM_ID` | 20 | Obligatorio |
| `TRANSACTION_ID` | 24 | Obligatorio |
| `OPEN_DATE` | 8 | Obligatorio, `YYYYMMDD`, fecha calendario válida |
| `DUE_DATE` | 8 | Obligatorio, `YYYYMMDD`, fecha calendario válida y no anterior a `OPEN_DATE` |
| `STATUS` | 12 | `OPEN` o `CLOSED` |
| `REASON_CODE` | 30 | Obligatorio |

Los datos incluidos son ficticios. El programa admite líneas de entrada de hasta 512 caracteres. Los registros con número de separadores incorrecto, campos vacíos, longitudes excesivas, estado no reconocido o fechas inválidas se informan como inválidos y no detienen el lote. En los registros inválidos, los identificadores se recortan a la longitud de la columna del informe (20 y 24 caracteres) para conservar la trazabilidad sin romper el formato.

## Informe

El informe incluye cabecera y una línea por cada registro recibido:

```text
CLAIM_ID|TRANSACTION_ID|CLASSIFICATION|DAYS_TO_DUE|REASON
```

En registros válidos, `REASON` contiene el `REASON_CODE` recibido. En registros inválidos, `DAYS_TO_DUE` se establece en cero y `REASON` contiene el diagnóstico de validación (por ejemplo `EXPECTED_6_FIELDS`, `TOO_MANY_FIELDS`, `INVALID_DUE_DATE` o `FIELD_LENGTH_OR_EMPTY`). El resumen por consola muestra los totales por clasificación y los registros inválidos.

## Pruebas

Ejecuta `make test`. La suite genera casos relativos a la fecha actual para cubrir vencidos, próximos a vencer, abiertos, cerrados, fechas imposibles, estructura incorrecta, incoherencia cronológica, estados y longitudes inválidos y fichero vacío. También comprueba que los registros inválidos conservan sus identificadores recortados a la columna del informe e incluyen el diagnóstico de validación. Restaura el fichero de datos original al terminar.

## Adaptación a IBM z/OS

El fuente incluido utiliza asignaciones de ficheros específicas de GnuCOBOL (`ASSIGN TO "ruta"`). Consulta `docs/ibm-zos.md` y los JCL de ejemplo. Es necesario adaptar las asignaciones a DD names y ajustar organización, formato y longitudes de registro a la instalación. Los JCL son plantillas, no una validación de compilación en z/OS.

## Alcance y limitaciones

Este proyecto es una demostración técnica de procesamiento batch. No implementa reglas contractuales reales de redes de tarjetas, calendarios de días hábiles, festivos, SLA por motivo, gestión de evidencias, auditoría inmutable, persistencia DB2, cifrado, control de acceso ni integración con adquirentes/emisores. El umbral de cinco días es ilustrativo y debería parametrizarse antes de cualquier uso real.

Todos los datos son ficticios. No es un sistema bancario ni de gestión de contracargos listo para producción.

## Licencia

MIT. Consulta `../LICENSE` en la raíz del portfolio.
