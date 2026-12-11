# Recursos de restauración

## Respaldo base

- Archivo esperado: `AdventureWorks2014.bak`.
- Enlace directo y público: https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks2014.bak
- Fuente, versión y fecha de descarga: repositorio oficial de Microsoft `sql-server-samples`, AdventureWorks2014 OLTP, descargado el 9 de diciembre de 2026.
- Tamaño: 46,759,936 bytes.
- SHA-256 del archivo descargado: `c2391f9048c606d7ae2a96f7ee0a2d08af0a29dbee0261777127e3a3a281d5df`
- Ruta accesible desde el servidor SQL: `/var/opt/mssql/backups/AdventureWorks2014.bak`, montada desde `C:\mssql-docker\.backups` en el contenedor `MSSQLSRVHP`.

El archivo no se incluye en el repositorio porque `.gitignore` excluye los respaldos. Se copia al contenedor con:

```
docker cp AdventureWorks2014.bak MSSQLSRVHP:/var/opt/mssql/backups/
```

## Diagrama

El diagrama `adventureworks2008_schema.gif` corresponde a la versión 2008 y se usa solo como referencia. Las tablas y relaciones que usa el proyecto se tomaron del catálogo de AdventureWorks2014 restaurado, en los esquemas `HumanResources`, `Person`, `Production`, `Purchasing` y `Sales`. Un cambio propio del proyecto es la columna `CreditLimit` de `Sales.Customer`, que no existe en ninguna de las dos versiones y se agregó en `03_programacion_tsql/01_funciones_escalares.sql`.