# SEPACHECK

**[Read this documentation in English](README.en.md)**

**Prevalidación de órdenes de pago SEPA**

SEPACHECK procesa un lote de órdenes de pago delimitadas por `|`, comprueba el formato del IBAN español y su dígito de control módulo 97, valida el importe en céntimos, la divisa, la referencia y el beneficiario, y separa las órdenes aceptadas de las rechazadas.

> Proyecto educativo de portfolio. No valida titularidad, saldo, sanciones, mandato, BIC, reglas completas EPC ni conectividad con un clearing. No es una validación bancaria de producción.

## Funcionalidad

- Exige exactamente seis campos por registro.
- Valida que el `ORDER_ID` sea obligatorio, de hasta 20 caracteres y sin espacios.
- Admite únicamente IBAN español de 24 caracteres (`ES` más 22 dígitos) con dígito de control módulo 97 correcto.
- Exige importe en céntimos enteros de exactamente 12 dígitos, distinto de cero.
- Exige divisa `EUR` y campos `REFERENCE` y `BENEFICIARY` no vacíos dentro de sus longitudes máximas.
- Rechaza campos que superen su longitud máxima en lugar de truncarlos y aceptarlos.
- Comprueba los estados de fichero en apertura, lectura, escritura y cierre.
- Devuelve códigos de retorno diferenciados: `0`, `4` y `12`.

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

Con los datos de ejemplo incluidos (2 órdenes válidas y 4 rechazadas), `./run.sh` termina con código de retorno `4`.

## Formato de entrada

Fichero: `data/payment_orders.dat`. Es texto delimitado por `|`, sin cabecera y con exactamente seis campos por línea:

```text
ORDER_ID|IBAN|AMOUNT_CENTS|CURRENCY|REFERENCE|BENEFICIARY
```

| Campo | Longitud | Regla |
|---|---|---|
| `ORDER_ID` | 1 a 20 | Obligatorio, sin espacios |
| `IBAN` | 24 | Obligatorio, `ES` + 22 dígitos, módulo 97 = 1 |
| `AMOUNT_CENTS` | 12 | Exactamente 12 dígitos; mayor que cero |
| `CURRENCY` | 3 | Exactamente `EUR` |
| `REFERENCE` | 1 a 35 | Obligatorio |
| `BENEFICIARY` | 1 a 40 | Obligatorio |

Ejemplo:

```text
ORD0001|ES9121000418450200051332|000000012500|EUR|FACT-2026-001|Proveedor Uno SL
```

Las líneas de entrada se leen en un registro de 256 caracteres; una línea más larga puede quedar truncada por el runtime y no debe usarse como entrada válida. Los espacios al principio y al final de cada campo se recortan antes de validar y de escribir la salida. El IBAN se normaliza a mayúsculas en el fichero de válidas.

## Salida y motivos de rechazo

Se generan dos ficheros:

- `output/valid_orders.dat`: cabecera y órdenes aceptadas con los campos normalizados:

  ```text
  ORDER_ID|IBAN|AMOUNT_CENTS|CURRENCY|REFERENCE|BENEFICIARY
  ```

- `output/rejected_orders.dat`: cabecera y órdenes rechazadas con el motivo:

  ```text
  ORDER_ID|IBAN|REASON
  ```

En las órdenes rechazadas, `ORDER_ID` e `IBAN` se muestran recortados a la longitud de la columna cuando el valor recibido era más largo, para mantener la trazabilidad.

| Motivo | Significado |
|---|---|
| `EMPTY_RECORD` | Línea vacía |
| `EXPECTED_6_FIELDS` | Número de separadores o de campos incorrecto |
| `ORDER_ID_REQUIRED` | `ORDER_ID` vacío |
| `ORDER_ID_TOO_LONG` | `ORDER_ID` supera 20 caracteres |
| `ORDER_ID_CONTAINS_SPACES` | `ORDER_ID` contiene espacios |
| `IBAN_REQUIRED` | `IBAN` vacío |
| `IBAN_LENGTH_INVALID` | `IBAN` no tiene 24 caracteres |
| `ONLY_ES_IBAN_SUPPORTED` | El IBAN no empieza por `ES` |
| `IBAN_CONTAINS_INVALID_CHARACTERS` | La parte numérica del IBAN no es numérica |
| `IBAN_CHECKSUM_FAILED` | El resto módulo 97 no es 1 |
| `AMOUNT_MUST_BE_12_DIGITS` | Importe no numérico o de longitud distinta de 12 |
| `AMOUNT_MUST_BE_POSITIVE` | Importe igual a `000000000000` |
| `UNSUPPORTED_CURRENCY` | Divisa distinta de `EUR` o de longitud incorrecta |
| `REFERENCE_REQUIRED` | `REFERENCE` vacío |
| `REFERENCE_TOO_LONG` | `REFERENCE` supera 35 caracteres |
| `BENEFICIARY_REQUIRED` | `BENEFICIARY` vacío |
| `BENEFICIARY_TOO_LONG` | `BENEFICIARY` supera 40 caracteres |

### Códigos de retorno

| Código | Significado |
|---:|---|
| `0` | Lote procesado sin órdenes rechazadas |
| `4` | Lote procesado con una o más órdenes rechazadas |
| `12` | Error de apertura, lectura, escritura o cierre de ficheros |

## Estructura

- `src/SEPACHECK.cbl`: programa COBOL.
- `data/payment_orders.dat`: lote ficticio de ejemplo.
- `output/`: destino de resultados.
- `tests/test_sepacheck.sh`: pruebas automatizadas de integración.
- `tests/casos_prueba.md`: catálogo de escenarios.
- `docs/funcionamiento.md`: reglas y flujo de procesamiento.
- `docs/ibm-zos.md`: notas de adaptación a IBM z/OS.
- `jcl/`: plantillas JCL, sujetas a adaptación local.

## Integración continua

El workflow `../.github/workflows/sepacheck-build.yml` instala GnuCOBOL en un runner Ubuntu, compila SEPACHECK, ejecuta sus pruebas de integración y publica el ejecutable Linux como artefacto cuando el build termina correctamente.

## Adaptación a IBM z/OS

El fuente utiliza asignaciones de ficheros por ruta (`ASSIGN TO "..."`), específicas de GnuCOBOL. Para IBM Enterprise COBOL es necesario sustituirlas por nombres DD (`INPUTDD`, `VALIDDD`, `REJECTDD`), adaptar organización, formato y longitudes de registro, y compilar y probar con la versión instalada. Los JCL incluidos son plantillas orientativas, no una compilación validada en z/OS. Consulta `docs/ibm-zos.md`.

## Límites conocidos

- Solo se admite IBAN español y divisa `EUR`.
- No se valida que la cuenta exista, que el beneficiario coincida con el titular, el saldo, sanciones, mandatos, BIC, reglas de negocio EPC ni la conectividad con un sistema de pagos.
- El dígito de control módulo 97 comprueba la integridad formal del IBAN, no su vigencia operativa.
- No hay persistencia, auditoría ni control de concurrencia; el programa procesa un único fichero secuencial.
- Los datos incluidos son ficticios y no representan cuentas ni proveedores reales.

## Licencia

MIT. Consulta `../LICENSE`.
