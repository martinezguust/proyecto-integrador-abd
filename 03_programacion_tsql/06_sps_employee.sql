/*
	Proyecto integrador ABD
	Archivo: 06_sps_employee.sql
	Fase 3: HumanResources.sps_employee (Consultar empleados)

	Qué hace:
		- @BusinessEntityID con valor : regresa ese empleado.
		- @BusinessEntityID en NULL   : regresa todos los empleados.
		- Columnas: Id, FirstName, MiddleName, LastName, JobTitle, BirthDate, MaritalStatus, Gender,
		  CurrentFlag y Edad (dbo.fn_CalcularEdad).

	Respuesta:
		@Estado  : 200 éxito | 400 ID no válido o no existe | 500 error interno
		@Mensaje : descripción del resultado
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE HumanResources.sps_employee
	@BusinessEntityID INT = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @Filas INT;

	BEGIN TRY

		/* ---------- Validaciones ---------- */

		-- Si se pide un empleado, valida que exista
		IF @BusinessEntityID IS NOT NULL
			AND NOT EXISTS
			(
				SELECT 1
				FROM HumanResources.Employee AS e
				WHERE e.BusinessEntityID = @BusinessEntityID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El empleado ' + CAST(@BusinessEntityID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END


		/* ---------- Consulta (transacción corta de solo lectura, por estándar del proyecto) ---------- */

		BEGIN TRANSACTION;

			SELECT
				e.BusinessEntityID AS Id,
				p.FirstName,
				p.MiddleName,
				p.LastName,
				e.JobTitle,
				e.BirthDate,
				e.MaritalStatus,
				e.Gender,
				e.CurrentFlag,
				dbo.fn_CalcularEdad(e.BirthDate) AS Edad
			FROM HumanResources.Employee AS e
				INNER JOIN Person.Person AS p
					ON p.BusinessEntityID = e.BusinessEntityID
			WHERE e.BusinessEntityID = ISNULL(@BusinessEntityID, e.BusinessEntityID)
			ORDER BY
				e.BusinessEntityID;

			SET @Filas = @@ROWCOUNT;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Consulta correcta: ' + CAST(@Filas AS NVARCHAR(10)) + N' empleado(s).';

	END TRY
	BEGIN CATCH

		IF @@TRANCOUNT > 0
		BEGIN
			ROLLBACK TRANSACTION;
		END

		SET @Estado = 500;
		SET @Mensaje = N'Error interno: ' + ERROR_MESSAGE();

	END CATCH
END
GO
