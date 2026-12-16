# PAYGUARD

**[Read this documentation in English](README.en.md)**

**Control batch de idempotencia para operaciones de pago**

PAYGUARD procesa un lote de intentos de pago y clasifica cada registro según su clave de idempotencia. El objetivo es ilustrar cómo reconocer reintentos, evitar contabilizar dos veces una misma operación dentro de un lote y detectar la reutilización conflictiva de una clave.

> Proyecto educativo de portfolio. No es un motor de autorización, un sistema antifraude ni una solución de idempotencia apta para producción.

## Funcionalidad

- Acepta la primera aparición válida de cada clave de idempotencia.
- Clasifica como `DUPLICATE` una repetición con la misma clave, comercio e importe.
- Clasifica como `KEY_CONFLICT` una clave reutilizada con un comercio o importe diferente.
- Rechaza registros mal formados, campos obligatorios vacíos, importes que no sean exactamente doce dígitos, importes cero y estados no admitidos.
- Limita a 3.000 las claves únicas almacenadas en memoria durante una ejecución.
- Comprueba los estados de fichero y devuelve códigos de retorno diferenciados.

La comparación de duplicados no depende del identificador de transacción ni del estado (`POSTED`/`RETRY`): un reintento puede llegar con un nuevo ID técnico y un estado distinto, pero debe conservar la misma clave, comercio e importe.

## Requisitos y ejecución

Requiere GNU/Linux, Bash y [GnuCOBOL](https://gnucobol.sourceforge.io/) (`cobc`). Desde este directorio:

```bash
./build.sh
./run.sh
```

También están disponibles:

```bash
make build
make run
make test
make clean
```

`make test` compila el programa y ejecuta las pruebas de integración. Las pruebas utilizan un directorio temporal y no modifican los datos de ejemplo del repositorio.

## Formato de entrada

Fichero: `data/payments.dat`. Es texto delimitado por `|`, sin cabecera y con exactamente cinco campos por línea:

| Campo | Longitud máxima | Regla |
|---|---:|---|
| `TX_ID` | 24 | Obligatorio |
| `IDEMPOTENCY_KEY` | 40 | Obligatorio |
| `MERCHANT` | 30 | Obligatorio |
| `AMOUNT_CENTS` | 12 | Exactamente 12 dígitos; mayor que cero |
| `STATUS` | 12 | `POSTED` o `RETRY` |

El importe se expresa en unidades mínimas (céntimos), sin separador decimal ni signo. Ejemplo: `000000002499` representa 24,99 en una moneda con dos decimales. No se asigna una moneda al ejemplo.

Ejemplo:

```text
TX0001|IDEMP-1001|SHOP-01|000000002499|POSTED
TX0002|IDEMP-1001|SHOP-01|000000002499|RETRY
TX0003|IDEMP-1001|SHOP-02|000000002499|POSTED
```

## Salida y códigos de retorno

Se genera `output/payment_screening.dat`, con cabecera y los campos `TX_ID|IDEMPOTENCY_KEY|RESULT|DETAIL`.

| Resultado | Significado |
|---|---|
| `ACCEPTED` | Primera aparición válida de la clave |
| `DUPLICATE` | Misma clave, comercio e importe ya procesados |
| `KEY_CONFLICT` | La clave ya existe con comercio o importe diferente |
| `INVALID` | Registro o campo no válido |
| `TABLE_FULL` | Se alcanzó el máximo de 3.000 claves únicas |

| Código de retorno | Significado |
|---:|---|
| `0` | Lote procesado sin registros inválidos, conflictos ni desbordamiento de tabla |
| `4` | Lote leído, pero contiene registros inválidos, conflictos o claves no almacenables por capacidad |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |

Los duplicados son un resultado de negocio esperado y no elevan por sí solos el código de retorno.

## Estructura

- `src/PAYGUARD.cbl`: programa COBOL.
- `data/payments.dat`: lote ficticio de ejemplo.
- `output/`: destino de resultados.
- `tests/test_payguard.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Límites conocidos

La tabla de idempotencia reside únicamente en memoria y se pierde al terminar el proceso. No protege frente a ejecuciones concurrentes ni frente a reejecuciones del mismo lote en procesos distintos. La persistencia real requiere una solución transaccional compartida, restricciones de unicidad, tratamiento de concurrencia y una política de retención. El programa tampoco consulta un sistema de autorización ni ejecuta cargos o abonos.

## Licencia

MIT. Consulta `../LICENSE`.
