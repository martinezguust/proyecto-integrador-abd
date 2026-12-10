/*
	Proyecto integrador ABD
	Archivo: 02_vistas.sql
	Fase 4: Vistas corporativas consolidadas

	Precondiciones:
		- 01_funciones_escalares.sql ejecutado (agrega Sales.Customer.CreditLimit).
		- Roles rol_rrhh y rol_ventas creados (fase 2).
		- Ejecutar con sa o adm_adventureworks (db_owner).

	Buenas prácticas aplicadas:
		- WITH SCHEMABINDING: nadie puede cambiar las tablas base sin quitar antes la vista.
		- Columnas explícitas (sin SELECT *) y nombres calificados Esquema.Tabla.
		- JOIN explícitos sobre llaves primarias y foráneas (usan los índices existentes).

	Vistas:
		1. dbo.vw_EmpleadosDepartamento      : empleado + departamento y turno actuales.
		2. dbo.vw_DirectorioPersonasFinanzas : persona + correo, teléfono, tipo de teléfono y tarjeta de crédito.
		3. dbo.vw_ClientesTerritorios        : cliente + territorio y región.
*/

USE AdventureWorks2014;
GO

SET ANSI_NULLS ON;
GO

SET QUOTED_IDENTIFIER ON;
GO


/* ============================================================
	1. dbo.vw_EmpleadosDepartamento
	============================================================ */

CREATE OR ALTER VIEW dbo.vw_EmpleadosDepartamento
WITH SCHEMABINDING
AS
	SELECT
		e.BusinessEntityID,
		e.NationalIDNumber,
		p.FirstName,
		p.MiddleName,
		p.LastName,
		e.JobTitle,
		e.Gender,
		e.MaritalStatus,
		e.HireDate,
		e.CurrentFlag,
		d.DepartmentID,
		d.Name AS Departamento,
		d.GroupName AS GrupoDepartamento,
		s.ShiftID,
		s.Name AS Turno,
		s.StartTime AS HoraEntrada,
		s.EndTime AS HoraSalida,
		edh.StartDate AS FechaIngresoDepartamento
	FROM HumanResources.Employee AS e
		INNER JOIN Person.Person AS p
			ON p.BusinessEntityID = e.BusinessEntityID
		-- Solo la asignación vigente (EndDate NULL); LEFT para no perder empleados sin departamento
		LEFT JOIN HumanResources.EmployeeDepartmentHistory AS edh
			ON edh.BusinessEntityID = e.BusinessEntityID
			AND edh.EndDate IS NULL
		LEFT JOIN HumanResources.Department AS d
			ON d.DepartmentID = edh.DepartmentID
		LEFT JOIN HumanResources.Shift AS s
			ON s.ShiftID = edh.ShiftID;
GO


/* ============================================================
	2. dbo.vw_DirectorioPersonasFinanzas
	============================================================ */

CREATE OR ALTER VIEW dbo.vw_DirectorioPersonasFinanzas
WITH SCHEMABINDING
AS
	SELECT
		p.BusinessEntityID,
		p.PersonType,
		p.FirstName,
		p.MiddleName,
		p.LastName,
		ea.EmailAddress,
		pp.PhoneNumber,
		pnt.Name AS TipoTelefono,
		cc.CreditCardID,
		cc.CardType AS TipoTarjeta,
		-- Solo se muestran los últimos 4 dígitos de la tarjeta
		N'XXXX-XXXX-XXXX-' + RIGHT(cc.CardNumber, 4) AS TarjetaEnmascarada,
		cc.ExpMonth AS MesExpiracion,
		cc.ExpYear AS AnioExpiracion
	FROM Person.Person AS p
		LEFT JOIN Person.EmailAddress AS ea
			ON ea.BusinessEntityID = p.BusinessEntityID
		LEFT JOIN Person.PersonPhone AS pp
			ON pp.BusinessEntityID = p.BusinessEntityID
		LEFT JOIN Person.PhoneNumberType AS pnt
			ON pnt.PhoneNumberTypeID = pp.PhoneNumberTypeID
		LEFT JOIN Sales.PersonCreditCard AS pcc
			ON pcc.BusinessEntityID = p.BusinessEntityID
		LEFT JOIN Sales.CreditCard AS cc
			ON cc.CreditCardID = pcc.CreditCardID;
GO


/* ============================================================
	3. dbo.vw_ClientesTerritorios
	============================================================ */

CREATE OR ALTER VIEW dbo.vw_ClientesTerritorios
WITH SCHEMABINDING
AS
	SELECT
		c.CustomerID,
		c.AccountNumber,
		-- Un cliente puede ser persona, tienda o ambos
		CASE
			WHEN c.StoreID IS NOT NULL THEN N'Tienda'
			ELSE N'Persona'
		END AS TipoCliente,
		p.FirstName,
		p.MiddleName,
		p.LastName,
		st.Name AS Tienda,
		c.CreditLimit,
		t.TerritoryID,
		t.Name AS Territorio,
		t.[Group] AS Region,
		cr.CountryRegionCode,
		cr.Name AS Pais
	FROM Sales.Customer AS c
		LEFT JOIN Person.Person AS p
			ON p.BusinessEntityID = c.PersonID
		LEFT JOIN Sales.Store AS st
			ON st.BusinessEntityID = c.StoreID
		LEFT JOIN Sales.SalesTerritory AS t
			ON t.TerritoryID = c.TerritoryID
		LEFT JOIN Person.CountryRegion AS cr
			ON cr.CountryRegionCode = t.CountryRegionCode;
GO


/* ============================================================
	Permisos de lectura para cada área
	============================================================ */

-- RRHH consulta empleados; Ventas consulta clientes y el directorio financiero
GRANT SELECT ON dbo.vw_EmpleadosDepartamento TO rol_rrhh;
GRANT SELECT ON dbo.vw_ClientesTerritorios TO rol_ventas;
GRANT SELECT ON dbo.vw_DirectorioPersonasFinanzas TO rol_ventas;
GO


/* ============================================================
	Pruebas rápidas
	============================================================ */

SELECT
	(SELECT COUNT(*) FROM dbo.vw_EmpleadosDepartamento) AS FilasEmpleados,
	(SELECT COUNT(*) FROM HumanResources.Employee) AS TotalEmpleados,
	(SELECT COUNT(*) FROM dbo.vw_DirectorioPersonasFinanzas) AS FilasDirectorio,
	(SELECT COUNT(*) FROM Person.Person) AS TotalPersonas,
	(SELECT COUNT(*) FROM dbo.vw_ClientesTerritorios) AS FilasClientes,
	(SELECT COUNT(*) FROM Sales.Customer) AS TotalClientes;
GO
