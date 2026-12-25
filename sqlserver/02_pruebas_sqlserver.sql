/* Pruebas de vista, procedimiento y triggers en SQL Server.
   Ejecutar después de 01_migracion_sqlserver.sql. Los cambios se deshacen al final. */
USE inventario_legacy;
GO
SET QUOTED_IDENTIFIER ON;
GO
SELECT TOP (5) * FROM dbo.vista_inventario ORDER BY id_producto;
EXEC dbo.consultar_ventas_cliente @p_cliente = 1;

BEGIN TRANSACTION;
SELECT 'inicial' AS paso, total FROM dbo.ventas WHERE id_venta = 1;                 -- 2610.00

INSERT INTO dbo.detalle_venta(id_venta, id_producto, cantidad, precio_unitario) VALUES (1, 5, 2, 25);
SELECT 'tras insert' AS paso, total FROM dbo.ventas WHERE id_venta = 1;             -- 2660.00

UPDATE dbo.detalle_venta SET cantidad = 4 WHERE id_venta = 1 AND id_producto = 5;
SELECT 'tras update' AS paso, total FROM dbo.ventas WHERE id_venta = 1;             -- 2710.00

DELETE FROM dbo.detalle_venta WHERE id_venta = 1 AND id_producto = 5;
SELECT 'tras delete' AS paso, total FROM dbo.ventas WHERE id_venta = 1;             -- 2610.00
ROLLBACK TRANSACTION;
GO

-- Objetos migrados: 6 tablas, 6 PK, 5 FK, 5 CHECK, 1 UNIQUE, 1 vista, 1 procedimiento y 3 triggers
-- (la unicidad de cedula es un índice filtrado y se cuenta aparte)
SELECT type_desc AS tipo, COUNT(*) AS cantidad
FROM sys.objects
WHERE is_ms_shipped = 0
  AND type IN ('U', 'PK', 'F', 'C', 'UQ', 'V', 'P', 'TR')
  AND name NOT LIKE '%diagram%'
  AND ISNULL(OBJECT_NAME(NULLIF(parent_object_id, 0)), '') <> 'sysdiagrams'
GROUP BY type_desc
ORDER BY type_desc;
SELECT name AS indice_filtrado, filter_definition FROM sys.indexes WHERE has_filter = 1;
GO

-- Restricciones: las 7 operaciones deben ser RECHAZADAS
SET NOCOUNT ON;
DECLARE @r TABLE(prueba NVARCHAR(50), resultado NVARCHAR(12), mensaje NVARCHAR(4000));
DECLARE @casos TABLE(prueba NVARCHAR(50), sentencia NVARCHAR(400));
INSERT INTO @casos VALUES
(N'stock negativo', N'UPDATE productos SET stock = -1 WHERE id_producto = 1'),
(N'estado no permitido', N'UPDATE productos SET estado = ''OTRO'' WHERE id_producto = 1'),
(N'cantidad cero', N'INSERT INTO detalle_venta(id_venta, id_producto, cantidad, precio_unitario) VALUES (1, 1, 0, 10)'),
(N'cedula repetida', N'INSERT INTO clientes(nombre, cedula) VALUES (''Prueba'', ''0000000001'')'),
(N'categoria repetida', N'INSERT INTO categorias(nombre) VALUES (''REDES'')'),
(N'venta con cliente inexistente', N'INSERT INTO ventas(id_cliente) VALUES (999)'),
(N'borrar cliente con ventas', N'DELETE FROM clientes WHERE id_cliente = 1');
DECLARE @p NVARCHAR(50), @s NVARCHAR(400);
WHILE EXISTS (SELECT 1 FROM @casos)
BEGIN
    SELECT TOP (1) @p = prueba, @s = sentencia FROM @casos;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_executesql @s;
        ROLLBACK TRANSACTION;
        INSERT INTO @r VALUES (@p, N'ACEPTADA', N'ERROR: debía rechazarse');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO @r VALUES (@p, N'RECHAZADA', ERROR_MESSAGE());
    END CATCH;
    DELETE FROM @casos WHERE prueba = @p;
END;
SELECT prueba, resultado, mensaje FROM @r;
GO
