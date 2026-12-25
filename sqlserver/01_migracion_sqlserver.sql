/* ============================================================
   inventario_legacy: migración de MariaDB a SQL Server
   Ejecutar completo en SSMS (F5) sobre una instancia sin esta base.

   Para volver a empezar desde cero, ejecutar antes:
     USE master;
     ALTER DATABASE inventario_legacy SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
     DROP DATABASE inventario_legacy;
   ============================================================ */

-- 1. BASE DE DATOS
-- CI_AI = no distingue mayúsculas ni tildes, como utf8mb4_unicode_ci
CREATE DATABASE inventario_legacy COLLATE Latin1_General_100_CI_AI;
GO
USE inventario_legacy;
GO
-- Requeridos por la columna calculada PERSISTED y el índice filtrado
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 2. TABLAS
CREATE TABLE dbo.categorias(
    id_categoria INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_categorias PRIMARY KEY,
    nombre       NVARCHAR(100) NOT NULL CONSTRAINT uq_categorias_nombre UNIQUE,
    descripcion  NVARCHAR(MAX) NULL
);
GO
CREATE TABLE dbo.proveedores(
    id_proveedor INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_proveedores PRIMARY KEY,
    nombre       NVARCHAR(150) NOT NULL,
    telefono     NVARCHAR(20)  NULL,
    correo       NVARCHAR(100) NULL
);
GO
CREATE TABLE dbo.clientes(
    id_cliente INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_clientes PRIMARY KEY,
    nombre     NVARCHAR(150) NOT NULL,
    cedula     NVARCHAR(10)  NULL,
    correo     NVARCHAR(100) NULL,
    activo     TINYINT NOT NULL CONSTRAINT df_clientes_activo DEFAULT 1
);
GO
-- MariaDB admite varios NULL en un UNIQUE y SQL Server solo uno:
-- el índice filtrado conserva el comportamiento original.
CREATE UNIQUE INDEX uq_clientes_cedula ON dbo.clientes(cedula) WHERE cedula IS NOT NULL;
GO
CREATE TABLE dbo.productos(
    id_producto    INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_productos PRIMARY KEY,
    id_categoria   INT NOT NULL,
    id_proveedor   INT NOT NULL,
    nombre         NVARCHAR(150) NOT NULL,
    precio         DECIMAL(10,2) NOT NULL CONSTRAINT ck_productos_precio CHECK (precio >= 0),
    stock          INT NOT NULL CONSTRAINT df_productos_stock DEFAULT 0
                   CONSTRAINT ck_productos_stock CHECK (stock >= 0),
    estado         NVARCHAR(10) NOT NULL CONSTRAINT df_productos_estado DEFAULT N'ACTIVO'
                   CONSTRAINT ck_productos_estado CHECK (estado IN (N'ACTIVO', N'INACTIVO')),
    fecha_registro DATETIME2(0) NULL CONSTRAINT df_productos_fecha DEFAULT SYSDATETIME(),
    CONSTRAINT fk_productos_categorias  FOREIGN KEY (id_categoria) REFERENCES dbo.categorias(id_categoria),
    CONSTRAINT fk_productos_proveedores FOREIGN KEY (id_proveedor) REFERENCES dbo.proveedores(id_proveedor)
);
GO
CREATE TABLE dbo.ventas(
    id_venta   INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ventas PRIMARY KEY,
    id_cliente INT NOT NULL,
    fecha      DATETIME2(0) NULL CONSTRAINT df_ventas_fecha DEFAULT SYSDATETIME(),
    total      DECIMAL(12,2) NOT NULL CONSTRAINT df_ventas_total DEFAULT 0,
    CONSTRAINT fk_ventas_clientes FOREIGN KEY (id_cliente) REFERENCES dbo.clientes(id_cliente)
);
GO
CREATE TABLE dbo.detalle_venta(
    id_detalle      INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_detalle_venta PRIMARY KEY,
    id_venta        INT NOT NULL,
    id_producto     INT NOT NULL,
    cantidad        INT NOT NULL CONSTRAINT ck_detalle_cantidad CHECK (cantidad > 0),
    precio_unitario DECIMAL(10,2) NOT NULL CONSTRAINT ck_detalle_precio CHECK (precio_unitario >= 0),
    subtotal        AS CAST(cantidad * precio_unitario AS DECIMAL(12,2)) PERSISTED,
    CONSTRAINT fk_detalle_ventas    FOREIGN KEY (id_venta)    REFERENCES dbo.ventas(id_venta),
    CONSTRAINT fk_detalle_productos FOREIGN KEY (id_producto) REFERENCES dbo.productos(id_producto)
);
GO

