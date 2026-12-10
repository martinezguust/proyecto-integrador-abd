/*
	Proyecto integrador ABD
	Archivo: 02_limpieza_objetos.sql
	Fase 1: Eliminación dinámica de los procedimientos almacenados predeterminados

	Precondiciones:
		- AdventureWorks2014 recién restaurada (01_restore_adventureworks.sql).
		- Ejecutar con sa o con un usuario db_owner.

	Funcionamiento:
		- Recorre sys.procedures con un cursor y genera un DROP PROCEDURE por cada SP.
		- Usa QUOTENAME para armar nombres calificados Esquema.Procedimiento.
		- No toca los SPs del equipo (prefijos spi_, spu_, spd_, sps_), así se puede repetir sin perderlos.

	Resultado esperado:
		- 0 procedimientos predeterminados al final.
*/

USE AdventureWorks2014;
GO


-- 1. Lista los SPs que se van a eliminar (revisión previa)
SELECT
	s.name AS Esquema,
	p.name AS Procedimiento,
	p.create_date AS FechaCreacion
FROM sys.procedures AS p
	INNER JOIN sys.schemas AS s
		ON s.schema_id = p.schema_id
WHERE p.is_ms_shipped = 0
	AND p.name NOT LIKE N'spi[_]%'
	AND p.name NOT LIKE N'spu[_]%'
	AND p.name NOT LIKE N'spd[_]%'
	AND p.name NOT LIKE N'sps[_]%'
ORDER BY
	s.name,
	p.name;
GO


-- 2. Elimina los SPs con SQL dinámico
SET NOCOUNT ON;

DECLARE @Esquema SYSNAME;
DECLARE @Procedimiento SYSNAME;
DECLARE @Sql NVARCHAR(MAX);
DECLARE @Eliminados INT = 0;

-- Asegura que solo se limpie la base del proyecto
IF DB_NAME() <> N'AdventureWorks2014'
BEGIN
	RAISERROR(N'Este script solo debe ejecutarse en AdventureWorks2014.', 16, 1);
	RETURN;
END

DECLARE cur_procedimientos CURSOR LOCAL FAST_FORWARD FOR
	SELECT
		s.name,
		p.name
	FROM sys.procedures AS p
		INNER JOIN sys.schemas AS s
			ON s.schema_id = p.schema_id
	WHERE p.is_ms_shipped = 0
		AND p.name NOT LIKE N'spi[_]%'
		AND p.name NOT LIKE N'spu[_]%'
		AND p.name NOT LIKE N'spd[_]%'
		AND p.name NOT LIKE N'sps[_]%';

OPEN cur_procedimientos;

FETCH NEXT FROM cur_procedimientos INTO @Esquema, @Procedimiento;

WHILE @@FETCH_STATUS = 0
BEGIN
	SET @Sql = N'DROP PROCEDURE ' + QUOTENAME(@Esquema) + N'.' + QUOTENAME(@Procedimiento) + N';';

	BEGIN TRY
		EXEC sys.sp_executesql @Sql;
		SET @Eliminados = @Eliminados + 1;
		PRINT N'Eliminado: ' + QUOTENAME(@Esquema) + N'.' + QUOTENAME(@Procedimiento);
	END TRY
	BEGIN CATCH
		PRINT N'Error al eliminar ' + QUOTENAME(@Esquema) + N'.' + QUOTENAME(@Procedimiento) + N': ' + ERROR_MESSAGE();
	END CATCH

	FETCH NEXT FROM cur_procedimientos INTO @Esquema, @Procedimiento;
END

CLOSE cur_procedimientos;
DEALLOCATE cur_procedimientos;

PRINT N'Total de procedimientos eliminados: ' + CAST(@Eliminados AS NVARCHAR(10));
GO


-- 3. Verifica que ya no queden SPs predeterminados
SELECT
	COUNT(*) AS SPsPredeterminadosRestantes
FROM sys.procedures AS p
WHERE p.is_ms_shipped = 0
	AND p.name NOT LIKE N'spi[_]%'
	AND p.name NOT LIKE N'spu[_]%'
	AND p.name NOT LIKE N'spd[_]%'
	AND p.name NOT LIKE N'sps[_]%';
GO
