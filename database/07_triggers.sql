USE agrotrazabilidad_db;
SET NAMES utf8mb4;

DELIMITER $$

-- 1. TRATAMIENTO: CALCULO AUTOMATICO DE FECHA DE LIBERACION DE COSECHA
DROP TRIGGER IF EXISTS trg_tratamiento_bi_calcular_liberacion $$
CREATE TRIGGER trg_tratamiento_bi_calcular_liberacion
BEFORE INSERT ON TRATAMIENTO
FOR EACH ROW
BEGIN
    DECLARE v_carencia_catalogo INT DEFAULT NULL;

    SELECT periodoCarenciaDias
    INTO v_carencia_catalogo
    FROM PRODUCTO_QUIMICO
    WHERE productoID = NEW.productoID
    LIMIT 1;

    -- Si no se envía periodoCarenciaDias o es negativo, usa el del catálogo químico
    IF NEW.periodoCarenciaDias IS NULL OR NEW.periodoCarenciaDias < 0 THEN
        SET NEW.periodoCarenciaDias = COALESCE(v_carencia_catalogo, 0);
    END IF;

    -- Evita registrar un periodo de carencia menor al mínimo exigido por el producto
    IF v_carencia_catalogo IS NOT NULL AND NEW.periodoCarenciaDias < v_carencia_catalogo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El periodo de carencia no puede ser menor al establecido para el producto quimico.';
    END IF;

    SET NEW.fechaLiberacionCosecha = DATE_ADD(NEW.fechaAplicacion, INTERVAL NEW.periodoCarenciaDias DAY);
END $$

DROP TRIGGER IF EXISTS trg_tratamiento_bu_recalcular_liberacion $$
CREATE TRIGGER trg_tratamiento_bu_recalcular_liberacion
BEFORE UPDATE ON TRATAMIENTO
FOR EACH ROW
BEGIN
    DECLARE v_carencia_catalogo INT DEFAULT NULL;

    SELECT periodoCarenciaDias
    INTO v_carencia_catalogo
    FROM PRODUCTO_QUIMICO
    WHERE productoID = NEW.productoID
    LIMIT 1;

    IF NEW.periodoCarenciaDias IS NULL OR NEW.periodoCarenciaDias < 0 THEN
        SET NEW.periodoCarenciaDias = COALESCE(v_carencia_catalogo, 0);
    END IF;

    IF v_carencia_catalogo IS NOT NULL AND NEW.periodoCarenciaDias < v_carencia_catalogo THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El periodo de carencia no puede ser menor al establecido para el producto quimico.';
    END IF;

    IF NEW.fechaAplicacion <> OLD.fechaAplicacion
       OR NEW.periodoCarenciaDias <> OLD.periodoCarenciaDias
       OR NEW.productoID <> OLD.productoID THEN
        SET NEW.fechaLiberacionCosecha = DATE_ADD(NEW.fechaAplicacion, INTERVAL NEW.periodoCarenciaDias DAY);
    END IF;
END $$

-- 2. CERTIFICACION_PARCELA: SINCRONIZACION DE VIGENCIA EN ACTUALIZACION
-- Mantiene coherente estadoVigencia frente a fechaVencimiento
DROP TRIGGER IF EXISTS trg_cert_parcela_bu_sincronizar_estado $$
CREATE TRIGGER trg_cert_parcela_bu_sincronizar_estado
BEFORE UPDATE ON CERTIFICACION_PARCELA
FOR EACH ROW
BEGIN
    IF NEW.fechaVencimiento < NEW.fechaEmision THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La fecha de vencimiento no puede ser anterior a la fecha de emision.';
    END IF;

    -- Solo ajusta automáticamente si el registro no está marcado como SUSPENDIDA
    IF NEW.estadoVigencia <> 'SUSPENDIDA' THEN
        IF NEW.fechaVencimiento < CURDATE() THEN
            SET NEW.estadoVigencia = 'VENCIDA';
        ELSEIF NEW.fechaVencimiento <= DATE_ADD(CURDATE(), INTERVAL 30 DAY) THEN
            SET NEW.estadoVigencia = 'POR VENCER';
        ELSEIF OLD.estadoVigencia IN ('VENCIDA', 'POR VENCER') AND NEW.fechaVencimiento > DATE_ADD(CURDATE(), INTERVAL 30 DAY) THEN
            SET NEW.estadoVigencia = 'VIGENTE';
        END IF;
    END IF;
END $$