-- 3. ÍNDICES
CREATE INDEX idx_producto_nombre ON dbo.productos(nombre);
CREATE INDEX idx_venta_fecha     ON dbo.ventas(fecha);
-- InnoDB indexa las claves foráneas automáticamente; SQL Server no.
CREATE INDEX idx_productos_categoria ON dbo.productos(id_categoria);
CREATE INDEX idx_productos_proveedor ON dbo.productos(id_proveedor);
CREATE INDEX idx_ventas_cliente      ON dbo.ventas(id_cliente);
CREATE INDEX idx_detalle_venta       ON dbo.detalle_venta(id_venta);
CREATE INDEX idx_detalle_producto    ON dbo.detalle_venta(id_producto);
GO

-- 4. DATOS (los triggers se crean después, igual que en el original)
INSERT INTO dbo.categorias(nombre, descripcion) VALUES
(N'Computación', N'Equipos'),
(N'Periféricos', N'Accesorios'),
(N'Redes', N'Conectividad'),
(N'Almacenamiento', N'Discos'),
(N'Oficina', N'Suministros');
GO

INSERT INTO dbo.proveedores(nombre, telefono, correo) VALUES
(N'Proveedor Andino', N'0990000001', N'p1@example.com'),
(N'Tecnología Costa', N'0990000002', N'p2@example.com'),
(N'Red Digital', N'0990000003', N'p3@example.com'),
(N'Discos Ecuador', N'0990000004', N'p4@example.com'),
(N'Oficina Central', N'0990000005', NULL);
GO

INSERT INTO dbo.clientes(nombre, cedula, correo, activo) VALUES
(N'Cliente 01', N'0000000001', N'cliente1@example.com', 1),
(N'Cliente 02', N'0000000002', N'cliente2@example.com', 1),
(N'Cliente 03', N'0000000003', N'cliente3@example.com', 1),
(N'Cliente 04', N'0000000004', N'cliente4@example.com', 1),
(N'Cliente 05', N'0000000005', N'cliente5@example.com', 1),
(N'Cliente 06', N'0000000006', N'cliente6@example.com', 1),
(N'Cliente 07', N'0000000007', N'cliente7@example.com', 1),
(N'Cliente 08', N'0000000008', N'cliente8@example.com', 1),
(N'Cliente 09', N'0000000009', N'cliente9@example.com', 1),
(N'Cliente 10', N'0000000010', N'cliente10@example.com', 0);
GO

INSERT INTO dbo.productos(id_categoria, id_proveedor, nombre, precio, stock, estado) VALUES
(1, 1, N'Laptop', 650, 30, N'ACTIVO'),
(1, 1, N'Monitor', 150, 31, N'ACTIVO'),
(1, 1, N'Mini PC', 350, 32, N'ACTIVO'),
(1, 1, N'Tablet', 220, 33, N'ACTIVO'),
(2, 2, N'Teclado', 25, 34, N'ACTIVO'),
(2, 2, N'Ratón', 15, 35, N'ACTIVO'),
(2, 2, N'Cámara web', 40, 36, N'ACTIVO'),
(2, 2, N'Audífonos', 35, 37, N'ACTIVO'),
(3, 3, N'Router', 60, 38, N'ACTIVO'),
(3, 3, N'Switch', 45, 39, N'ACTIVO'),
(3, 3, N'Cable de red', 5, 40, N'ACTIVO'),
(3, 3, N'Adaptador WiFi', 20, 41, N'ACTIVO'),
(4, 4, N'SSD 500 GB', 55, 42, N'ACTIVO'),
(4, 4, N'SSD 1 TB', 90, 43, N'ACTIVO'),
(4, 4, N'Disco externo', 75, 44, N'ACTIVO'),
(4, 4, N'Memoria USB', 12, 45, N'ACTIVO'),
(5, 5, N'Papel A4', 6, 46, N'ACTIVO'),
(5, 5, N'Grapadora', 8, 47, N'ACTIVO'),
(5, 5, N'Calculadora', 18, 48, N'ACTIVO'),
(5, 5, N'Carpeta', 3, 49, N'INACTIVO');
GO

