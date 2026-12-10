/*
	Proyecto integrador ABD
	Archivo: 01_logins_y_roles.sql
	Fase 2: Logins, usuarios, roles y permisos por área funcional

	Precondiciones:
		- AdventureWorks2014 restaurada y limpia (fase 1).
		- Ejecutar con sa (se crean logins a nivel servidor).
		- Las contraseñas NO están en este archivo. Se reciben como variables de sqlcmd:
			PWD_ADMIN, PWD_RRHH, PWD_PRODUCCION, PWD_VENTAS, PWD_RESPALDOS
		  Ejemplo: sqlcmd ... -v PWD_ADMIN="..." PWD_RRHH="..." -i 01_logins_y_roles.sql
		  (sqlcmd también las toma de variables de entorno con el mismo nombre).
		  En VS Code activar el modo SQLCMD y definirlas con :setvar antes de ejecutar.

	Cuentas que se crean:
		- adm_adventureworks : administrador de la base (db_owner)
		- usr_rrhh           : área Recursos Humanos (esquema HumanResources)
		- usr_produccion     : área Producción (esquema Production)
		- usr_ventas         : área Ventas (esquema Sales)
		- usr_respaldos      : operador de respaldos (db_backupoperator, sin acceso a datos)

	Resultado esperado:
		- Cada usuario de área lee y escribe solo en su esquema y no ve los objetos de las demás áreas.
*/

USE master;
GO


-- 1. Valida las contraseñas: mínimo 12 caracteres con mayúsculas, minúsculas y números
DECLARE @Claves TABLE
(
	Cuenta SYSNAME,
	Clave NVARCHAR(128)
);

INSERT INTO @Claves (Cuenta, Clave)
VALUES
	(N'adm_adventureworks', N'$(PWD_ADMIN)'),
	(N'usr_rrhh', N'$(PWD_RRHH)'),
	(N'usr_produccion', N'$(PWD_PRODUCCION)'),
	(N'usr_ventas', N'$(PWD_VENTAS)'),
	(N'usr_respaldos', N'$(PWD_RESPALDOS)');

IF EXISTS
(
	SELECT 1
	FROM @Claves AS c
	WHERE LEN(c.Clave) < 12
		OR c.Clave NOT LIKE N'%[A-Z]%' COLLATE Latin1_General_BIN
		OR c.Clave NOT LIKE N'%[a-z]%' COLLATE Latin1_General_BIN
		OR c.Clave NOT LIKE N'%[0-9]%'
)
BEGIN
	PRINT N'Alguna contraseña no cumple la política (12+ caracteres, mayúsculas, minúsculas y números). No se crea nada.';
	SET NOEXEC ON;
END
GO


-- 2. Logins a nivel servidor (CHECK_POLICY aplica la política de contraseñas del servidor)
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'adm_adventureworks')
BEGIN
	CREATE LOGIN adm_adventureworks
	WITH
		PASSWORD = N'$(PWD_ADMIN)',
		DEFAULT_DATABASE = AdventureWorks2014,
		CHECK_POLICY = ON,
		CHECK_EXPIRATION = OFF;
END

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'usr_rrhh')
BEGIN
	CREATE LOGIN usr_rrhh
	WITH
		PASSWORD = N'$(PWD_RRHH)',
		DEFAULT_DATABASE = AdventureWorks2014,
		CHECK_POLICY = ON,
		CHECK_EXPIRATION = OFF;
END

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'usr_produccion')
BEGIN
	CREATE LOGIN usr_produccion
	WITH
		PASSWORD = N'$(PWD_PRODUCCION)',
		DEFAULT_DATABASE = AdventureWorks2014,
		CHECK_POLICY = ON,
		CHECK_EXPIRATION = OFF;
END

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'usr_ventas')
BEGIN
	CREATE LOGIN usr_ventas
	WITH
		PASSWORD = N'$(PWD_VENTAS)',
		DEFAULT_DATABASE = AdventureWorks2014,
		CHECK_POLICY = ON,
		CHECK_EXPIRATION = OFF;
END

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'usr_respaldos')
BEGIN
	CREATE LOGIN usr_respaldos
	WITH
		PASSWORD = N'$(PWD_RESPALDOS)',
		DEFAULT_DATABASE = AdventureWorks2014,
		CHECK_POLICY = ON,
		CHECK_EXPIRATION = OFF;
END
GO


USE AdventureWorks2014;
GO


-- 3. Usuarios de base de datos ligados a cada login
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'adm_adventureworks')
BEGIN
	CREATE USER adm_adventureworks FOR LOGIN adm_adventureworks;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_rrhh')
