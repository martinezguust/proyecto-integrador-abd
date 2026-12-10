/*
	Proyecto integrador ABD
	Archivo: 05_spd_employee.sql
	Fase 3: HumanResources.spd_employee (Eliminar empleado - borrado lógico)

	Por qué es lógico:
		AdventureWorks tiene el trigger HumanResources.dEmployee (INSTEAD OF DELETE) que impide
		borrar empleados; solo permite marcarlos como no vigentes. Además el empleado tiene historial
		(pagos, departamentos, órdenes de compra) que debe conservarse.

	Qué hace:
		- Marca HumanResources.Employee.CurrentFlag = 0.
		- Cierra su asignación vigente de departamento (EndDate = hoy).

	Respuesta:
		@Estado  : 200 éxito | 400 validación, no existe o ya estaba dado de baja | 500 error interno
		@Mensaje : descripción del resultado
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE HumanResources.spd_employee
	@BusinessEntityID INT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);

	BEGIN TRY

		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida que se envíe el ID
		IF @BusinessEntityID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El BusinessEntityID es obligatorio.';
			RETURN;
		END

		-- Valida que el empleado exista
		IF NOT EXISTS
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

		-- Valida que siga vigente
		IF EXISTS
		(
			SELECT 1
			FROM HumanResources.Employee AS e
			WHERE e.BusinessEntityID = @BusinessEntityID
				AND e.CurrentFlag = 0
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El empleado ' + CAST(@BusinessEntityID AS NVARCHAR(10)) + N' ya estaba dado de baja.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			-- Baja lógica
			UPDATE e
			SET
				e.CurrentFlag = 0,
				e.ModifiedDate = GETDATE()
			FROM HumanResources.Employee AS e
			WHERE e.BusinessEntityID = @BusinessEntityID;

			-- Cierra el departamento vigente
			UPDATE edh
			SET
				edh.EndDate = @Hoy,
				edh.ModifiedDate = GETDATE()
			FROM HumanResources.EmployeeDepartmentHistory AS edh
			WHERE edh.BusinessEntityID = @BusinessEntityID
				AND edh.EndDate IS NULL;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Empleado ' + CAST(@BusinessEntityID AS NVARCHAR(10)) + N' dado de baja (CurrentFlag = 0).';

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