-- 3. ACTA_INSPECCION: VALIDACION ESTRICTA DE HABILITACION DE COSECHA
-- Impide habilitar un lote si hay carencia activa en fechaCosechaPlanificada
-- o si la parcela carece de certificación vigente / tiene certificaciones vencidas o suspendidas
DROP TRIGGER IF EXISTS trg_acta_bi_validar_habilitacion $$
CREATE TRIGGER trg_acta_bi_validar_habilitacion
BEFORE INSERT ON ACTA_INSPECCION
FOR EACH ROW
BEGIN
    DECLARE v_parcela_id INT DEFAULT NULL;
    DECLARE v_carencia_activa INT DEFAULT 0;
    DECLARE v_cert_vigentes INT DEFAULT 0;
    DECLARE v_cert_invalidas INT DEFAULT 0;

    IF NEW.estadoHabilitadoCosecha = 1 THEN
        SELECT parcelaID
        INTO v_parcela_id
        FROM LOTE
        WHERE codigoLote = NEW.codigoLote
        LIMIT 1;

        IF v_parcela_id IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Error: El lote indicado en el acta de inspeccion no existe.';
        END IF;

        -- Verifica tratamientos cuya fecha de liberación supera la fecha de cosecha planificada
        SELECT COUNT(*)
        INTO v_carencia_activa
        FROM TRATAMIENTO
        WHERE codigoLote = NEW.codigoLote
          AND fechaLiberacionCosecha > NEW.fechaCosechaPlanificada;

        IF v_carencia_activa > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Error: No se puede habilitar el lote; existe un periodo de carencia activo a la fecha de cosecha planificada.';
        END IF;

        -- Verifica que exista al menos una certificación válida en la fecha planificada
        SELECT COUNT(*)
        INTO v_cert_vigentes
        FROM CERTIFICACION_PARCELA
        WHERE parcelaID = v_parcela_id
          AND estadoVigencia IN ('VIGENTE', 'POR VENCER')
          AND NEW.fechaCosechaPlanificada BETWEEN fechaEmision AND fechaVencimiento;

        -- Verifica certificaciones vencidas, suspendidas o vencidas antes de la cosecha planificada
        SELECT COUNT(*)
        INTO v_cert_invalidas
        FROM CERTIFICACION_PARCELA
        WHERE parcelaID = v_parcela_id
          AND (
              estadoVigencia IN ('VENCIDA', 'SUSPENDIDA')
              OR fechaVencimiento < NEW.fechaCosechaPlanificada
          );

        IF v_cert_vigentes = 0 OR v_cert_invalidas > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Error: No se puede habilitar el lote; la parcela presenta certificaciones vencidas/suspendidas o sin vigencia.';
        END IF;
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_acta_bu_validar_habilitacion $$
CREATE TRIGGER trg_acta_bu_validar_habilitacion
BEFORE UPDATE ON ACTA_INSPECCION
FOR EACH ROW
BEGIN
    DECLARE v_parcela_id INT DEFAULT NULL;
    DECLARE v_carencia_activa INT DEFAULT 0;
    DECLARE v_cert_vigentes INT DEFAULT 0;
    DECLARE v_cert_invalidas INT DEFAULT 0;

    IF NEW.estadoHabilitadoCosecha = 1 THEN
        SELECT parcelaID
        INTO v_parcela_id
        FROM LOTE
        WHERE codigoLote = NEW.codigoLote
        LIMIT 1;

        SELECT COUNT(*)
        INTO v_carencia_activa
        FROM TRATAMIENTO
        WHERE codigoLote = NEW.codigoLote
          AND fechaLiberacionCosecha > NEW.fechaCosechaPlanificada;

        IF v_carencia_activa > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Error: No se puede habilitar el lote; existe un periodo de carencia activo a la fecha de cosecha planificada.';
        END IF;

        SELECT COUNT(*)
        INTO v_cert_vigentes
        FROM CERTIFICACION_PARCELA
        WHERE parcelaID = v_parcela_id
          AND estadoVigencia IN ('VIGENTE', 'POR VENCER')
          AND NEW.fechaCosechaPlanificada BETWEEN fechaEmision AND fechaVencimiento;

        SELECT COUNT(*)
        INTO v_cert_invalidas
        FROM CERTIFICACION_PARCELA
        WHERE parcelaID = v_parcela_id
          AND (
              estadoVigencia IN ('VENCIDA', 'SUSPENDIDA')
              OR fechaVencimiento < NEW.fechaCosechaPlanificada
          );

        IF v_cert_vigentes = 0 OR v_cert_invalidas > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Error: No se puede habilitar el lote; la parcela presenta certificaciones vencidas/suspendidas o sin vigencia.';
        END IF;
    END IF;
END $$

