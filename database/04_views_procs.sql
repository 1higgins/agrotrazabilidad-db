-- =====================================================================
-- BLOQUE 2.5: PROCEDIMIENTOS ALMACENADOS (11 PROCEDIMIENTOS)
-- Compatibles con el esquema normalizado de 21 tablas y 05_functions_2.sql
-- =====================================================================

USE agrotrazabilidad_db;

DELIMITER $$

-- 1. Registro de Productor con validacion de asociacion y banco (RN-01)
DROP PROCEDURE IF EXISTS sp_registrar_productor $$
CREATE PROCEDURE sp_registrar_productor(
    IN p_dni_ruc VARCHAR(11),
    IN p_nombre_razon_social VARCHAR(150),
    IN p_numero_telefono CHAR(9),
    IN p_tipo_asociacion_id INT,
    IN p_banco_id INT,
    IN p_numero_cuenta VARCHAR(30)
)
BEGIN
    IF EXISTS (SELECT 1 FROM PRODUCTOR WHERE dniRuc = p_dni_ruc) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El DNI o RUC del productor ya se encuentra registrado (RN-01).';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM TIPO_ASOCIACION WHERE asociacionID = p_tipo_asociacion_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El tipo de asociacion especificado no es valido.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM BANCO WHERE bancoID = p_banco_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La entidad bancaria especificada no existe en el catalogo BANCO.';
    END IF;

    INSERT INTO PRODUCTOR (
        dniRuc, nombreRazonSocial, numeroTelefono,
        tipoAsociacionID, bancoID, numeroCuenta
    )
    VALUES (
        p_dni_ruc, p_nombre_razon_social, p_numero_telefono,
        p_tipo_asociacion_id, p_banco_id, p_numero_cuenta
    );
END $$

-- 2. Registro de Parcela Georreferenciada con UBIGEO y POLYGON SRID 4326 (RN-02, RN-03)
DROP PROCEDURE IF EXISTS sp_registrar_parcela $$
CREATE PROCEDURE sp_registrar_parcela(
    IN p_codigo_catastral VARCHAR(50),
    IN p_dni_ruc_productor VARCHAR(11),
    IN p_codigo_ubigeo CHAR(6),
    IN p_sector_agricola VARCHAR(80),
    IN p_area_total DECIMAL(10,2),
    IN p_wkt_poligono TEXT
)
BEGIN
    IF p_area_total <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El area total de la parcela debe ser mayor a cero (RN-03).';
    END IF;

    IF EXISTS (SELECT 1 FROM PARCELA WHERE codigoCatastralSunarp = p_codigo_catastral) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El codigo catastral SUNARP ya se encuentra registrado (RN-03).';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM PRODUCTOR WHERE dniRuc = p_dni_ruc_productor) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El productor titular no existe en el padron (RN-02).';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM UBIGEO WHERE codigoUbigeo = p_codigo_ubigeo) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El codigo UBIGEO INEI no existe en el catalogo UBIGEO.';
    END IF;

    INSERT INTO PARCELA (
        codigoCatastralSunarp, dniRucProductor, codigoUbigeo,
        sectorAgricola, areaTotalHectareas, coordenadaPoligonal
    )
    VALUES (
        p_codigo_catastral, p_dni_ruc_productor, p_codigo_ubigeo,
        p_sector_agricola, p_area_total,
        ST_GeomFromText(p_wkt_poligono, 4326, 'axis-order=long-lat')
    );
END $$

