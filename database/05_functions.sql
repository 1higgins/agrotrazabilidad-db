USE agrotrazabilidad_db;

-- CALCULA LA FECHA EN QUE UN LOTE QUEDA LIBRE DE CARENCIA QUIMICA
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

-- CALCULA EL PORCENTAJE TOTAL DE DESCARTE DE UN TICKET

DELIMITER //
CREATE FUNCTION fnporcentajeDescarteTicket(pticketAcopioID INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE vTotalPorcentaje DECIMAL(6,2) DEFAULT 0.00;

    SELECT COALESCE(porcentajePlaga, 0) +
           COALESCE(porcentajeDeformidad, 0) +
           COALESCE(porcentajeMadurez, 0)
    INTO vTotalPorcentaje
    FROM CONTROL_CALIDAD
    WHERE ticketAcopioID = pticketAcopioID
    LIMIT 1;

    IF vTotalPorcentaje < 0 THEN
        SET vTotalPorcentaje = 0.00;
    ELSEIF vTotalPorcentaje > 100.00 THEN
        SET vTotalPorcentaje = 100.00;
    END IF;

    RETURN CAST(vTotalPorcentaje AS DECIMAL(5,2));
END //
DELIMITER ;

-- CALCULA EL PESO NETO PAGABLE DE UN TICKET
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

    IF vPesoBruto <= 0 THEN
        RETURN 0.00;
    END IF;

    SET vPorcentajeDescarte = fnporcentajeDescarteTicket(pticketAcopioID);
    SET vFrutaSinTara = GREATEST(vPesoBruto - vTara, 0.00);
    SET vPesoNeto = ROUND(vFrutaSinTara *(1-(vPorcentajeDescarte / 100.00)), 2);

    RETURN GREATEST(vPesoNeto, 0.00);
END //
DELIMITER ;

-- EVALUAR SI UN LOTE ESTA HABILITADO PARA COSECHAR EN UNA FECHA DADA
DELIMITER //
CREATE FUNCTION fnLoteHabilitadoFecha(
    pcodigoLote INT,
    pfechaEvaluacion DATE
)
RETURNS TINYINT(1)
READS SQL DATA
BEGIN
    DECLARE vParcelaID INT;
    DECLARE vCertVigentes INT DEFAULT 0;
    DECLARE vCertVencidos INT DEFAULT 0;
    DECLARE vCarenciasActivas INT DEFAULT 0;

    SELECT parcelaID
    INTO vParcelaID
    FROM LOTE
    WHERE codigoLote = pcodigoLote
    LIMIT 1;

    IF vParcelaID IS NULL THEN
        RETURN 0;
    END IF;

    SELECT COUNT(*)
    INTO vCertVigentes
    FROM CERTIFICACION_PARCELA
    WHERE parcelaID = vParcelaID
      AND estadoVigencia = 'VIGENTE'
      AND fechaVencimiento >= pfechaEvaluacion;

    SELECT COUNT(*)
    INTO vCertVencidos
    FROM CERTIFICACION_PARCELA
    WHERE parcelaID = vParcelaID
      AND (estadoVigencia = 'VENCIDA' OR fechaVencimiento < pfechaEvaluacion);

    SELECT COUNT(*)
    INTO vCarenciasActivas
    FROM TRATAMIENTO
    WHERE codigoLote = pcodigoLote
      AND fechaLiberacionCosecha > pfechaEvaluacion;

    IF vCertVigentes = 0 OR vCertVencidos > 0 OR vCarenciasActivas > 0 THEN
        RETURN 0;
    END IF;

    RETURN 1;
END //
DELIMITER ;