-- 4. LIQUIDACION: TRANSPARENCIA EN CALCULO E INMUTABILIDAD POST-PAGO
-- Exige CONTROL_CALIDAD previo, calcula pesoNetoPagable y montoTotalPagar,
-- y bloquea modificaciones a liquidaciones ya pagadas (código 'PAGA').
DROP TRIGGER IF EXISTS trg_liquidacion_bi_calcular_y_validar $$
CREATE TRIGGER trg_liquidacion_bi_calcular_y_validar
BEFORE INSERT ON LIQUIDACION
FOR EACH ROW
BEGIN
    DECLARE v_peso_neto DECIMAL(10,2) DEFAULT 0.00;

    IF NOT EXISTS (
        SELECT 1
        FROM CONTROL_CALIDAD
        WHERE ticketAcopioID = NEW.ticketAcopioID
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: No se puede liquidar un ticket sin registro previo en CONTROL_CALIDAD.';
    END IF;

    SET v_peso_neto = fnPesoNetoPagable(NEW.ticketAcopioID);

    IF v_peso_neto <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El peso neto pagable calculado para el ticket debe ser mayor a cero.';
    END IF;

    SET NEW.pesoNetoPagable = v_peso_neto;
    SET NEW.montoTotalPagar = ROUND(NEW.pesoNetoPagable * NEW.tarifaPorKilo, 2);
END $$

DROP TRIGGER IF EXISTS trg_liquidacion_bu_inmutabilidad_pagada $$
CREATE TRIGGER trg_liquidacion_bu_inmutabilidad_pagada
BEFORE UPDATE ON LIQUIDACION
FOR EACH ROW
BEGIN
    DECLARE v_estado_pagada_id INT DEFAULT NULL;

    SELECT id
    INTO v_estado_pagada_id
    FROM ESTADO_LIQUIDACION
    WHERE codigo = 'PAGA'
    LIMIT 1;

    IF OLD.estadoLiquidacionID = v_estado_pagada_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La liquidacion ya se encuentra PAGADA y es inmutable.';
    END IF;

    -- Recalcula montoTotalPagar si se ajusta tarifaPorKilo antes del pago
    IF NEW.tarifaPorKilo <> OLD.tarifaPorKilo OR NEW.pesoNetoPagable <> OLD.pesoNetoPagable THEN
        SET NEW.montoTotalPagar = ROUND(NEW.pesoNetoPagable * NEW.tarifaPorKilo, 2);
    END IF;
END $$

-- 5. PALLET_TICKET Y CONTENEDOR_PALLET: CONTROL DE EXPORTACION,
-- SALDO DISPONIBLE DEL TICKET, PESO DEL PALLET Y FECHA DE EMBARQUE
DROP TRIGGER IF EXISTS trg_pallet_ticket_bi_validar_exportacion_y_saldo $$
CREATE TRIGGER trg_pallet_ticket_bi_validar_exportacion_y_saldo
BEFORE INSERT ON PALLET_TICKET
FOR EACH ROW
BEGIN
    DECLARE v_tipo_mercado VARCHAR(30) DEFAULT NULL;
    DECLARE v_peso_neto_ticket DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_kg_ya_asignados DECIMAL(10,2) DEFAULT 0.00;

    SELECT tipoMercado
    INTO v_tipo_mercado
    FROM LIQUIDACION
    WHERE ticketAcopioID = NEW.ticketAcopioID
    LIMIT 1;

    IF v_tipo_mercado IS NULL OR v_tipo_mercado <> 'Exportacion' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: Solo tickets liquidados para Exportacion pueden asignarse a un pallet.';
    END IF;

    SET v_peso_neto_ticket = fnPesoNetoPagable(NEW.ticketAcopioID);

    SELECT COALESCE(SUM(cantidadFrutaAsignada), 0.00)
    INTO v_kg_ya_asignados
    FROM PALLET_TICKET
    WHERE ticketAcopioID = NEW.ticketAcopioID;

    IF (v_kg_ya_asignados + NEW.cantidadFrutaAsignada) > v_peso_neto_ticket THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: La cantidad de fruta asignada excede el peso neto pagable disponible del ticket.';
    END IF;
END $$

DROP TRIGGER IF EXISTS trg_pallet_ticket_ai_sumar_peso $$
CREATE TRIGGER trg_pallet_ticket_ai_sumar_peso
AFTER INSERT ON PALLET_TICKET
FOR EACH ROW
BEGIN
    UPDATE PALLET
    SET pesoTotalKg = pesoTotalKg + NEW.cantidadFrutaAsignada
    WHERE palletID = NEW.palletID;
END $$

DROP TRIGGER IF EXISTS trg_contenedor_pallet_bi_validar_embarque $$
CREATE TRIGGER trg_contenedor_pallet_bi_validar_embarque
BEFORE INSERT ON CONTENEDOR_PALLET
FOR EACH ROW
BEGIN
    DECLARE v_fecha_embarque DATE DEFAULT NULL;

    SELECT fechaEmbarque
    INTO v_fecha_embarque
    FROM CONTENEDOR
    WHERE contenedorID = NEW.contenedorID
    LIMIT 1;

    IF v_fecha_embarque IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: El contenedor especificado no existe.';
    END IF;

    IF v_fecha_embarque < CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error: No se pueden consolidar pallets en un contenedor cuya fecha de embarque ya paso.';
    END IF;
END $$

DELIMITER ;