INSERT INTO dbo.ventas(id_cliente, fecha) VALUES
(1, '2026-12-01T10:00:00'),
(2, '2026-12-02T10:00:00'),
(3, '2026-12-03T10:00:00'),
(4, '2026-12-04T10:00:00'),
(5, '2026-12-05T10:00:00'),
(6, '2026-12-06T10:00:00'),
(7, '2026-12-07T10:00:00'),
(8, '2026-12-08T10:00:00'),
(9, '2026-12-09T10:00:00'),
(10, '2026-12-10T10:00:00');
GO

INSERT INTO dbo.detalle_venta(id_venta, id_producto, cantidad, precio_unitario) VALUES
(1, 1, 1, 650),
(2, 2, 2, 150),
(3, 3, 3, 350),
(4, 4, 1, 220),
(5, 5, 2, 25),
(6, 6, 3, 15),
(7, 7, 1, 40),
(8, 8, 2, 35),
(9, 9, 3, 60),
(10, 10, 1, 45),
(1, 11, 2, 5),
(2, 12, 3, 20),
(3, 13, 1, 55),
(4, 14, 2, 90),
(5, 15, 3, 75),
(6, 16, 1, 12),
(7, 17, 2, 6),
(8, 18, 3, 8),
(9, 19, 1, 18),
(10, 20, 2, 3),
(1, 1, 3, 650),
(2, 2, 1, 150),
(3, 3, 2, 350),
(4, 4, 3, 220),
(5, 5, 1, 25);
GO

UPDATE v
SET total = (SELECT COALESCE(SUM(d.subtotal), 0) FROM dbo.detalle_venta d WHERE d.id_venta = v.id_venta)
FROM dbo.ventas v;
GO

-- 5. VISTA
CREATE VIEW dbo.vista_inventario AS
SELECT p.id_producto, p.nombre, c.nombre AS categoria, p.stock, p.precio, p.stock * p.precio AS valor
FROM dbo.productos p
JOIN dbo.categorias c ON p.id_categoria = c.id_categoria;
GO

-- 6. PROCEDIMIENTO
CREATE PROCEDURE dbo.consultar_ventas_cliente @p_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_venta, id_cliente, fecha, total
    FROM dbo.ventas
    WHERE id_cliente = @p_cliente
    ORDER BY fecha;
END;
GO

-- 7. TRIGGERS
-- SQL Server no tiene FOR EACH ROW: el trigger se dispara una vez por
-- sentencia y las filas llegan juntas en las tablas inserted y deleted.
CREATE TRIGGER dbo.trg_detalle_insert ON dbo.detalle_venta AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    UPDATE v SET total = v.total + i.suma
    FROM dbo.ventas v
    JOIN (SELECT id_venta, SUM(subtotal) AS suma FROM inserted GROUP BY id_venta) i
      ON i.id_venta = v.id_venta;
END;
GO
CREATE TRIGGER dbo.trg_detalle_delete ON dbo.detalle_venta AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE v SET total = v.total - d.suma
    FROM dbo.ventas v
    JOIN (SELECT id_venta, SUM(subtotal) AS suma FROM deleted GROUP BY id_venta) d
      ON d.id_venta = v.id_venta;
END;
GO
CREATE TRIGGER dbo.trg_detalle_update ON dbo.detalle_venta AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE v SET total = v.total - d.suma
    FROM dbo.ventas v
    JOIN (SELECT id_venta, SUM(subtotal) AS suma FROM deleted GROUP BY id_venta) d
      ON d.id_venta = v.id_venta;
    UPDATE v SET total = v.total + i.suma
    FROM dbo.ventas v
    JOIN (SELECT id_venta, SUM(subtotal) AS suma FROM inserted GROUP BY id_venta) i
      ON i.id_venta = v.id_venta;
END;
GO

-- 8. COMPROBACIÓN
SELECT 'categorias' AS tabla, COUNT(*) AS registros FROM dbo.categorias
UNION ALL SELECT 'proveedores',   COUNT(*) FROM dbo.proveedores
UNION ALL SELECT 'clientes',      COUNT(*) FROM dbo.clientes
UNION ALL SELECT 'productos',     COUNT(*) FROM dbo.productos
UNION ALL SELECT 'ventas',        COUNT(*) FROM dbo.ventas
UNION ALL SELECT 'detalle_venta', COUNT(*) FROM dbo.detalle_venta;
SELECT SUM(total) AS total_ventas FROM dbo.ventas;
SELECT SUM(stock * precio) AS valor_inventario FROM dbo.productos;
GO
