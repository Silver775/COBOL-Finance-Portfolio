# Changelog — SEPACHECK

## 1.1.0 — revisión de robustez

- Añadida validación de estructura: exactamente seis campos delimitados por `|`.
- Añadida validación de campos obligatorios y longitudes máximas sobre el valor recibido, sin truncar identificadores, IBAN, referencias ni beneficiarios.
- Añadida comprobación de espacios en `ORDER_ID`, divisa de longitud exacta, normalización de espacios exteriores y del prefijo del IBAN a mayúsculas en la salida.
- Añadido control de `FILE STATUS` para apertura, lectura, escritura y cierre de los tres ficheros.
- Diferenciados los resultados de negocio y los errores de ejecución mediante códigos de retorno `0`, `4` y `12`.
- Generados motivos de rechazo estables en `output/rejected_orders.dat`.
- Añadidas pruebas de integración reproducibles y objetivo `make test`; los datos de ejemplo ya no se modifican durante las pruebas.
- Añadido README en inglés y documentación funcional actualizada.
- Añadido workflow independiente de GitHub Actions para SEPACHECK.
- Corregidas las plantillas JCL para declarar los DD de los tres ficheros.
- Ampliados los datos de ejemplo con una segunda orden válida y un registro incompleto.
