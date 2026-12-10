/*
	Proyecto integrador ABD
	Archivo: 11_spi_customer.sql
	Fase 3: Sales.spi_customer (Insertar cliente)

	Qué hace:
		En una sola transacción crea:
			1. Person.BusinessEntity   (genera el ID de la persona)
			2. Person.Person           (PersonType = 'IN', cliente individual)
			3. Person.EmailAddress     (correo del cliente)
			4. Sales.Customer          (genera el CustomerID; AccountNumber lo calcula la tabla)

	Respuesta:
		@CustomerID : ID del cliente creado (SCOPE_IDENTITY)
		@PersonID   : ID de la persona creada
		@Estado     : 200 éxito | 400 validación, duplicado o faltante | 500 error interno
		@Mensaje    : descripción del resultado

	Nota: CreditLimit >= 0 lo controla la tabla con CHECK; si se viola, el SP responde 500.
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE Sales.spi_customer
	@FirstName NVARCHAR(50),
	@MiddleName NVARCHAR(50) = NULL,
	@LastName NVARCHAR(50),
	@EmailAddress NVARCHAR(50),
	@TerritoryID INT = NULL,
	@CreditLimit MONEY = NULL,
	@CustomerID INT = NULL OUTPUT,
	@PersonID INT = NULL OUTPUT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	SET @CustomerID = NULL;
	SET @PersonID = NULL;

	BEGIN TRY

		-- Quita espacios y convierte textos vacíos en NULL
		SET @FirstName = NULLIF(TRIM(@FirstName), N'');
		SET @MiddleName = NULLIF(TRIM(@MiddleName), N'');
		SET @LastName = NULLIF(TRIM(@LastName), N'');
		SET @EmailAddress = NULLIF(TRIM(@EmailAddress), N'');


		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida datos obligatorios
		IF @FirstName IS NULL
			OR @LastName IS NULL
			OR @EmailAddress IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Faltan datos obligatorios: nombre, apellido y correo electrónico.';
			RETURN;
		END

		-- Valida el formato básico del correo
		IF @EmailAddress NOT LIKE N'%_@_%._%'
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El correo ' + @EmailAddress + N' no tiene un formato válido.';
			RETURN;
		END

		-- Valida que el correo no esté registrado
		IF EXISTS
		(
			SELECT 1
			FROM Person.EmailAddress AS ea
			WHERE ea.EmailAddress = @EmailAddress
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El correo ' + @EmailAddress + N' ya está registrado.';
			RETURN;
		END

		-- Valida el territorio si se envía
		IF @TerritoryID IS NOT NULL
			AND NOT EXISTS
			(
				SELECT 1
				FROM Sales.SalesTerritory AS t
				WHERE t.TerritoryID = @TerritoryID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El territorio ' + CAST(@TerritoryID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			-- Genera el ID de la persona
			INSERT INTO Person.BusinessEntity (ModifiedDate)
			VALUES (GETDATE());

			SET @PersonID = CAST(SCOPE_IDENTITY() AS INT);

			-- Datos personales
			INSERT INTO Person.Person
			(
				BusinessEntityID,
				PersonType,
				FirstName,
				MiddleName,
				LastName
			)
			VALUES
			(
				@PersonID,
				N'IN',
				@FirstName,
				@MiddleName,
				@LastName
			);

			-- Correo electrónico
			INSERT INTO Person.EmailAddress
			(
				BusinessEntityID,
				EmailAddress
			)
			VALUES
			(
				@PersonID,
				@EmailAddress
			);

			-- Cliente
			INSERT INTO Sales.Customer
			(
				PersonID,
				TerritoryID,
				CreditLimit
			)
			VALUES
			(
				@PersonID,
				@TerritoryID,
				@CreditLimit
			);

			SET @CustomerID = CAST(SCOPE_IDENTITY() AS INT);

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Cliente creado correctamente con ID ' + CAST(@CustomerID AS NVARCHAR(10)) + N'.';

	END TRY
	BEGIN CATCH

		IF @@TRANCOUNT > 0
		BEGIN
			ROLLBACK TRANSACTION;
		END

		SET @CustomerID = NULL;
		SET @PersonID = NULL;
		SET @Estado = 500;
		SET @Mensaje = N'Error interno: ' + ERROR_MESSAGE();

	END CATCH
END
GO
