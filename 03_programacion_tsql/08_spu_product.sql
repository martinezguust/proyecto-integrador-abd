/*
	Proyecto integrador ABD
	Archivo: 08_spu_product.sql
	Fase 3: Production.spu_product (Actualizar producto)

	Qué hace:
		Actualiza solo los datos que se envían (los parámetros en NULL conservan el valor actual).

	Respuesta:
		@Estado  : 200 éxito | 400 validación, duplicado o no existe | 500 error interno
		@Mensaje : descripción del resultado
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE Production.spu_product
	@ProductID INT,
	@Name NVARCHAR(50) = NULL,
	@ProductNumber NVARCHAR(25) = NULL,
	@SafetyStockLevel SMALLINT = NULL,
	@ReorderPoint SMALLINT = NULL,
	@StandardCost MONEY = NULL,
	@ListPrice MONEY = NULL,
	@MakeFlag BIT = NULL,
	@FinishedGoodsFlag BIT = NULL,
	@Color NVARCHAR(15) = NULL,
	@DaysToManufacture INT = NULL,
	@ProductSubcategoryID INT = NULL,
	@ProductModelID INT = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	BEGIN TRY

		-- Quita espacios y convierte textos vacíos en NULL
		SET @Name = NULLIF(TRIM(@Name), N'');
		SET @ProductNumber = NULLIF(TRIM(@ProductNumber), N'');
		SET @Color = NULLIF(TRIM(@Color), N'');


		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida que se envíe el ID
		IF @ProductID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El ProductID es obligatorio.';
			RETURN;
		END

		-- Valida que el producto exista
		IF NOT EXISTS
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

		-- Valida que venga al menos un dato para actualizar
		IF @Name IS NULL
			AND @ProductNumber IS NULL
			AND @SafetyStockLevel IS NULL
			AND @ReorderPoint IS NULL
			AND @StandardCost IS NULL
			AND @ListPrice IS NULL
			AND @MakeFlag IS NULL
			AND @FinishedGoodsFlag IS NULL
			AND @Color IS NULL
			AND @DaysToManufacture IS NULL
			AND @ProductSubcategoryID IS NULL
			AND @ProductModelID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'No se envió ningún dato para actualizar.';
			RETURN;
		END

		-- Valida que el nombre y el número no los tenga otro producto
		IF @Name IS NOT NULL
			AND EXISTS
			(
				SELECT 1
				FROM Production.Product AS p
				WHERE p.Name = @Name
					AND p.ProductID <> @ProductID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El nombre ' + @Name + N' ya pertenece a otro producto.';
			RETURN;
		END

		IF @ProductNumber IS NOT NULL
			AND EXISTS
			(
				SELECT 1
				FROM Production.Product AS p
				WHERE p.ProductNumber = @ProductNumber
					AND p.ProductID <> @ProductID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El número ' + @ProductNumber + N' ya pertenece a otro producto.';
			RETURN;
		END

		-- Valida subcategoría y modelo si se envían
		IF @ProductSubcategoryID IS NOT NULL
			AND NOT EXISTS
			(
				SELECT 1
				FROM Production.ProductSubcategory AS ps
				WHERE ps.ProductSubcategoryID = @ProductSubcategoryID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'La subcategoría ' + CAST(@ProductSubcategoryID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END

		IF @ProductModelID IS NOT NULL
			AND NOT EXISTS
			(
				SELECT 1
				FROM Production.ProductModel AS pm
				WHERE pm.ProductModelID = @ProductModelID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El modelo ' + CAST(@ProductModelID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			UPDATE p
			SET
				p.Name = ISNULL(@Name, p.Name),
				p.ProductNumber = ISNULL(@ProductNumber, p.ProductNumber),
				p.SafetyStockLevel = ISNULL(@SafetyStockLevel, p.SafetyStockLevel),
				p.ReorderPoint = ISNULL(@ReorderPoint, p.ReorderPoint),
				p.StandardCost = ISNULL(@StandardCost, p.StandardCost),
				p.ListPrice = ISNULL(@ListPrice, p.ListPrice),
				p.MakeFlag = ISNULL(@MakeFlag, p.MakeFlag),
				p.FinishedGoodsFlag = ISNULL(@FinishedGoodsFlag, p.FinishedGoodsFlag),
				p.Color = ISNULL(@Color, p.Color),
				p.DaysToManufacture = ISNULL(@DaysToManufacture, p.DaysToManufacture),
				p.ProductSubcategoryID = ISNULL(@ProductSubcategoryID, p.ProductSubcategoryID),
				p.ProductModelID = ISNULL(@ProductModelID, p.ProductModelID),
				p.ModifiedDate = GETDATE()
			FROM Production.Product AS p
			WHERE p.ProductID = @ProductID;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Producto ' + CAST(@ProductID AS NVARCHAR(10)) + N' actualizado correctamente.';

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
