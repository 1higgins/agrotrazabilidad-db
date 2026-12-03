USE agrotrazabilidad_db;

-- 1. CALCULA LA FECHA EN QUE UN LOTE QUEDA LIBRE DE CARENCIA QUIMICA
DROP FUNCTION IF EXISTS fnFechaLiberacionTratamiento;
DELIMITER //
CREATE FUNCTION fnFechaLiberacionTratamiento(
    pfechaAplicacion DATE,
    pdiasCarencia INT
)
RETURNS DATE
DETERMINISTIC
BEGIN
    IF pfechaAplicacion IS NULL THEN
        RETURN NULL;
    END IF;

    IF pdiasCarencia IS NULL OR pdiasCarencia < 0 THEN
        SET pdiasCarencia = 0;
    END IF;

    RETURN DATE_ADD(pfechaAplicacion, INTERVAL pdiasCarencia DAY);
END //
DELIMITER ;

-- 2. CALCULA EL PORCENTAJE TOTAL DE DESCARTE DE UN TICKET
DROP FUNCTION IF EXISTS fnPorcentajeDescarteTicket;
DELIMITER //
CREATE FUNCTION fnPorcentajeDescarteTicket(pticketAcopioID INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE vTotalPorcentaje DECIMAL(6,2) DEFAULT 0.00;

    SELECT COALESCE(porcentajePlaga, 0.00) +
           COALESCE(porcentajeDeformidad, 0.00) +
           COALESCE(porcentajeMadurez, 0.00)
    INTO vTotalPorcentaje
    FROM CONTROL_CALIDAD
    WHERE ticketAcopioID = pticketAcopioID
    LIMIT 1;

    IF vTotalPorcentaje < 0.00 THEN
        SET vTotalPorcentaje = 0.00;
    ELSEIF vTotalPorcentaje > 100.00 THEN
        SET vTotalPorcentaje = 100.00;
    END IF;

    RETURN CAST(vTotalPorcentaje AS DECIMAL(5,2));
END //
DELIMITER ;

-- 3. CALCULA EL PESO NETO PAGABLE DE UN TICKET
-- Formula: Peso Neto = (Peso Bruto - Tara) * (1 - %Descarte)
DROP FUNCTION IF EXISTS fnPesoNetoPagable;
DELIMITER //
CREATE FUNCTION fnPesoNetoPagable(pticketAcopioID INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE vPesoBruto DECIMAL(10,2) DEFAULT 0.00;
    DECLARE vTara DECIMAL(10,2) DEFAULT 0.00;
    DECLARE vPorcentajeDescarte DECIMAL(5,2) DEFAULT 0.00;
    DECLARE vFrutaSinTara DECIMAL(10,2) DEFAULT 0.00;
    DECLARE vPesoNeto DECIMAL(10,2) DEFAULT 0.00;

    SELECT pesoBruto, tara
    INTO vPesoBruto, vTara
    FROM TICKET_ACOPIO
    WHERE codigoTicket = pticketAcopioID
    LIMIT 1;

    IF vPesoBruto IS NULL OR vPesoBruto <= 0 THEN
        RETURN 0.00;
    END IF;

    SET vPorcentajeDescarte = fnPorcentajeDescarteTicket(pticketAcopioID);
    SET vFrutaSinTara = GREATEST(vPesoBruto - vTara, 0.00);
    SET vPesoNeto = ROUND(vFrutaSinTara * (1 - (vPorcentajeDescarte / 100.00)), 2);

    RETURN GREATEST(vPesoNeto, 0.00);
END //
DELIMITER ;

-- 4. EVALUA SI UN LOTE ESTA HABILITADO PARA COSECHAR EN UNA FECHA DADA
-- Considera todos los estados del CHECK de CERTIFICACION_PARCELA:
-- ('VIGENTE', 'POR VENCER', 'VENCIDA', 'SUSPENDIDA') y el periodo de carencia de TRATAMIENTO
DROP FUNCTION IF EXISTS fnLoteHabilitadoFecha;
DELIMITER //
CREATE FUNCTION fnLoteHabilitadoFecha(
    pcodigoLote INT,
    pfechaEvaluacion DATE
)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    DECLARE vParcelaID INT;
    DECLARE vCertActivas INT DEFAULT 0;
    DECLARE vCertNoValidas INT DEFAULT 0;
    DECLARE vCarenciasActivas INT DEFAULT 0;

    IF pcodigoLote IS NULL OR pfechaEvaluacion IS NULL THEN
        RETURN 0;
    END IF;

    SELECT parcelaID
    INTO vParcelaID
    FROM LOTE
    WHERE codigoLote = pcodigoLote
    LIMIT 1;

    IF vParcelaID IS NULL THEN
        RETURN 0;
    END IF;

    -- Certificaciones validas en la fecha evaluada ('VIGENTE' o 'POR VENCER')
    SELECT COUNT(*)
    INTO vCertActivas
    FROM CERTIFICACION_PARCELA
    WHERE parcelaID = vParcelaID
      AND estadoVigencia IN ('VIGENTE', 'POR VENCER')
      AND pfechaEvaluacion BETWEEN fechaEmision AND fechaVencimiento;

    -- Certificaciones vencidas, suspendidas o fuera de rango de fecha
    SELECT COUNT(*)
    INTO vCertNoValidas
    FROM CERTIFICACION_PARCELA
    WHERE parcelaID = vParcelaID
      AND (
          estadoVigencia IN ('VENCIDA', 'SUSPENDIDA')
          OR fechaVencimiento < pfechaEvaluacion
      );

    -- Tratamientos cuyo periodo de carencia aun no termina en pfechaEvaluacion
    SELECT COUNT(*)
    INTO vCarenciasActivas
    FROM TRATAMIENTO
    WHERE codigoLote = pcodigoLote
      AND fechaLiberacionCosecha > pfechaEvaluacion;

    IF vCertActivas = 0 OR vCertNoValidas > 0 OR vCarenciasActivas > 0 THEN
        RETURN 0;
    END IF;

    RETURN 1;
END //
DELIMITER ;