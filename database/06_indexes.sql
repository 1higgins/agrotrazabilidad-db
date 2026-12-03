USE agrotrazabilidad_db;

-- INDICES MODULO A: PRODUCTORES, PARCELAS Y CERTIFICACIONES

-- Búsquedas por razón social / nombre de productor
CREATE INDEX idx_productor_nombre
    ON PRODUCTOR (nombreRazonSocial);

-- Índice espacial para consultas georreferenciadas (no deforestación)
CREATE SPATIAL INDEX sidx_parcela_poligono
    ON PARCELA (coordenadaPoligonal);

-- Consultas de lotes por parcela y tipo de cultivo
CREATE INDEX idx_lote_parcela_cultivo
    ON LOTE (parcelaID, nombreCultivo);

-- Auditoría de vigencia y alertas de vencimiento de certificaciones
CREATE INDEX idx_cert_parcela_vigencia_vencimiento
    ON CERTIFICACION_PARCELA (parcelaID, estadoVigencia, fechaVencimiento);


-- INDICES MODULO B: INSPECCION Y CONTROL FITOSANITARIO

-- Validación rápida de periodos de carencia activos por lote
CREATE INDEX idx_tratamiento_lote_liberacion
    ON TRATAMIENTO (codigoLote, fechaLiberacionCosecha);

-- Consulta de actas por lote, fecha planificada y estado de habilitación
CREATE INDEX idx_acta_lote_fecha_planificada
    ON ACTA_INSPECCION (codigoLote, fechaCosechaPlanificada, estadoHabilitadoCosecha);

-- Productividad y reportes por inspector y fecha
CREATE INDEX idx_acta_inspector_fecha
    ON ACTA_INSPECCION (inspectorID, fechaInspeccion);


-- INDICES MODULO C: ACOPIO, CALIDAD Y LIQUIDACION

-- Recepciones de acopio ordenadas por lote y fecha/hora
CREATE INDEX idx_ticket_lote_fecha_recepcion
    ON TICKET_ACOPIO (codigoLote, fechaHoraRecepcion);

-- Búsqueda de recepciones por transportista
CREATE INDEX idx_ticket_transportista
    ON TICKET_ACOPIO (transportistaID);

-- Filtros por calibre en control de calidad (columna real: calibreID)
CREATE INDEX idx_control_calidad_calibre
    ON CONTROL_CALIDAD (calibreID);

-- Reportes financieros por estado de liquidación y tipo de mercado
CREATE INDEX idx_liquidacion_estado_mercado
    ON LIQUIDACION (estadoLiquidacionID, tipoMercado);



-- INDICES MODULO D: EMPAQUE Y EMBARQUE

-- Consultas de empaque por fecha
CREATE INDEX idx_pallet_fecha_empaque
    ON PALLET (fechaEmpaque);

-- Consolidación y programación de embarques por puerto de salida y fecha
CREATE INDEX idx_contenedor_puerto_fecha
    ON CONTENEDOR (puertoSalida, fechaEmbarque);
