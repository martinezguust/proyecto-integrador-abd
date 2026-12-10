/*
	Proyecto integrador ABD
	Archivo: 12_spu_customer.sql
	Fase 3: Sales.spu_customer (Actualizar cliente)

	Qué hace:
		- Actualiza solo los datos que se envían (los parámetros en NULL conservan el valor actual).
		- Sales.Customer: territorio y límite de crédito.
		- Person.Person y Person.EmailAddress: nombre y correo (solo si el cliente es una persona).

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


CREATE OR ALTER PROCEDURE Sales.spu_customer
	@CustomerID INT,
	@FirstName NVARCHAR(50) = NULL,
	@MiddleName NVARCHAR(50) = NULL,
	@LastName NVARCHAR(50) = NULL,
	@EmailAddress NVARCHAR(50) = NULL,
	@TerritoryID INT = NULL,
	@CreditLimit MONEY = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @PersonID INT;

	BEGIN TRY

		-- Quita espacios y convierte textos vacíos en NULL
		SET @FirstName = NULLIF(TRIM(@FirstName), N'');
		SET @MiddleName = NULLIF(TRIM(@MiddleName), N'');
		SET @LastName = NULLIF(TRIM(@LastName), N'');
		SET @EmailAddress = NULLIF(TRIM(@EmailAddress), N'');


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

		-- Valida que venga al menos un dato para actualizar
		IF @FirstName IS NULL
			AND @MiddleName IS NULL
			AND @LastName IS NULL
			AND @EmailAddress IS NULL
			AND @TerritoryID IS NULL
			AND @CreditLimit IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'No se envió ningún dato para actualizar.';
			RETURN;
		END

		SELECT
			@PersonID = c.PersonID
		FROM Sales.Customer AS c
		WHERE c.CustomerID = @CustomerID;

		-- Nombre y correo solo aplican a clientes que son personas
		IF @PersonID IS NULL
			AND (@FirstName IS NOT NULL OR @MiddleName IS NOT NULL OR @LastName IS NOT NULL OR @EmailAddress IS NOT NULL)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El cliente ' + CAST(@CustomerID AS NVARCHAR(10)) + N' es una tienda sin persona asociada: no tiene nombre ni correo que actualizar.';
			RETURN;
		END

		-- Valida el formato del correo y que no lo tenga otra persona
		IF @EmailAddress IS NOT NULL AND @EmailAddress NOT LIKE N'%_@_%._%'
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El correo ' + @EmailAddress + N' no tiene un formato válido.';
			RETURN;
		END

		IF @EmailAddress IS NOT NULL
			AND EXISTS
			(
				SELECT 1
				FROM Person.EmailAddress AS ea
				WHERE ea.EmailAddress = @EmailAddress
					AND ea.BusinessEntityID <> @PersonID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El correo ' + @EmailAddress + N' ya pertenece a otra persona.';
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

			-- Datos del cliente
			UPDATE c
			SET
				c.TerritoryID = ISNULL(@TerritoryID, c.TerritoryID),
				c.CreditLimit = ISNULL(@CreditLimit, c.CreditLimit),
				c.ModifiedDate = GETDATE()
			FROM Sales.Customer AS c
			WHERE c.CustomerID = @CustomerID;

			-- Nombre de la persona
			UPDATE p
			SET
				p.FirstName = ISNULL(@FirstName, p.FirstName),
				p.MiddleName = ISNULL(@MiddleName, p.MiddleName),
				p.LastName = ISNULL(@LastName, p.LastName),
				p.ModifiedDate = GETDATE()
			FROM Person.Person AS p
			WHERE p.BusinessEntityID = @PersonID
				AND (@FirstName IS NOT NULL OR @MiddleName IS NOT NULL OR @LastName IS NOT NULL);

			-- Correo: actualiza el principal o lo crea si no tiene
			IF @EmailAddress IS NOT NULL
			BEGIN
				IF EXISTS
				(
					SELECT 1
					FROM Person.EmailAddress AS ea
					WHERE ea.BusinessEntityID = @PersonID
				)
				BEGIN
					UPDATE ea
					SET
						ea.EmailAddress = @EmailAddress,
						ea.ModifiedDate = GETDATE()
					FROM Person.EmailAddress AS ea
					WHERE ea.BusinessEntityID = @PersonID
						AND ea.EmailAddressID =
						(
							SELECT
								MIN(ea2.EmailAddressID)
							FROM Person.EmailAddress AS ea2
							WHERE ea2.BusinessEntityID = @PersonID
						);
				END
				ELSE
				BEGIN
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
				END
			END

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Cliente ' + CAST(@CustomerID AS NVARCHAR(10)) + N' actualizado correctamente.';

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
