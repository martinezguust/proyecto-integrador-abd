/*
	Proyecto integrador ABD
	Archivo: 14_sps_customer.sql
	Fase 3: Sales.sps_customer (Consultar clientes)

	Qué hace:
		- @CustomerID con valor : regresa ese cliente.
		- @CustomerID en NULL   : regresa todos los clientes.
		- Columnas: Id, FirstName, MiddleName, LastName, AccountNumber, CreditLimit y
		  EstatusCredito (dbo.fn_EvaluarCredito).
		- LEFT JOIN a Person.Person porque no todos los clientes tienen persona (tiendas).

	Respuesta:
		@Estado  : 200 éxito | 400 no existe | 500 error interno
		@Mensaje : descripción del resultado
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE Sales.sps_customer
	@CustomerID INT = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @Filas INT;

	BEGIN TRY

		/* ---------- Validaciones ---------- */

		-- Si se pide un cliente, valida que exista
		IF @CustomerID IS NOT NULL
			AND NOT EXISTS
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


		/* ---------- Consulta (transacción corta de solo lectura, por estándar del proyecto) ---------- */

		BEGIN TRANSACTION;

			SELECT
				c.CustomerID AS Id,
				p.FirstName,
				p.MiddleName,
				p.LastName,
				c.AccountNumber,
				c.CreditLimit,
				dbo.fn_EvaluarCredito(c.CreditLimit) AS EstatusCredito
			FROM Sales.Customer AS c
				LEFT JOIN Person.Person AS p
					ON p.BusinessEntityID = c.PersonID
			WHERE c.CustomerID = ISNULL(@CustomerID, c.CustomerID)
			ORDER BY
				c.CustomerID;

			SET @Filas = @@ROWCOUNT;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Consulta correcta: ' + CAST(@Filas AS NVARCHAR(10)) + N' cliente(s).';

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
