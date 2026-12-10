/*
	Proyecto integrador ABD
	Archivo: 07_spi_product.sql
	Fase 3: Production.spi_product (Insertar producto)

	Qué hace:
		Inserta un producto en Production.Product y regresa su ProductID (SCOPE_IDENTITY).

	Respuesta:
		@ProductID : ID del producto creado
		@Estado    : 200 éxito | 400 validación, duplicado o faltante | 500 error interno
		@Mensaje   : descripción del resultado

	Nota: los rangos que ya controla la tabla con CHECK (costo y precio >= 0, stock de seguridad
	y punto de reorden > 0, fechas de venta) los valida el motor; si se violan, el SP responde 500.
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE Production.spi_product
	@Name NVARCHAR(50),
	@ProductNumber NVARCHAR(25),
	@SafetyStockLevel SMALLINT,
	@ReorderPoint SMALLINT,
	@StandardCost MONEY,
	@ListPrice MONEY,
	@MakeFlag BIT = 1,
	@FinishedGoodsFlag BIT = 1,
	@Color NVARCHAR(15) = NULL,
	@DaysToManufacture INT = 0,
	@ProductSubcategoryID INT = NULL,
	@ProductModelID INT = NULL,
	@SellStartDate DATETIME = NULL,
	@ProductID INT = NULL OUTPUT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	SET @ProductID = NULL;

	BEGIN TRY

		-- Quita espacios y convierte textos vacíos en NULL
		SET @Name = NULLIF(TRIM(@Name), N'');
		SET @ProductNumber = NULLIF(TRIM(@ProductNumber), N'');
		SET @Color = NULLIF(TRIM(@Color), N'');
		SET @SellStartDate = ISNULL(@SellStartDate, GETDATE());


		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida datos obligatorios
		IF @Name IS NULL
			OR @ProductNumber IS NULL
			OR @SafetyStockLevel IS NULL
			OR @ReorderPoint IS NULL
			OR @StandardCost IS NULL
			OR @ListPrice IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Faltan datos obligatorios: nombre, número de producto, stock de seguridad, punto de reorden, costo y precio de lista.';
			RETURN;
		END

		-- Valida que no se repita el nombre
		IF EXISTS
		(
			SELECT 1
			FROM Production.Product AS p
			WHERE p.Name = @Name
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Ya existe un producto con el nombre ' + @Name + N'.';
			RETURN;
		END

		-- Valida que no se repita el número de producto
		IF EXISTS
		(
			SELECT 1
			FROM Production.Product AS p
			WHERE p.ProductNumber = @ProductNumber
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Ya existe un producto con el número ' + @ProductNumber + N'.';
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

			INSERT INTO Production.Product
			(
				Name,
				ProductNumber,
				MakeFlag,
				FinishedGoodsFlag,
				Color,
				SafetyStockLevel,
				ReorderPoint,
				StandardCost,
				ListPrice,
				DaysToManufacture,
				ProductSubcategoryID,
				ProductModelID,
				SellStartDate
			)
			VALUES
			(
				@Name,
				@ProductNumber,
				@MakeFlag,
				@FinishedGoodsFlag,
				@Color,
				@SafetyStockLevel,
				@ReorderPoint,
				@StandardCost,
				@ListPrice,
				@DaysToManufacture,
				@ProductSubcategoryID,
				@ProductModelID,
				@SellStartDate
			);

			SET @ProductID = CAST(SCOPE_IDENTITY() AS INT);

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Producto creado correctamente con ID ' + CAST(@ProductID AS NVARCHAR(10)) + N'.';

	END TRY
	BEGIN CATCH

		IF @@TRANCOUNT > 0
		BEGIN
			ROLLBACK TRANSACTION;
		END

		SET @ProductID = NULL;
		SET @Estado = 500;
		SET @Mensaje = N'Error interno: ' + ERROR_MESSAGE();

	END CATCH
END
GO
