/*
	Proyecto integrador ABD
	Archivo: 04_spu_employee.sql
	Fase 3: HumanResources.spu_employee (Actualizar empleado)

	Qué hace:
		- Actualiza solo los datos que se envían (los parámetros en NULL conservan el valor actual).
		- Actualiza Person.Person (nombre) y HumanResources.Employee (datos laborales).
		- Si cambia el departamento o el turno, cierra la asignación vigente (EndDate = hoy)
		  y abre una nueva en HumanResources.EmployeeDepartmentHistory.

	Respuesta:
		@Estado  : 200 éxito | 400 validación, duplicado o no existe | 500 error interno
		@Mensaje : descripción del resultado

	Nota: con este diseño MiddleName no se puede borrar (NULL significa "no cambiar").
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


CREATE OR ALTER PROCEDURE HumanResources.spu_employee
	@BusinessEntityID INT,
	@FirstName NVARCHAR(50) = NULL,
	@MiddleName NVARCHAR(50) = NULL,
	@LastName NVARCHAR(50) = NULL,
	@NationalIDNumber NVARCHAR(15) = NULL,
	@LoginID NVARCHAR(256) = NULL,
	@JobTitle NVARCHAR(50) = NULL,
	@BirthDate DATE = NULL,
	@MaritalStatus NCHAR(1) = NULL,
	@Gender NCHAR(1) = NULL,
	@SalariedFlag BIT = NULL,
	@VacationHours SMALLINT = NULL,
	@SickLeaveHours SMALLINT = NULL,
	@DepartmentID SMALLINT = NULL,
	@ShiftID TINYINT = NULL,
	@Estado INT = NULL OUTPUT,
	@Mensaje NVARCHAR(4000) = NULL OUTPUT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @DepartamentoActual SMALLINT;
	DECLARE @TurnoActual TINYINT;
	DECLARE @CambiaDepartamento BIT = 0;
	DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);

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

		-- Valida que venga al menos un dato para actualizar
		IF @FirstName IS NULL
			AND @MiddleName IS NULL
			AND @LastName IS NULL
			AND @NationalIDNumber IS NULL
			AND @LoginID IS NULL
			AND @JobTitle IS NULL
			AND @BirthDate IS NULL
			AND @MaritalStatus IS NULL
			AND @Gender IS NULL
			AND @SalariedFlag IS NULL
			AND @VacationHours IS NULL
			AND @SickLeaveHours IS NULL
			AND @DepartmentID IS NULL
			AND @ShiftID IS NULL
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'No se envió ningún dato para actualizar.';
			RETURN;
		END

		-- Valida estado civil y género
		IF @MaritalStatus IS NOT NULL AND @MaritalStatus NOT IN (N'S', N'M')
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El estado civil debe ser S (soltero) o M (casado).';
			RETURN;
		END

		IF @Gender IS NOT NULL AND @Gender NOT IN (N'F', N'M')
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El género debe ser F o M.';
			RETURN;
		END

		-- Valida que el NationalIDNumber y el LoginID no los tenga otro empleado
		IF @NationalIDNumber IS NOT NULL
			AND EXISTS
			(
				SELECT 1
				FROM HumanResources.Employee AS e
				WHERE e.NationalIDNumber = @NationalIDNumber
					AND e.BusinessEntityID <> @BusinessEntityID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El NationalIDNumber ' + @NationalIDNumber + N' ya pertenece a otro empleado.';
			RETURN;
		END

		IF @LoginID IS NOT NULL
			AND EXISTS
			(
				SELECT 1
				FROM HumanResources.Employee AS e
				WHERE e.LoginID = @LoginID
					AND e.BusinessEntityID <> @BusinessEntityID
			)
		BEGIN
			SET @Estado = 400;
			SET @Mensaje = N'El LoginID ' + @LoginID + N' ya pertenece a otro empleado.';
			RETURN;
		END

		-- Valida departamento y turno si se envían
		IF @DepartmentID IS NOT NULL
			AND NOT EXISTS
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

		IF @ShiftID IS NOT NULL
			AND NOT EXISTS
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

		-- Revisa si cambia el departamento o el turno vigente
		IF @DepartmentID IS NOT NULL OR @ShiftID IS NOT NULL
		BEGIN
			SELECT
				@DepartamentoActual = edh.DepartmentID,
				@TurnoActual = edh.ShiftID
			FROM HumanResources.EmployeeDepartmentHistory AS edh
			WHERE edh.BusinessEntityID = @BusinessEntityID
				AND edh.EndDate IS NULL;

			-- Sin asignación vigente se necesitan los dos datos
			IF @DepartamentoActual IS NULL AND (@DepartmentID IS NULL OR @ShiftID IS NULL)
			BEGIN
				SET @Estado = 400;
				SET @Mensaje = N'El empleado no tiene departamento vigente: envíe DepartmentID y ShiftID.';
				RETURN;
			END

			SET @DepartmentID = ISNULL(@DepartmentID, @DepartamentoActual);
			SET @ShiftID = ISNULL(@ShiftID, @TurnoActual);

			IF @DepartamentoActual IS NULL
				OR @DepartmentID <> @DepartamentoActual
				OR @ShiftID <> @TurnoActual
			BEGIN
				SET @CambiaDepartamento = 1;
			END
		END


		/* ---------- Transacción ---------- */

		BEGIN TRANSACTION;

			-- Datos personales
			UPDATE p
			SET
				p.FirstName = ISNULL(@FirstName, p.FirstName),
				p.MiddleName = ISNULL(@MiddleName, p.MiddleName),
				p.LastName = ISNULL(@LastName, p.LastName),
				p.ModifiedDate = GETDATE()
			FROM Person.Person AS p
			WHERE p.BusinessEntityID = @BusinessEntityID
				AND (@FirstName IS NOT NULL OR @MiddleName IS NOT NULL OR @LastName IS NOT NULL);

			-- Datos laborales
			UPDATE e
			SET
				e.NationalIDNumber = ISNULL(@NationalIDNumber, e.NationalIDNumber),
				e.LoginID = ISNULL(@LoginID, e.LoginID),
				e.JobTitle = ISNULL(@JobTitle, e.JobTitle),
				e.BirthDate = ISNULL(@BirthDate, e.BirthDate),
				e.MaritalStatus = ISNULL(@MaritalStatus, e.MaritalStatus),
				e.Gender = ISNULL(@Gender, e.Gender),
				e.SalariedFlag = ISNULL(@SalariedFlag, e.SalariedFlag),
				e.VacationHours = ISNULL(@VacationHours, e.VacationHours),
				e.SickLeaveHours = ISNULL(@SickLeaveHours, e.SickLeaveHours),
				e.ModifiedDate = GETDATE()
			FROM HumanResources.Employee AS e
			WHERE e.BusinessEntityID = @BusinessEntityID;

			-- Cambio de departamento o turno: cierra el vigente y abre uno nuevo
			IF @CambiaDepartamento = 1
			BEGIN
				UPDATE edh
				SET
					edh.EndDate = @Hoy,
					edh.ModifiedDate = GETDATE()
				FROM HumanResources.EmployeeDepartmentHistory AS edh
				WHERE edh.BusinessEntityID = @BusinessEntityID
					AND edh.EndDate IS NULL;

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
					@Hoy
				);
			END

		COMMIT TRANSACTION;

		SET @Estado = 200;
		SET @Mensaje = N'Empleado ' + CAST(@BusinessEntityID AS NVARCHAR(10)) + N' actualizado correctamente.';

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
