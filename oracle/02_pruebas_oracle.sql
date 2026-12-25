-- Pruebas de vista, procedimiento y triggers en Oracle.
-- Ejecutar con "Run Script" después de 01_migracion_oracle.sql.
-- Los cambios se deshacen al final.
SET SERVEROUTPUT ON

SELECT * FROM vista_inventario ORDER BY id_producto FETCH FIRST 5 ROWS ONLY;

DECLARE
    v_cursor  SYS_REFCURSOR;
    v_venta   ventas%ROWTYPE;
    v_total   ventas.total%TYPE;

    PROCEDURE mostrar(p_paso VARCHAR2) IS
    BEGIN
        SELECT total INTO v_total FROM ventas WHERE id_venta = 1;
        DBMS_OUTPUT.PUT_LINE(p_paso || ': ' || v_total);
    END;
BEGIN
    consultar_ventas_cliente(1, v_cursor);
    LOOP
        FETCH v_cursor INTO v_venta;
        EXIT WHEN v_cursor%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE('Venta ' || v_venta.id_venta || ' del '
            || TO_CHAR(v_venta.fecha, 'YYYY-MM-DD HH24:MI') || ', total ' || v_venta.total);
    END LOOP;
    CLOSE v_cursor;

    mostrar('inicial');        -- 2610
    INSERT INTO detalle_venta(id_venta, id_producto, cantidad, precio_unitario) VALUES (1, 5, 2, 25);
    mostrar('tras insert');    -- 2660
    UPDATE detalle_venta SET cantidad = 4 WHERE id_venta = 1 AND id_producto = 5;
    mostrar('tras update');    -- 2710
    DELETE FROM detalle_venta WHERE id_venta = 1 AND id_producto = 5;
    mostrar('tras delete');    -- 2610
    ROLLBACK;
END;
/

-- Objetos migrados. Los tres triggers y el procedimiento deben estar en VALID
SELECT object_type, object_name, status
FROM user_objects
WHERE object_name IN ('CATEGORIAS', 'PROVEEDORES', 'CLIENTES', 'PRODUCTOS', 'VENTAS', 'DETALLE_VENTA',
                      'VISTA_INVENTARIO', 'CONSULTAR_VENTAS_CLIENTE',
                      'TRG_DETALLE_INSERT', 'TRG_DETALLE_UPDATE', 'TRG_DETALLE_DELETE')
ORDER BY object_type, object_name;

-- Claves y unicidad: 6 P (primarias), 5 R (foráneas) y 2 U (únicas)
SELECT constraint_type, COUNT(*) AS cantidad
FROM user_constraints
WHERE table_name IN ('CATEGORIAS', 'PROVEEDORES', 'CLIENTES', 'PRODUCTOS', 'VENTAS', 'DETALLE_VENTA')
  AND constraint_type IN ('P', 'R', 'U')
GROUP BY constraint_type
ORDER BY constraint_type;

-- Restricciones: las 7 operaciones deben ser RECHAZADAS
DECLARE
    PROCEDURE probar(p_prueba VARCHAR2, p_sentencia VARCHAR2) IS
    BEGIN
        SAVEPOINT antes;
        EXECUTE IMMEDIATE p_sentencia;
        ROLLBACK TO antes;
        DBMS_OUTPUT.PUT_LINE('ACEPTADA (ERROR) - ' || p_prueba);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO antes;
            DBMS_OUTPUT.PUT_LINE('RECHAZADA - ' || p_prueba || ': ' || SQLERRM);
    END;
BEGIN
    probar('stock negativo', 'UPDATE productos SET stock = -1 WHERE id_producto = 1');
    probar('estado no permitido', 'UPDATE productos SET estado = ''OTRO'' WHERE id_producto = 1');
    probar('cantidad cero', 'INSERT INTO detalle_venta(id_venta, id_producto, cantidad, precio_unitario) VALUES (1, 1, 0, 10)');
    probar('cedula repetida', 'INSERT INTO clientes(nombre, cedula) VALUES (''Prueba'', ''0000000001'')');
    probar('categoria repetida', 'INSERT INTO categorias(nombre) VALUES (''REDES'')');
    probar('venta con cliente inexistente', 'INSERT INTO ventas(id_cliente) VALUES (999)');
    probar('borrar cliente con ventas', 'DELETE FROM clientes WHERE id_cliente = 1');
END;
/
