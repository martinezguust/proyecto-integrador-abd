/*
	Proyecto integrador ABD
	Archivo: 01_rutina_respaldos.sql
	Fase 5: Modelo de recuperación FULL y rutina de respaldos (Full, Diferencial y Log)

	Precondiciones:
		- AdventureWorks2014 restaurada y seguridad aplicada (usr_respaldos en db_backupoperator).
		- SQL Server Agent activo en el contenedor ([sqlagent] enabled = true en mssql.conf).
		- Carpeta de respaldos: /var/opt/mssql/backups (montada en C:\mssql-docker\.backups).
		- Ejecutar con sa (cambia el modelo de recuperación y crea los jobs).

	Política de respaldos (hora del servidor; el contenedor usa UTC):
		- FULL         : semanal, domingo 01:00            -> AW2014_FULL_yyyyMMdd_HHmmss.bak
		- DIFERENCIAL  : diario, lunes a sábado 01:00      -> AW2014_DIFF_yyyyMMdd_HHmmss.bak
		- LOG          : cada 15 minutos                   -> AW2014_LOG_yyyyMMdd_HHmmss.trn
		- Todos con CHECKSUM y COMPRESSION.
		- Pérdida máxima aceptada (RPO): 15 minutos.

	Separación de funciones:
		- Los respaldos los ejecuta usr_respaldos (db_backupoperator): los jobs son de su propiedad
		  y la cadena inicial se genera con EXECUTE AS LOGIN = 'usr_respaldos'.
		- La restauración NO la puede hacer usr_respaldos; la hace sa o un sysadmin.
*/

USE master;
GO


/* ============================================================
	1. Modelo de recuperación FULL
	============================================================ */

-- FULL permite respaldar el log y restaurar a un momento exacto (STOPAT)
ALTER DATABASE AdventureWorks2014 SET RECOVERY FULL;
GO

-- Verifica las páginas con CHECKSUM
ALTER DATABASE AdventureWorks2014 SET PAGE_VERIFY CHECKSUM;
GO

SELECT
	d.name,
	d.recovery_model_desc,
	d.page_verify_option_desc
FROM sys.databases AS d
WHERE d.name = N'AdventureWorks2014';
GO


/* ============================================================
	2. Acceso del operador a SQL Agent
	============================================================ */

USE msdb;
GO

-- Usuario en msdb para que el operador sea dueño de sus jobs y vea su historial
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_respaldos')
BEGIN
	CREATE USER usr_respaldos FOR LOGIN usr_respaldos;
END
GO

ALTER ROLE SQLAgentUserRole ADD MEMBER usr_respaldos;
GO


/* ============================================================
	3. Jobs de SQL Agent (dueño: usr_respaldos)
	============================================================ */

DECLARE @Jobs TABLE
(
	Orden INT,
	NombreJob SYSNAME,
	Descripcion NVARCHAR(512),
	Comando NVARCHAR(MAX),
	TipoFrecuencia INT,
	IntervaloFrecuencia INT,
	TipoSubdia INT,
	IntervaloSubdia INT,
	HoraInicio INT
);

-- Cada comando arma el nombre del archivo con la fecha y hora de ejecución
INSERT INTO @Jobs
VALUES
	(
		1,
		N'AW2014 - Respaldo FULL',
		N'Respaldo completo semanal de AdventureWorks2014 (domingo 01:00).',
		N'DECLARE @Marca VARCHAR(15) = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), ''-'', ''''), '':'', ''''), '' '', ''_'');
DECLARE @Archivo NVARCHAR(400) = N''/var/opt/mssql/backups/AW2014_FULL_'' + @Marca + N''.bak'';
BACKUP DATABASE AdventureWorks2014 TO DISK = @Archivo WITH INIT, CHECKSUM, COMPRESSION, NAME = N''AW2014 FULL'';',
		8,	-- semanal
		1,	-- domingo
		1,	-- una vez al día
		0,
		10000	-- 01:00:00
	),
	(
		2,
		N'AW2014 - Respaldo DIFERENCIAL',
		N'Respaldo diferencial diario de AdventureWorks2014 (lunes a sábado 01:00).',
		N'DECLARE @Marca VARCHAR(15) = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), ''-'', ''''), '':'', ''''), '' '', ''_'');
DECLARE @Archivo NVARCHAR(400) = N''/var/opt/mssql/backups/AW2014_DIFF_'' + @Marca + N''.bak'';
BACKUP DATABASE AdventureWorks2014 TO DISK = @Archivo WITH DIFFERENTIAL, INIT, CHECKSUM, COMPRESSION, NAME = N''AW2014 DIFF'';',
		8,	-- semanal
		126,	-- lunes a sábado (2+4+8+16+32+64)
		1,	-- una vez al día
		0,
		10000	-- 01:00:00
	),
	(
		3,
		N'AW2014 - Respaldo LOG',
		N'Respaldo del log de transacciones de AdventureWorks2014 cada 15 minutos.',
		N'DECLARE @Marca VARCHAR(15) = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), ''-'', ''''), '':'', ''''), '' '', ''_'');
DECLARE @Archivo NVARCHAR(400) = N''/var/opt/mssql/backups/AW2014_LOG_'' + @Marca + N''.trn'';
BACKUP LOG AdventureWorks2014 TO DISK = @Archivo WITH INIT, CHECKSUM, COMPRESSION, NAME = N''AW2014 LOG'';',
		4,	-- diario
		1,	-- todos los días
		4,	-- en minutos
		15,	-- cada 15 minutos
		0	-- desde las 00:00:00
	);