BEGIN
	CREATE USER usr_rrhh FOR LOGIN usr_rrhh WITH DEFAULT_SCHEMA = HumanResources;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_produccion')
BEGIN
	CREATE USER usr_produccion FOR LOGIN usr_produccion WITH DEFAULT_SCHEMA = Production;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_ventas')
BEGIN
	CREATE USER usr_ventas FOR LOGIN usr_ventas WITH DEFAULT_SCHEMA = Sales;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_respaldos')
BEGIN
	CREATE USER usr_respaldos FOR LOGIN usr_respaldos;
END
GO


-- 4. Administrador con control total de la base
ALTER ROLE db_owner ADD MEMBER adm_adventureworks;
GO


-- 5. Roles personalizados por área funcional
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'rol_rrhh' AND type = 'R')
BEGIN
	CREATE ROLE rol_rrhh;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'rol_produccion' AND type = 'R')
BEGIN
	CREATE ROLE rol_produccion;
END

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'rol_ventas' AND type = 'R')
BEGIN
	CREATE ROLE rol_ventas;
END
GO

ALTER ROLE rol_rrhh ADD MEMBER usr_rrhh;
ALTER ROLE rol_produccion ADD MEMBER usr_produccion;
ALTER ROLE rol_ventas ADD MEMBER usr_ventas;
GO


-- 6. Recursos Humanos: CRUD y ejecución solo en HumanResources
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::HumanResources TO rol_rrhh;

-- Oculta los objetos de las demás áreas
DENY VIEW DEFINITION ON SCHEMA::Production TO rol_rrhh;
DENY VIEW DEFINITION ON SCHEMA::Sales TO rol_rrhh;
DENY VIEW DEFINITION ON SCHEMA::Purchasing TO rol_rrhh;
DENY VIEW DEFINITION ON SCHEMA::Person TO rol_rrhh;
GO


-- 7. Producción: CRUD y ejecución solo en Production
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::Production TO rol_produccion;

-- Oculta los objetos de las demás áreas
DENY VIEW DEFINITION ON SCHEMA::HumanResources TO rol_produccion;
DENY VIEW DEFINITION ON SCHEMA::Sales TO rol_produccion;
DENY VIEW DEFINITION ON SCHEMA::Purchasing TO rol_produccion;
DENY VIEW DEFINITION ON SCHEMA::Person TO rol_produccion;
GO


-- 8. Ventas: CRUD y ejecución solo en Sales
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::Sales TO rol_ventas;

-- Oculta los objetos de las demás áreas
DENY VIEW DEFINITION ON SCHEMA::HumanResources TO rol_ventas;
DENY VIEW DEFINITION ON SCHEMA::Production TO rol_ventas;
DENY VIEW DEFINITION ON SCHEMA::Purchasing TO rol_ventas;
DENY VIEW DEFINITION ON SCHEMA::Person TO rol_ventas;
GO


-- 9. Operador de respaldos: solo puede respaldar, sin leer ni escribir datos
ALTER ROLE db_backupoperator ADD MEMBER usr_respaldos;
ALTER ROLE db_denydatareader ADD MEMBER usr_respaldos;
ALTER ROLE db_denydatawriter ADD MEMBER usr_respaldos;
GO


-- 10. Revisión: miembros de cada rol
SELECT
	r.name AS Rol,
	m.name AS Usuario
FROM sys.database_role_members AS rm
	INNER JOIN sys.database_principals AS r
		ON r.principal_id = rm.role_principal_id
	INNER JOIN sys.database_principals AS m
		ON m.principal_id = rm.member_principal_id
WHERE m.name IN (N'adm_adventureworks', N'usr_rrhh', N'usr_produccion', N'usr_ventas', N'usr_respaldos')
ORDER BY
	m.name,
	r.name;
GO


-- 11. Revisión: matriz de permisos por esquema
SELECT
	pr.name AS Rol,
	pe.state_desc AS Estado,
	pe.permission_name AS Permiso,
	s.name AS Esquema
FROM sys.database_permissions AS pe
	INNER JOIN sys.database_principals AS pr
		ON pr.principal_id = pe.grantee_principal_id
	INNER JOIN sys.schemas AS s
		ON s.schema_id = pe.major_id
WHERE pe.class_desc = N'SCHEMA'
	AND pr.name IN (N'rol_rrhh', N'rol_produccion', N'rol_ventas')
ORDER BY
	pr.name,
	pe.state_desc DESC,
	s.name,
	pe.permission_name;
GO


SET NOEXEC OFF;
GO