-- 3. Registro de Lote de Cultivo (RN-04)
DROP PROCEDURE IF EXISTS sp_registrar_lote $$
CREATE PROCEDURE sp_registrar_lote(
    IN p_parcela_id INT,
    IN p_nombre_cultivo VARCHAR(50),
    IN p_fecha_siembra DATE,
    IN p_rendimiento_estimado DECIMAL(10,2),
    IN p_edad_plantas INT
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM PARCELA WHERE parcelaID = p_parcela_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La parcela especificada no existe en el registro (RN-04).';
    END IF;

    INSERT INTO LOTE (parcelaID, nombreCultivo, fechaSiembra, rendimientoEstimado, edadPlantas)
    VALUES (p_parcela_id, p_nombre_cultivo, p_fecha_siembra, p_rendimiento_estimado, p_edad_plantas);
END $$

-- 4. Emision de Acta de Inspeccion Pre-Cosecha (RN-05, RN-07, RN-08, RN-09)
-- CORREGIDO: usa fnLoteHabilitadoFecha() de 05_functions_2.sql
DROP PROCEDURE IF EXISTS sp_emitir_acta $$
CREATE PROCEDURE sp_emitir_acta(
    IN p_inspector_id VARCHAR(15),
    IN p_codigo_lote INT,
    IN p_fecha_inspeccion DATE,
    IN p_fecha_cosecha_planificada DATE,
    IN p_observaciones TEXT
)
BEGIN
    DECLARE v_estado_habilitado TINYINT(1) DEFAULT 0;

    IF NOT EXISTS (SELECT 1 FROM LOTE WHERE codigoLote = p_codigo_lote) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El lote especificado no existe.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM INSPECTOR WHERE inspectorID = p_inspector_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El inspector especificado no esta autorizado (RN-08).';
    END IF;

    SET v_estado_habilitado = fnLoteHabilitadoFecha(p_codigo_lote, p_fecha_cosecha_planificada);

    IF v_estado_habilitado = 0 AND (p_observaciones IS NULL OR TRIM(p_observaciones) = '') THEN
        SET p_observaciones = 'NO HABILITADO: certificacion vencida/suspendida o periodo de carencia activo.';
    END IF;

    INSERT INTO ACTA_INSPECCION (
        inspectorID, codigoLote, fechaInspeccion,
        fechaCosechaPlanificada, estadoHabilitadoCosecha, observaciones
    )
    VALUES (
        p_inspector_id, p_codigo_lote, p_fecha_inspeccion,
        p_fecha_cosecha_planificada, v_estado_habilitado, p_observaciones
    );
END $$

-- 5. Registro de Ticket de Acopio (RN-09, RN-10, RN-11)
DROP PROCEDURE IF EXISTS sp_registrar_ticket $$
CREATE PROCEDURE sp_registrar_ticket(
    IN p_codigo_lote INT,
    IN p_transportista_id VARCHAR(20),
    IN p_cantidad_jabas INT,
    IN p_peso_bruto DECIMAL(10,2),
    IN p_tara DECIMAL(10,2)
)
BEGIN
    DECLARE v_habilitado TINYINT(1) DEFAULT NULL;

    SELECT estadoHabilitadoCosecha
    INTO v_habilitado
    FROM ACTA_INSPECCION
    WHERE codigoLote = p_codigo_lote
    ORDER BY fechaInspeccion DESC, codigoActa DESC
    LIMIT 1;

    IF v_habilitado IS NULL OR v_habilitado = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El lote no cuenta con un acta habilitada para cosecha (RN-09).';
    END IF;

    IF p_cantidad_jabas <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La cantidad de jabas debe ser mayor a cero (RN-10).';
    END IF;

    IF p_peso_bruto <= p_tara THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El peso bruto debe ser mayor que la tara (RN-11).';
    END IF;

    INSERT INTO TICKET_ACOPIO (
        codigoLote, transportistaID, fechaHoraRecepcion,
        cantidadJabas, pesoBruto, tara
    )
    VALUES (
        p_codigo_lote, p_transportista_id, NOW(),
        p_cantidad_jabas, p_peso_bruto, p_tara
    );
END $$

-- 6. Liquidacion de Ticket de Acopio (RN-11, RN-13, RN-14)
-- CORREGIDO: usa fnPesoNetoPagable() de 05_functions_2.sql
DROP PROCEDURE IF EXISTS sp_liquidar_ticket $$
CREATE PROCEDURE sp_liquidar_ticket(
    IN p_ticket_acopio_id INT,
    IN p_tipo_mercado VARCHAR(30),
    IN p_tarifa_por_kilo DECIMAL(10,2)
)
BEGIN
    DECLARE v_peso_neto DECIMAL(10,2);
    DECLARE v_monto_total DECIMAL(12,2);
    DECLARE v_estado_pendiente_id INT;

    IF EXISTS (SELECT 1 FROM LIQUIDACION WHERE ticketAcopioID = p_ticket_acopio_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El ticket de acopio ya cuenta con una liquidacion registrada.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM CONTROL_CALIDAD WHERE ticketAcopioID = p_ticket_acopio_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El ticket debe pasar por Control de Calidad antes de liquidarse (RN-12).';
    END IF;

    IF p_tipo_mercado NOT IN ('Exportacion', 'Mercado Nacional') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: Tipo de mercado invalido. Use Exportacion o Mercado Nacional (RN-14).';
    END IF;

    IF p_tarifa_por_kilo <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La tarifa por kilogramo debe ser mayor a cero (RN-14).';
    END IF;

    SELECT id INTO v_estado_pendiente_id
    FROM ESTADO_LIQUIDACION
    WHERE codigo = 'PEND'
    LIMIT 1;

    SET v_peso_neto = fnPesoNetoPagable(p_ticket_acopio_id);

    IF v_peso_neto IS NULL OR v_peso_neto <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: No se pudo calcular un peso neto pagable valido para el ticket (RN-13).';
    END IF;

    SET v_monto_total = ROUND(v_peso_neto * p_tarifa_por_kilo, 2);

    INSERT INTO LIQUIDACION (
        ticketAcopioID, estadoLiquidacionID, pesoNetoPagable,
        tipoMercado, montoTotalPagar, tarifaPorKilo
    )
    VALUES (
        p_ticket_acopio_id, v_estado_pendiente_id, v_peso_neto,
        p_tipo_mercado, v_monto_total, p_tarifa_por_kilo
    );
END $$

-- 7. Autorizacion de Pago de Liquidacion (inmutabilidad post-pago)
DROP PROCEDURE IF EXISTS sp_pagar_liquidacion $$
CREATE PROCEDURE sp_pagar_liquidacion(
    IN p_codigo_liquidacion INT
)
BEGIN
    DECLARE v_estado_pagado_id INT;
    DECLARE v_estado_actual_id INT;

    SELECT id INTO v_estado_pagado_id
    FROM ESTADO_LIQUIDACION
    WHERE codigo = 'PAGA'
    LIMIT 1;

    SELECT MAX(estadoLiquidacionID)
    INTO v_estado_actual_id
    FROM LIQUIDACION
    WHERE codigoLiquidacion = p_codigo_liquidacion;

    IF v_estado_actual_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La liquidacion especificada no existe.';
    END IF;

    IF v_estado_actual_id = v_estado_pagado_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La liquidacion ya se encuentra pagada y es inmutable.';
    END IF;

    UPDATE LIQUIDACION
    SET estadoLiquidacionID = v_estado_pagado_id
    WHERE codigoLiquidacion = p_codigo_liquidacion;
END $$

-- 8. Armado de Pallet con Trazabilidad GS1/QR (RN-15)
-- CORREGIDO: usa fnPesoNetoPagable() de 05_functions_2.sql
DROP PROCEDURE IF EXISTS sp_armar_pallet $$
CREATE PROCEDURE sp_armar_pallet(
    IN p_codigo_trazabilidad VARCHAR(100),
    IN p_ticket_acopio_id INT,
    IN p_cantidad_fruta DECIMAL(10,2)
)
BEGIN
    DECLARE v_pallet_id INT DEFAULT NULL;
    DECLARE v_mercado VARCHAR(30) DEFAULT NULL;
    DECLARE v_neto_ticket DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_asignado_actual DECIMAL(10,2) DEFAULT 0.00;

    IF p_cantidad_fruta <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La cantidad de fruta asignada debe ser mayor a cero.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM TICKET_ACOPIO WHERE codigoTicket = p_ticket_acopio_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El ticket de acopio indicado no existe.';
    END IF;

    SELECT MAX(tipoMercado) INTO v_mercado
    FROM LIQUIDACION
    WHERE ticketAcopioID = p_ticket_acopio_id;

    IF v_mercado = 'Mercado Nacional' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: Solo fruta destinada a Exportacion puede empacarse en pallets (RN-15).';
    END IF;

    SET v_neto_ticket = fnPesoNetoPagable(p_ticket_acopio_id);

    SELECT COALESCE(SUM(cantidadFrutaAsignada), 0.00)
    INTO v_asignado_actual
    FROM PALLET_TICKET
    WHERE ticketAcopioID = p_ticket_acopio_id;

    IF (v_asignado_actual + p_cantidad_fruta) > v_neto_ticket THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La fruta asignada excede el peso neto disponible del ticket (RN-15).';
    END IF;

    SELECT MAX(palletID) INTO v_pallet_id
    FROM PALLET
    WHERE codigoTrazabilidad = p_codigo_trazabilidad;

    IF v_pallet_id IS NULL THEN
        INSERT INTO PALLET (codigoTrazabilidad, fechaEmpaque, pesoTotalKg)
        VALUES (p_codigo_trazabilidad, NOW(), p_cantidad_fruta);
        SET v_pallet_id = LAST_INSERT_ID();
    ELSE
        UPDATE PALLET
        SET pesoTotalKg = pesoTotalKg + p_cantidad_fruta
        WHERE palletID = v_pallet_id;
    END IF;

    INSERT INTO PALLET_TICKET (palletID, ticketAcopioID, cantidadFrutaAsignada)
    VALUES (v_pallet_id, p_ticket_acopio_id, p_cantidad_fruta);
END $$

-- 9. Registro de Cajas en Pallet (RN-15)
DROP PROCEDURE IF EXISTS sp_registrar_cajas $$
CREATE PROCEDURE sp_registrar_cajas(
    IN p_pallet_id INT,
    IN p_peso_cajas DECIMAL(10,2)
)
BEGIN
    IF p_peso_cajas <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El peso de cajas a incorporar debe ser mayor a cero.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM PALLET WHERE palletID = p_pallet_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El pallet especificado no existe.';
    END IF;

    UPDATE PALLET
    SET pesoTotalKg = pesoTotalKg + p_peso_cajas
    WHERE palletID = p_pallet_id;
END $$

-- 10. Consolidacion de Pallet en Contenedor Reefer (RN-16)
DROP PROCEDURE IF EXISTS sp_cargar_pallet $$
CREATE PROCEDURE sp_cargar_pallet(
    IN p_contenedor_id INT,
    IN p_pallet_id INT,
    IN p_posicion_estiba VARCHAR(50)
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM CONTENEDOR WHERE contenedorID = p_contenedor_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El contenedor especificado no existe.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM PALLET WHERE palletID = p_pallet_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El pallet especificado no existe.';
    END IF;

    IF EXISTS (SELECT 1 FROM CONTENEDOR_PALLET WHERE palletID = p_pallet_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El pallet ya se encuentra consolidado en un contenedor (RN-16).';
    END IF;

    INSERT INTO CONTENEDOR_PALLET (contenedorID, palletID, posicionEstiba, fechaConsolidacion)
    VALUES (p_contenedor_id, p_pallet_id, p_posicion_estiba, NOW());
END $$

-- 11. Confirmacion de Embarque de Contenedor (RN-16, RN-17)
DROP PROCEDURE IF EXISTS sp_embarcar_contenedor $$
CREATE PROCEDURE sp_embarcar_contenedor(
    IN p_contenedor_id INT
)
BEGIN
    DECLARE v_total_pallets INT DEFAULT 0;

    IF NOT EXISTS (SELECT 1 FROM CONTENEDOR WHERE contenedorID = p_contenedor_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El contenedor especificado no existe.';
    END IF;

    SELECT COUNT(*) INTO v_total_pallets
    FROM CONTENEDOR_PALLET
    WHERE contenedorID = p_contenedor_id;

    IF v_total_pallets = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: No se puede embarcar un contenedor sin pallets consolidados (RN-16).';
    END IF;

    UPDATE CONTENEDOR
    SET fechaEmbarque = CURDATE()
    WHERE contenedorID = p_contenedor_id;
END $$

DELIMITER ;


-- =====================================================================
-- BLOQUE 2.6: VISTAS OPERATIVAS Y DE AUDITORIA (4 VISTAS)
-- Integradas con las funciones de 05_functions_2.sql
-- =====================================================================

USE agrotrazabilidad_db;

-- 1. Estado sanitario, catastral y ultima inspeccion de cada lote
-- INTEGRADO: usa fnLoteHabilitadoFecha() para evaluar habilitacion actual en tiempo real
CREATE OR REPLACE VIEW v_estado_lotes AS
SELECT
    l.codigoLote,
    l.nombreCultivo,
    l.fechaSiembra,
    l.rendimientoEstimado,
    l.edadPlantas,
    p.parcelaID,
    p.codigoCatastralSunarp,
    u.codigoUbigeo,
    u.departamento,
    u.provincia,
    u.distrito,
    p.sectorAgricola,
    p.areaTotalHectareas,
    ST_AsText(p.coordenadaPoligonal, 'axis-order=long-lat') AS wktPoligono,
    prod.dniRuc,
    prod.nombreRazonSocial AS productor,
    ta.nombreAsociacion AS tipoAsociacion,
    fnLoteHabilitadoFecha(l.codigoLote, CURDATE()) AS habilitadoParaCosechaHoy,
    (
        SELECT ai.estadoHabilitadoCosecha
        FROM ACTA_INSPECCION ai
        WHERE ai.codigoLote = l.codigoLote
        ORDER BY ai.fechaInspeccion DESC, ai.codigoActa DESC
        LIMIT 1
    ) AS ultimoEstadoActaInspeccion,
    (
        SELECT ai.fechaInspeccion
        FROM ACTA_INSPECCION ai
        WHERE ai.codigoLote = l.codigoLote
        ORDER BY ai.fechaInspeccion DESC, ai.codigoActa DESC
        LIMIT 1
    ) AS ultimaFechaInspeccion,
    (
        SELECT MAX(t.fechaLiberacionCosecha)
        FROM TRATAMIENTO t
        WHERE t.codigoLote = l.codigoLote
    ) AS maximaFechaLiberacionCarencia
FROM LOTE l
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN UBIGEO u ON p.codigoUbigeo = u.codigoUbigeo
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
JOIN TIPO_ASOCIACION ta ON prod.tipoAsociacionID = ta.asociacionID;

-- 2. Trazabilidad completa bidireccional: Contenedor <-> Pallet <-> Ticket <-> Lote <-> Parcela <-> Productor
-- INTEGRADO: usa fnPorcentajeDescarteTicket() y fnPesoNetoPagable()
CREATE OR REPLACE VIEW v_trazabilidad_completa AS
SELECT
    pal.palletID,
    pal.codigoTrazabilidad,
    pal.fechaEmpaque,
    pal.pesoTotalKg AS pesoPalletKg,
    c.contenedorID,
    c.naviera,
    c.puertoSalida,
    c.puertoDestino,
    c.fechaEmbarque,
    c.temperaturaReefer,
    cp.posicionEstiba,
    pt.cantidadFrutaAsignada,
    t.codigoTicket,
    t.fechaHoraRecepcion,
    t.pesoBruto,
    t.tara,
    cal.descripcionCalibre AS calibrePromedio,
    fnPorcentajeDescarteTicket(t.codigoTicket) AS porcentajeDescarteTotal,
    COALESCE(liq.pesoNetoPagable, fnPesoNetoPagable(t.codigoTicket)) AS pesoNetoPagable,
    liq.tipoMercado,
    liq.montoTotalPagar,
    el.nombre AS estadoLiquidacion,
    l.codigoLote,
    l.nombreCultivo,
    p.parcelaID,
    p.codigoCatastralSunarp,
    u.codigoUbigeo,
    u.distrito,
    p.sectorAgricola,
    p.areaTotalHectareas,
    ST_AsText(p.coordenadaPoligonal, 'axis-order=long-lat') AS wktPoligono,
    prod.dniRuc,
    prod.nombreRazonSocial AS productor,
    ta.nombreAsociacion AS tipoAsociacion
FROM PALLET pal
LEFT JOIN CONTENEDOR_PALLET cp ON pal.palletID = cp.palletID
LEFT JOIN CONTENEDOR c ON cp.contenedorID = c.contenedorID
LEFT JOIN PALLET_TICKET pt ON pal.palletID = pt.palletID
LEFT JOIN TICKET_ACOPIO t ON pt.ticketAcopioID = t.codigoTicket
LEFT JOIN CONTROL_CALIDAD cc ON t.codigoTicket = cc.ticketAcopioID
LEFT JOIN CALIBRE cal ON cc.calibreID = cal.calibreID
LEFT JOIN LIQUIDACION liq ON t.codigoTicket = liq.ticketAcopioID
LEFT JOIN ESTADO_LIQUIDACION el ON liq.estadoLiquidacionID = el.id
LEFT JOIN LOTE l ON t.codigoLote = l.codigoLote
LEFT JOIN PARCELA p ON l.parcelaID = p.parcelaID
LEFT JOIN UBIGEO u ON p.codigoUbigeo = u.codigoUbigeo
LEFT JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
LEFT JOIN TIPO_ASOCIACION ta ON prod.tipoAsociacionID = ta.asociacionID;

-- 3. Auditoria de certificaciones vencidas o proximas a vencer en 30 dias
CREATE OR REPLACE VIEW v_alertas_certificaciones AS
SELECT
    prod.dniRuc,
    prod.nombreRazonSocial AS productor,
    p.codigoCatastralSunarp,
    u.distrito,
    p.sectorAgricola,
    c.nombreCertificacion,
    cp.fechaEmision,
    cp.fechaVencimiento,
    cp.estadoVigencia AS estadoRegistrado,
    CASE
        WHEN cp.fechaVencimiento < CURDATE() THEN 'VENCIDA'
        WHEN cp.fechaVencimiento BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY)
            THEN 'PROXIMO A VENCER'
        ELSE 'VIGENTE'
    END AS estadoAlertaCertificacion
FROM CERTIFICACION_PARCELA cp
JOIN PARCELA p ON cp.parcelaID = p.parcelaID
JOIN UBIGEO u ON p.codigoUbigeo = u.codigoUbigeo
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
JOIN CERTIFICACION c ON cp.certificacionID = c.certificacionID;

-- 4. Deteccion de pallets con mezcla de mas de un lote o mas de un productor
CREATE OR REPLACE VIEW v_pallets_mezcla_origen AS
SELECT
    pal.palletID,
    pal.codigoTrazabilidad,
    pal.fechaEmpaque,
    pal.pesoTotalKg,
    COUNT(DISTINCT pt.ticketAcopioID) AS cantidadTickets,
    COUNT(DISTINCT l.codigoLote) AS cantidadLotes,
    COUNT(DISTINCT prod.dniRuc) AS cantidadProductores,
    GROUP_CONCAT(DISTINCT prod.nombreRazonSocial
        ORDER BY prod.nombreRazonSocial SEPARATOR ' | ') AS productoresInvolucrados
FROM PALLET pal
JOIN PALLET_TICKET pt ON pal.palletID = pt.palletID
JOIN TICKET_ACOPIO ta ON pt.ticketAcopioID = ta.codigoTicket
JOIN LOTE l ON ta.codigoLote = l.codigoLote
JOIN PARCELA par ON l.parcelaID = par.parcelaID
JOIN PRODUCTOR prod ON par.dniRucProductor = prod.dniRuc
GROUP BY pal.palletID, pal.codigoTrazabilidad, pal.fechaEmpaque, pal.pesoTotalKg
HAVING COUNT(DISTINCT l.codigoLote) > 1 OR COUNT(DISTINCT prod.dniRuc) > 1;