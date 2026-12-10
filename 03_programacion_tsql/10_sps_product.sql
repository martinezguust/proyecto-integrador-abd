/*
	Proyecto integrador ABD
	Archivo: 10_sps_product.sql
	Fase 3: Production.sps_product (Consultar productos)

	Qué hace:
		- @ProductID con valor : regresa ese producto.
		- @ProductID en NULL   : regresa todos los productos.
		- Columnas: Id, Name, ProductNumber, ListPrice y PrecioConIVA (dbo.fn_CalcularPrecioConIVA).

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


CREATE OR ALTER PROCEDURE Production.sps_product
	@ProductID INT = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @Filas INT;

	BEGIN TRY

		/* ---------- Validaciones ---------- */

		-- Si se pide un producto, valida que exista
		IF @ProductID IS NOT NULL
			AND NOT EXISTS
			(
				SELECT 1
				FROM Production.Product AS p
				WHERE p.ProductID = @ProductID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El producto ' + CAST(@ProductID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END


		/* ---------- Consulta (transacción corta de solo lectura, por estándar del proyecto) ---------- */

		BEGIN TRANSACTION;

			SELECT
				p.ProductID AS Id,
				p.Name,
				p.ProductNumber,
				p.ListPrice,
				dbo.fn_CalcularPrecioConIVA(p.ListPrice) AS PrecioConIVA
			FROM Production.Product AS p
			WHERE p.ProductID = ISNULL(@ProductID, p.ProductID)
			ORDER BY
				p.ProductID;

			SET @Filas = @@ROWCOUNT;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Consulta correcta: ' + CAST(@Filas AS NVARCHAR(10)) + N' producto(s).';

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
