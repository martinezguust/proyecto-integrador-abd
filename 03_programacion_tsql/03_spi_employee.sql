/*
	Proyecto integrador ABD
	Archivo: 03_spi_employee.sql
	Fase 3: HumanResources.spi_employee (Insertar empleado)

	Qué hace:
		En una sola transacción crea:
			1. Person.BusinessEntity               (genera el ID)
			2. Person.Person                       (PersonType = 'EM')
			3. HumanResources.Employee
			4. HumanResources.EmployeeDepartmentHistory (departamento y turno, desde HireDate)

	Respuesta:
		@BusinessEntityID : ID del empleado creado (SCOPE_IDENTITY)
		@Estado           : 200 éxito | 400 validación, duplicado o faltante | 500 error interno
		@Mensaje          : descripción del resultado

	Nota: los rangos que ya controla la tabla con CHECK (edad mínima de 18, fecha de contratación,
	horas de vacaciones y enfermedad) los valida el motor; si se violan, el SP responde 500.
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE HumanResources.spi_employee
	@FirstName NVARCHAR(50),
	@MiddleName NVARCHAR(50) = NULL,
	@LastName NVARCHAR(50),
	@NationalIDNumber NVARCHAR(15),
	@LoginID NVARCHAR(256),
	@JobTitle NVARCHAR(50),
	@BirthDate DATE,
	@MaritalStatus NCHAR(1),
	@Gender NCHAR(1),
	@HireDate DATE,
	@DepartmentID SMALLINT,
	@ShiftID TINYINT,
	@SalariedFlag BIT = 1,
	@VacationHours SMALLINT = 0,
	@SickLeaveHours SMALLINT = 0,
	@BusinessEntityID INT = NULL OUTPUT,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	SET @BusinessEntityID = NULL;

	BEGIN TRY

		-- Quita espacios y convierte textos vacíos en NULL
		SET @FirstName = NULLIF(TRIM(@FirstName), N'');
		SET @MiddleName = NULLIF(TRIM(@MiddleName), N'');
		SET @LastName = NULLIF(TRIM(@LastName), N'');
		SET @NationalIDNumber = NULLIF(TRIM(@NationalIDNumber), N'');
		SET @LoginID = NULLIF(TRIM(@LoginID), N'');
		SET @JobTitle = NULLIF(TRIM(@JobTitle), N'');
		SET @MaritalStatus = UPPER(@MaritalStatus);
		SET @Gender = UPPER(@Gender);


		/* ---------- Validaciones (antes de abrir la transacción) ---------- */

		-- Valida datos obligatorios
		IF @FirstName IS NULL
			OR @LastName IS NULL
			OR @NationalIDNumber IS NULL
			OR @LoginID IS NULL
			OR @JobTitle IS NULL
			OR @BirthDate IS NULL
			OR @MaritalStatus IS NULL
			OR @Gender IS NULL
			OR @HireDate IS NULL
			OR @DepartmentID IS NULL
			OR @ShiftID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Faltan datos obligatorios: nombre, apellido, NationalIDNumber, LoginID, puesto, fecha de nacimiento, estado civil, género, fecha de contratación, departamento y turno.';
			RETURN;
		END

		-- Valida estado civil y género
		IF @MaritalStatus NOT IN (N'S', N'M')
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El estado civil debe ser S (soltero) o M (casado).';
			RETURN;
		END

		IF @Gender NOT IN (N'F', N'M')
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El género debe ser F o M.';
			RETURN;
		END

		-- Valida que no se repita el NationalIDNumber
		IF EXISTS
		(
			SELECT 1
			FROM HumanResources.Employee AS e
			WHERE e.NationalIDNumber = @NationalIDNumber
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Ya existe un empleado con el NationalIDNumber ' + @NationalIDNumber + N'.';
			RETURN;
		END

		-- Valida que no se repita el LoginID
		IF EXISTS
		(
			SELECT 1
			FROM HumanResources.Employee AS e
			WHERE e.LoginID = @LoginID
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'Ya existe un empleado con el LoginID ' + @LoginID + N'.';
			RETURN;
		END

		-- Valida que existan el departamento y el turno
		IF NOT EXISTS
		(
			SELECT 1
			FROM HumanResources.Department AS d
			WHERE d.DepartmentID = @DepartmentID
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El departamento ' + CAST(@DepartmentID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END

		IF NOT EXISTS
		(
			SELECT 1
			FROM HumanResources.Shift AS s
			WHERE s.ShiftID = @ShiftID
		)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El turno ' + CAST(@ShiftID AS NVARCHAR(10)) + N' no existe.';
			RETURN;
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			-- Genera el ID en la tabla padre
			INSERT INTO Person.BusinessEntity (ModifiedDate)
			VALUES (GETDATE());

			SET @BusinessEntityID = CAST(SCOPE_IDENTITY() AS INT);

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
				@BusinessEntityID,
				N'EM',
				@FirstName,
				@MiddleName,
				@LastName
			);

			-- Datos laborales
			INSERT INTO HumanResources.Employee
			(
				BusinessEntityID,
				NationalIDNumber,
				LoginID,
				JobTitle,
				BirthDate,
				MaritalStatus,
				Gender,
				HireDate,
				SalariedFlag,
				VacationHours,
				SickLeaveHours,
				CurrentFlag
			)
			VALUES
			(
				@BusinessEntityID,
				@NationalIDNumber,
				@LoginID,
				@JobTitle,
				@BirthDate,
				@MaritalStatus,
				@Gender,
				@HireDate,
				@SalariedFlag,
				@VacationHours,
				@SickLeaveHours,
				1
			);

			-- Departamento y turno iniciales
			INSERT INTO HumanResources.EmployeeDepartmentHistory
			(
				BusinessEntityID,
				DepartmentID,
				ShiftID,
				StartDate
			)
			VALUES
			(
				@BusinessEntityID,
				@DepartmentID,
				@ShiftID,
				@HireDate
			);

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Empleado creado correctamente con ID ' + CAST(@BusinessEntityID AS NVARCHAR(10)) + N'.';

	END TRY
	BEGIN CATCH

		IF @@TRANCOUNT > 0
		BEGIN
			ROLLBACK TRANSACTION;
		END

		SET @BusinessEntityID = NULL;
		SET @Estado = 500;
		SET @Mensaje = N'Error interno: ' + ERROR_MESSAGE();

	END CATCH
END
GO