DECLARE @Orden INT = 1;
DECLARE @NombreJob SYSNAME;
DECLARE @Descripcion NVARCHAR(512);
DECLARE @Comando NVARCHAR(MAX);
DECLARE @TipoFrecuencia INT;
DECLARE @IntervaloFrecuencia INT;
DECLARE @TipoSubdia INT;
DECLARE @IntervaloSubdia INT;
DECLARE @HoraInicio INT;
DECLARE @NombreHorario SYSNAME;

WHILE @Orden <= 3
BEGIN
	SELECT
		@NombreJob = j.NombreJob,
		@Descripcion = j.Descripcion,
		@Comando = j.Comando,
		@TipoFrecuencia = j.TipoFrecuencia,
		@IntervaloFrecuencia = j.IntervaloFrecuencia,
		@TipoSubdia = j.TipoSubdia,
		@IntervaloSubdia = j.IntervaloSubdia,
		@HoraInicio = j.HoraInicio
	FROM @Jobs AS j
	WHERE j.Orden = @Orden;

	SET @NombreHorario = N'Horario - ' + @NombreJob;

	-- Si el job ya existe se recrea (el script se puede repetir)
	IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = @NombreJob)
	BEGIN
		EXEC msdb.dbo.sp_delete_job
			@job_name = @NombreJob,
			@delete_unused_schedule = 1;
	END

	EXEC msdb.dbo.sp_add_job
		@job_name = @NombreJob,
		@description = @Descripcion,
		@owner_login_name = N'usr_respaldos',
		@enabled = 1;

	EXEC msdb.dbo.sp_add_jobstep
		@job_name = @NombreJob,
		@step_name = N'Ejecutar respaldo',
		@subsystem = N'TSQL',
		@database_name = N'master',
		@command = @Comando,
		@retry_attempts = 1,
		@retry_interval = 1;

	EXEC msdb.dbo.sp_add_jobschedule
		@job_name = @NombreJob,
		@name = @NombreHorario,
		@enabled = 1,
		@freq_type = @TipoFrecuencia,
		@freq_interval = @IntervaloFrecuencia,
		@freq_subday_type = @TipoSubdia,
		@freq_subday_interval = @IntervaloSubdia,
		@freq_recurrence_factor = 1,
		@active_start_time = @HoraInicio;

	EXEC msdb.dbo.sp_add_jobserver
		@job_name = @NombreJob,
		@server_name = N'(local)';

	PRINT N'Job creado: ' + @NombreJob;

	SET @Orden = @Orden + 1;
END
GO

-- Revisa los jobs y sus horarios
SELECT
	j.name AS Job,
	SUSER_SNAME(j.owner_sid) AS Dueno,
	j.enabled AS Activo,
	s.name AS Horario,
	s.freq_type AS TipoFrecuencia,
	s.freq_interval AS IntervaloFrecuencia,
	s.freq_subday_type AS TipoSubdia,
	s.freq_subday_interval AS IntervaloSubdia
FROM msdb.dbo.sysjobs AS j
	INNER JOIN msdb.dbo.sysjobschedules AS js
		ON js.job_id = j.job_id
	INNER JOIN msdb.dbo.sysschedules AS s
		ON s.schedule_id = js.schedule_id
WHERE j.name LIKE N'AW2014 - %'
ORDER BY
	j.name;
GO


/* ============================================================
	4. Cadena inicial ejecutada por el operador de respaldos
	============================================================ */

USE master;
GO

-- A partir de aquí todo corre con los permisos de usr_respaldos
EXECUTE AS LOGIN = N'usr_respaldos';

SELECT
	SUSER_NAME() AS EjecutaComo;

DECLARE @Marca VARCHAR(15);
DECLARE @Archivo NVARCHAR(400);

-- 4.1 Respaldo completo (inicio de la cadena)
SET @Marca = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), '-', ''), ':', ''), ' ', '_');
SET @Archivo = N'/var/opt/mssql/backups/AW2014_FULL_' + @Marca + N'.bak';

