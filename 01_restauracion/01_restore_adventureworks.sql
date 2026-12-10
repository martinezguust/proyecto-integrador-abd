/*
	Proyecto integrador ABD
	Archivo: 01_restore_adventureworks.sql
	Fase 1: Restauración completa de AdventureWorks2014

	Precondiciones:
		- El respaldo debe estar dentro del contenedor en /var/opt/mssql/backups/AdventureWorks2014.bak
		  (se copia con: docker cp 01_restauracion/AdventureWorks2014.bak MSSQLSRVHP:/var/opt/mssql/backups/)
		- Ejecutar con un login sysadmin (sa).
		- Si la base AdventureWorks2014 ya existe, el script se detiene y no la sobrescribe.

	Resultado esperado:
		- Base AdventureWorks2014 en estado ONLINE, sin errores en DBCC CHECKDB.
*/

USE master;
GO


-- 1. Revisa el contenido del respaldo antes de restaurar
RESTORE HEADERONLY
FROM DISK = N'/var/opt/mssql/backups/AdventureWorks2014.bak';
GO

RESTORE FILELISTONLY
FROM DISK = N'/var/opt/mssql/backups/AdventureWorks2014.bak';
GO

-- Comprueba que el archivo de respaldo se pueda leer
RESTORE VERIFYONLY
FROM DISK = N'/var/opt/mssql/backups/AdventureWorks2014.bak';
GO


-- 2. Evita sobrescribir una base que ya existe
IF DB_ID(N'AdventureWorks2014') IS NOT NULL
BEGIN
	PRINT N'La base AdventureWorks2014 ya existe. No se restaura para no sobrescribirla.';
	PRINT N'Si se desea restaurar de nuevo, eliminarla primero de forma manual.';
	SET NOEXEC ON;
END
GO


-- 3. Restaura la base moviendo los archivos a la carpeta de datos del contenedor
RESTORE DATABASE AdventureWorks2014
FROM DISK = N'/var/opt/mssql/backups/AdventureWorks2014.bak'
WITH
	MOVE N'AdventureWorks2014_Data' TO N'/var/opt/mssql/data/AdventureWorks2014_Data.mdf',
	MOVE N'AdventureWorks2014_Log' TO N'/var/opt/mssql/data/AdventureWorks2014_Log.ldf',
	RECOVERY,
	STATS = 10;
GO

SET NOEXEC OFF;
GO


-- 4. Verifica la integridad de la base restaurada
-- TABLOCK evita el snapshot interno, que falla en volúmenes montados desde Windows
DBCC CHECKDB (N'AdventureWorks2014') WITH NO_INFOMSGS, TABLOCK;
GO


-- 5. Muestra el estado final de la base
SELECT
	d.name,
	d.state_desc,
	d.recovery_model_desc,
	d.compatibility_level,
	d.create_date
FROM sys.databases AS d
WHERE d.name = N'AdventureWorks2014';
GO

SELECT
	mf.name AS NombreLogico,
	mf.physical_name AS RutaFisica,
	mf.type_desc AS Tipo,
	mf.size * 8 / 1024 AS TamanoMB
FROM sys.master_files AS mf
WHERE mf.database_id = DB_ID(N'AdventureWorks2014');
GO
