/*
	Proyecto integrador ABD
	Archivo: 13_spd_customer.sql
	Fase 3: Sales.spd_customer (Eliminar cliente - borrado real)

	Qué hace:
		Borra el cliente de Sales.Customer solo si no tiene órdenes de venta
		(Sales.SalesOrderHeader). Si tiene historial responde 400 y no borra nada.
		Los datos de la persona (Person.Person, correo) se conservan en el directorio,
		porque la persona puede tener otros roles (empleado, contacto de tienda, etc.).

	Respuesta:
		@Estado  : 200 éxito | 400 validación, no existe o tiene historial | 500 error interno
		@Mensaje : descripción del resultado
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE Sales.spd_customer
	@CustomerID INT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	BEGIN TRY

		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida que se envíe el ID
		IF @CustomerID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El CustomerID es obligatorio.';
			RETURN;
		END

		-- Valida que el cliente exista
		IF NOT EXISTS
		(
			SELECT 1
			FROM Sales.Customer AS c
			WHERE c.CustomerID = @CustomerID
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El cliente ' + CAST(@CustomerID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END

		-- Valida que no tenga órdenes de venta
		IF EXISTS
		(
			SELECT 1
			FROM Sales.SalesOrderHeader AS soh
			WHERE soh.CustomerID = @CustomerID
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El cliente ' + CAST(@CustomerID AS NVARCHAR(10)) + N' tiene órdenes de venta y no se puede eliminar.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			DELETE c
			FROM Sales.Customer AS c
			WHERE c.CustomerID = @CustomerID;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Cliente ' + CAST(@CustomerID AS NVARCHAR(10)) + N' eliminado correctamente.';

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