BACKUP DATABASE AdventureWorks2014
TO DISK = @Archivo
WITH
	INIT,
	CHECKSUM,
	COMPRESSION,
	NAME = N'AW2014 FULL';

-- Espera para que cada archivo tenga una marca de tiempo distinta
WAITFOR DELAY '00:00:02';

-- 4.2 Primer respaldo del log
SET @Marca = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), '-', ''), ':', ''), ' ', '_');
SET @Archivo = N'/var/opt/mssql/backups/AW2014_LOG_' + @Marca + N'.trn';

BACKUP LOG AdventureWorks2014
TO DISK = @Archivo
WITH
	INIT,
	CHECKSUM,
	COMPRESSION,
	NAME = N'AW2014 LOG';

WAITFOR DELAY '00:00:02';

-- 4.3 Respaldo diferencial
SET @Marca = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), '-', ''), ':', ''), ' ', '_');
SET @Archivo = N'/var/opt/mssql/backups/AW2014_DIFF_' + @Marca + N'.bak';

BACKUP DATABASE AdventureWorks2014
TO DISK = @Archivo
WITH
	DIFFERENTIAL,
	INIT,
	CHECKSUM,
	COMPRESSION,
	NAME = N'AW2014 DIFF';

WAITFOR DELAY '00:00:02';

-- 4.4 Segundo respaldo del log
SET @Marca = REPLACE(REPLACE(REPLACE(CONVERT(VARCHAR(19), GETDATE(), 120), '-', ''), ':', ''), ' ', '_');
SET @Archivo = N'/var/opt/mssql/backups/AW2014_LOG_' + @Marca + N'.trn';

BACKUP LOG AdventureWorks2014
TO DISK = @Archivo
WITH
	INIT,
	CHECKSUM,
	COMPRESSION,
	NAME = N'AW2014 LOG';

-- Regresa a los permisos de sa
REVERT;

SELECT
	SUSER_NAME() AS EjecutaComo;
GO


/* ============================================================
	5. Verificación de la cadena de respaldos
	============================================================ */

-- Cadena desde el último FULL: tipo, LSN, usuario y archivo
SELECT
	bs.backup_set_id,
	CASE bs.type
		WHEN 'D' THEN 'FULL'
		WHEN 'I' THEN 'DIFERENCIAL'
		WHEN 'L' THEN 'LOG'
	END AS Tipo,
	bs.backup_start_date AS Inicio,
	bs.backup_finish_date AS Fin,
	bs.user_name AS Usuario,
	bs.first_lsn,
	bs.last_lsn,
	bs.database_backup_lsn,
	bs.has_backup_checksums AS ConChecksum,
	CAST(bs.compressed_backup_size / 1048576.0 AS DECIMAL(10, 2)) AS TamanoMB,
	bmf.physical_device_name AS Archivo
FROM msdb.dbo.backupset AS bs
	INNER JOIN msdb.dbo.backupmediafamily AS bmf
		ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'AdventureWorks2014'
	AND bs.is_copy_only = 0
	AND bs.backup_start_date >=
	(
		SELECT
			MAX(f.backup_start_date)
		FROM msdb.dbo.backupset AS f
		WHERE f.database_name = N'AdventureWorks2014'
			AND f.type = 'D'
			AND f.is_copy_only = 0
	)
ORDER BY
	bs.backup_start_date;
GO

-- Verifica que cada archivo de la cadena se pueda leer (RESTORE VERIFYONLY lo ejecuta sa)
DECLARE @Archivo NVARCHAR(400);
DECLARE @Sql NVARCHAR(MAX);

DECLARE cur_archivos CURSOR LOCAL FAST_FORWARD FOR
	SELECT
		bmf.physical_device_name
	FROM msdb.dbo.backupset AS bs
		INNER JOIN msdb.dbo.backupmediafamily AS bmf
			ON bmf.media_set_id = bs.media_set_id
	WHERE bs.database_name = N'AdventureWorks2014'
		AND bs.is_copy_only = 0
		AND bs.backup_start_date >=
		(
			SELECT
				MAX(f.backup_start_date)
			FROM msdb.dbo.backupset AS f
			WHERE f.database_name = N'AdventureWorks2014'
				AND f.type = 'D'
				AND f.is_copy_only = 0
		)
	ORDER BY
		bs.backup_start_date;

OPEN cur_archivos;

FETCH NEXT FROM cur_archivos INTO @Archivo;

WHILE @@FETCH_STATUS = 0
BEGIN
	SET @Sql = N'RESTORE VERIFYONLY FROM DISK = N''' + @Archivo + N''' WITH CHECKSUM;';
	PRINT N'Verificando: ' + @Archivo;
	EXEC sys.sp_executesql @Sql;

	FETCH NEXT FROM cur_archivos INTO @Archivo;
END

CLOSE cur_archivos;
DEALLOCATE cur_archivos;
GO
