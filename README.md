# AdventureWorks2014: Administración, Seguridad y Optimización de la Base de Datos Empresarial

Proyecto Integrador de **Administración de Bases de Datos**
Universidad Veracruzana · Facultad de Estadística e Informática
Docente: MTE. Max William Millán Martínez · Periodo Agosto 2026 – Enero 2027

## Integrantes

| Nombre | Matrícula | Rol operativo |
|---|---|---|
| Martínez Martínez Gustavo Adolfo | S24013356 | DBA Líder / Arquitectura + Respaldos |
| García Castillo Danna Gabriela | S24021895 | Especialista en Seguridad y Roles + Programación T-SQL |
| Aguilar Martínez Luis Eder | S25014345 | Ingeniero de Programación T-SQL |

## Descripción

Administración completa de AdventureWorks2014 sobre SQL Server 2022 en Docker:

- Restauración de la base y limpieza dinámica de los procedimientos almacenados originales.
- Seguridad por esquemas con un administrador, un usuario por área (Recursos Humanos, Producción y Ventas) y un operador de respaldos, aplicando privilegio mínimo y ceguera de metadatos.
- Tres funciones escalares, tres vistas corporativas y doce procedimientos almacenados con validaciones, control transaccional y códigos de respuesta 200, 400 y 500.
- Respaldos FULL, DIFF y LOG automatizados con SQL Server Agent y simulacro de recuperación a un punto en el tiempo con `STOPAT`.

## Entorno

| Elemento | Valor |
|---|---|
| Motor | SQL Server 2022 CU27, Developer Edition sobre Linux |
| Contenedor | `MSSQLSRVHP`, puerto 1433 |
| Volumen de respaldos | `C:\mssql-docker\.backups` → `/var/opt/mssql/backups` |
| Volumen de datos | `C:\mssql-docker\data_hp` → `/var/opt/mssql/data` |
| Cliente | Visual Studio Code con la extensión MSSQL |

## Estructura del repositorio

```
01_restauracion/            Restauración y limpieza de la base
02_seguridad_usuarios/      Logins, usuarios, roles y permisos
03_programacion_tsql/       Funciones, vistas y procedimientos almacenados
04_respaldos_recuperacion/  Rutina de respaldos y jobs de SQL Server Agent
05_notebooks/               Pruebas y simulacro de recuperación
06_entrega_final/           Reporte final del proyecto
```

## Documentación de los scripts

Cada script inicia con un encabezado de comentarios que indica el archivo, la fase a la que pertenece, qué hace paso a paso y qué responde. En los procedimientos almacenados el encabezado describe además sus parámetros de salida (`@Estado` y `@Mensaje`) y las reglas que valida el motor. Así, cada archivo se puede entender sin necesidad de abrir otro documento.

```sql
/*
	Proyecto integrador ABD
	Archivo: 03_spi_employee.sql
	Fase 3: HumanResources.spi_employee (Insertar empleado)

	Qué hace:
		En una sola transacción crea la persona, el empleado y su historial de departamento.

	Respuesta:
		@Estado  : 200 éxito | 400 validación | 500 error interno
		@Mensaje : descripción del resultado
*/
```

## Guía de despliegue

| Paso | Script o notebook | Ejecutar como |
|---|---|---|
| 1 | Copiar `AdventureWorks2014.bak` a `/var/opt/mssql/backups` con `docker cp` | Terminal |
| 2 | `01_restauracion/01_restore_adventureworks.sql` | sa |
| 3 | `01_restauracion/02_limpieza_objetos.sql` | sa |
| 4 | `02_seguridad_usuarios/01_logins_y_roles.sql` con las contraseñas como variables de sqlcmd | sa |
| 5 | `03_programacion_tsql/01_funciones_escalares.sql` | sa o adm_adventureworks |
| 6 | `03_programacion_tsql/02_vistas.sql` | sa o adm_adventureworks |
| 7 | `03_programacion_tsql/`, archivos 03 a 14 en orden | sa o adm_adventureworks |
| 8 | `04_respaldos_recuperacion/01_rutina_respaldos.sql` | sa |
| 9 | `05_notebooks/`: 04, 01, 02 y 03, en ese orden | sa |

Los logins pertenecen al servidor y no viajan dentro del `.bak`. Si la base se restaura en otro servidor, se debe ejecutar el paso 4 para volver a vincular los usuarios.

## Revisión virtual

1. Descargar el ZIP del respaldo final (enlace en la sección siguiente) y extraer `AW2014_FULL_20261210_225549.bak`.
2. Copiarlo al contenedor y restaurarlo:

```
docker cp AW2014_FULL_20261210_225549.bak MSSQLSRVHP:/var/opt/mssql/backups/
```

```sql
RESTORE DATABASE AdventureWorks2014
FROM DISK = N'/var/opt/mssql/backups/AW2014_FULL_20261210_225549.bak'
WITH MOVE N'AdventureWorks2014_Data' TO N'/var/opt/mssql/data/AdventureWorks2014_Data.mdf',
	MOVE N'AdventureWorks2014_Log' TO N'/var/opt/mssql/data/AdventureWorks2014_Log.ldf',
	RECOVERY, CHECKSUM, STATS = 10;
```

Si en el servidor ya existe una base `AdventureWorks2014`, agregar `REPLACE` a las opciones del `WITH`.

3. Crear los logins y volver a vincular los usuarios ejecutando `02_seguridad_usuarios/01_logins_y_roles.sql` con las contraseñas que se entregan por Teams como variables de sqlcmd.
4. Ejecutar los notebooks de `05_notebooks/` conectado como `sa`, en el orden 04, 01, 02 y 03.

La base ya incluye las funciones, vistas, procedimientos almacenados y la columna `CreditLimit`, por lo que no es necesario ejecutar las fases 1 y 3 para revisarla.

## Respaldo final

Copia completa de la base ya optimizada (respaldo FULL posterior al simulacro), comprimida en ZIP:
https://drive.google.com/drive/folders/1o3RxjSj58MDt8OlAS21V5iXTYwa49-12?usp=sharing

## Seguridad

Ninguna contraseña está guardada en este repositorio. Se reciben como variables al ejecutar el script de seguridad y se entregan por separado al docente.

## Lista de verificación de la entrega

- [x] Nombres, matrículas, roles y guía del entorno actualizados.
- [x] Respaldo base y diagrama de esquema disponibles, con su origen y acceso verificados (SHA-256 del respaldo base: `c2391f9048c606d7ae2a96f7ee0a2d08af0a29dbee0261777127e3a3a281d5df`).
- [x] Scripts de restauración y limpieza revisados en una base de laboratorio.
- [x] Roles y permisos probados conectándose como cada usuario (`05_notebooks/04_pruebas_permisos.ipynb`).
- [x] Tres funciones escalares, tres vistas y doce procedimientos almacenados implementados.
- [x] Cada procedimiento probado con sus parámetros, resultado esperado y observado, y códigos 200, 400 y 500, incluidas consultas de uno, de todos y sin resultados (`01_test_transactions.ipynb` y `02_test_selects.ipynb`).
- [x] Comportamiento del `ROLLBACK` documentado, sin transacciones abiertas después de un error.
- [x] Cadena de respaldos FULL, DIFF y LOG y recuperación con `STOPAT` demostradas (`03_simulacro_restauracion.ipynb`).
- [x] Notebooks ejecutados con evidencia legible y sin secretos.
- [x] PDF final en `06_entrega_final/` y enlace público del ZIP registrado.