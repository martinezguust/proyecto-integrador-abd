/*
	Proyecto integrador ABD
	Archivo: 01_funciones_escalares.sql
	Fase 3: Migración de CreditLimit y funciones escalares (UDFs)

	Precondiciones:
		- AdventureWorks2014 restaurada, limpia y con seguridad aplicada (fases 1 y 2).
		- Ejecutar con sa o adm_adventureworks (db_owner).

	Contenido:
		0. Migración: agrega Sales.Customer.CreditLimit (no existe en el modelo original).
		1. dbo.fn_CalcularEdad          : edad exacta en años a partir de BirthDate.
		2. dbo.fn_CalcularPrecioConIVA  : precio de lista + 16% de IVA.
		3. dbo.fn_EvaluarCredito        : 'Aprobado' si el límite de crédito es >= 7,500; si no, 'No aprobado'.
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


/* ============================================================
	0. MIGRACIÓN: columna CreditLimit en Sales.Customer
	============================================================ */

-- Agrega la columna solo si todavía no existe
IF COL_LENGTH(N'Sales.Customer', N'CreditLimit') IS NULL
BEGIN
	ALTER TABLE Sales.Customer
		ADD CreditLimit MONEY NULL
			CONSTRAINT CK_Customer_CreditLimit CHECK (CreditLimit >= 0.00);

	PRINT N'Columna Sales.Customer.CreditLimit creada.';
END
GO

-- Carga inicial de límites de prueba (de 1,500 a 15,000 según el CustomerID)
-- Solo llena los clientes que aún no tienen límite
UPDATE c
SET
	c.CreditLimit = ((c.CustomerID % 10) + 1) * 1500.00
FROM Sales.Customer AS c
WHERE c.CreditLimit IS NULL;
GO


/* ============================================================
	1. dbo.fn_CalcularEdad
	============================================================ */

CREATE OR ALTER FUNCTION dbo.fn_CalcularEdad
(
	@FechaNacimiento DATE
)
RETURNS INT
WITH SCHEMABINDING
AS
BEGIN
	DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);
	DECLARE @Edad INT;

	-- Sin fecha no hay edad
	IF @FechaNacimiento IS NULL
	BEGIN
		RETURN NULL;
	END

	SET @Edad = DATEDIFF(YEAR, @FechaNacimiento, @Hoy);

	-- Resta un año si todavía no cumple años en el año actual
	IF DATEADD(YEAR, @Edad, @FechaNacimiento) > @Hoy
	BEGIN
		SET @Edad = @Edad - 1;
	END

	RETURN @Edad;
END
GO


/* ============================================================
	2. dbo.fn_CalcularPrecioConIVA
	============================================================ */

CREATE OR ALTER FUNCTION dbo.fn_CalcularPrecioConIVA
(
	@PrecioLista MONEY
)
RETURNS MONEY
WITH SCHEMABINDING
AS
BEGIN
	-- Aplica el 16% de IVA y redondea a 2 decimales
	RETURN ROUND(@PrecioLista * 1.16, 2);
END
GO


/* ============================================================
	3. dbo.fn_EvaluarCredito
	============================================================ */

CREATE OR ALTER FUNCTION dbo.fn_EvaluarCredito
(
	@LimiteCredito MONEY
)
RETURNS VARCHAR(12)
WITH SCHEMABINDING
AS
BEGIN
	-- Sin límite registrado se considera no aprobado
	RETURN
		CASE
			WHEN @LimiteCredito >= 7500.00 THEN 'Aprobado'
			ELSE 'No aprobado'
		END;
END
GO


/* ============================================================
	Pruebas rápidas
	============================================================ */

-- Edad: cumple hoy, cumple mañana, 29 de febrero y NULL
SELECT
	dbo.fn_CalcularEdad(DATEADD(YEAR, -30, CAST(GETDATE() AS DATE))) AS CumpleHoy_30,
	dbo.fn_CalcularEdad(DATEADD(DAY, 1, DATEADD(YEAR, -30, CAST(GETDATE() AS DATE)))) AS CumpleManana_29,
	dbo.fn_CalcularEdad('2000-02-29') AS Bisiesto,
	dbo.fn_CalcularEdad(NULL) AS SinFecha_NULL;

-- IVA: 100 -> 116.00, 0 -> 0.00, 3578.27 -> 4150.79, NULL -> NULL
SELECT
	dbo.fn_CalcularPrecioConIVA(100.00) AS Precio100,
	dbo.fn_CalcularPrecioConIVA(0.00) AS Precio0,
	dbo.fn_CalcularPrecioConIVA(3578.27) AS Precio3578_27,
	dbo.fn_CalcularPrecioConIVA(NULL) AS PrecioNULL;

-- Crédito: límites alrededor de 7,500
SELECT
	dbo.fn_EvaluarCredito(7499.99) AS Limite7499_99,
	dbo.fn_EvaluarCredito(7500.00) AS Limite7500,
	dbo.fn_EvaluarCredito(7500.01) AS Limite7500_01,
	dbo.fn_EvaluarCredito(NULL) AS LimiteNULL;
GO
