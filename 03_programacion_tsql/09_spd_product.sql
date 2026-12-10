/*
	Proyecto integrador ABD
	Archivo: 09_spd_product.sql
	Fase 3: Production.spd_product (Eliminar producto - borrado real)

	Qué hace:
		Borra el producto solo si no tiene historial. Se considera historial cualquier registro
		en las tablas que lo referencian: ventas, compras, órdenes de trabajo, movimientos,
		inventario, costos, precios, fotos, reseñas, documentos, proveedores, ofertas,
		carritos y lista de materiales. Si tiene historial responde 400 y no borra nada.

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


CREATE OR ALTER PROCEDURE Production.spd_product
	@ProductID INT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @Historial NVARCHAR(1000) = N'';

	BEGIN TRY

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

		-- Revisa cada tabla que referencia al producto
		IF EXISTS (SELECT 1 FROM Sales.SalesOrderDetail AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' ventas,';

		IF EXISTS (SELECT 1 FROM Purchasing.PurchaseOrderDetail AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' compras,';

		IF EXISTS (SELECT 1 FROM Production.WorkOrder AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' órdenes de trabajo,';

		IF EXISTS (SELECT 1 FROM Production.TransactionHistory AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' movimientos,';

		IF EXISTS (SELECT 1 FROM Production.ProductInventory AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' inventario,';

		IF EXISTS (SELECT 1 FROM Production.ProductCostHistory AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' historial de costos,';

		IF EXISTS (SELECT 1 FROM Production.ProductListPriceHistory AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' historial de precios,';

		IF EXISTS (SELECT 1 FROM Production.ProductProductPhoto AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' fotos,';

		IF EXISTS (SELECT 1 FROM Production.ProductReview AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' reseñas,';

		IF EXISTS (SELECT 1 FROM Production.ProductDocument AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' documentos,';

		IF EXISTS (SELECT 1 FROM Purchasing.ProductVendor AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' proveedores,';

		IF EXISTS (SELECT 1 FROM Sales.SpecialOfferProduct AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' ofertas,';

		IF EXISTS (SELECT 1 FROM Sales.ShoppingCartItem AS x WHERE x.ProductID = @ProductID)
			SET @Historial = @Historial + N' carritos,';

		IF EXISTS
		(
			SELECT 1
			FROM Production.BillOfMaterials AS x
			WHERE x.ProductAssemblyID = @ProductID
				OR x.ComponentID = @ProductID
		)
			SET @Historial = @Historial + N' lista de materiales,';

		-- Con historial no se borra
		IF @Historial <> N''
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El producto ' + CAST(@ProductID AS NVARCHAR(10)) + N' tiene historial y no se puede eliminar:' + LEFT(@Historial, LEN(@Historial) - 1) + N'.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			DELETE p
			FROM Production.Product AS p
			WHERE p.ProductID = @ProductID;

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Producto ' + CAST(@ProductID AS NVARCHAR(10)) + N' eliminado correctamente.';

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
