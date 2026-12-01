USE agrotrazabilidad_db;

-- INDICES PRODUCTORES, PARCELAS Y CERTIFICACIONES

CREATE INDEX idx_productor_tipo_asociacion
    ON PRODUCTOR (tipoAsociacionID);

CREATE INDEX idx_productor_nombre
    ON PRODUCTOR (nombreRazonSocial);

CREATE INDEX idx_parcela_productor
    ON PARCELA (dniRucProductor);

CREATE INDEX idx_parcela_ubigeo
    ON PARCELA (ubigeo);

CREATE INDEX idx_lote_parcela_cultivo
    ON LOTE (parcelaID, nombreCultivo);

CREATE INDEX idx_cert_parcela_vigencia_vencimiento
    ON CERTIFICACION_PARCELA (parcelaID, estadoVigencia, fechaVencimiento);


-- INDICES INSPECCION Y CONTROL FITOSANITARIO

CREATE INDEX idx_tratamiento_lote_liberacion
    ON TRATAMIENTO (codigoLote, fechaLiberacionCosecha);

CREATE INDEX idx_tratamiento_producto
    ON TRATAMIENTO (productoID);

CREATE INDEX idx_acta_lote_fecha_planificada
    ON ACTA_INSPECCION (codigoLote, fechaCosechaPlanificada, estadoHabilitadoCosecha);

CREATE INDEX idx_acta_inspector_fecha
    ON ACTA_INSPECCION (inspectorID, fechaInspeccion);


-- INDICES MODULO C: ACOPIO, CALIDAD Y LIQUIDACION

CREATE INDEX idx_ticket_lote_fecha_recepcion
    ON TICKET_ACOPIO (codigoLote, fechaHoraRecepcion);

CREATE INDEX idx_ticket_transportista
    ON TICKET_ACOPIO (transportistaID);

CREATE INDEX idx_control_calidad_calibre
    ON CONTROL_CALIDAD (calibrePromedio);

CREATE INDEX idx_liquidacion_estado_mercado
    ON LIQUIDACION (estadoLiquidacionID, tipoMercado);


-- INDICES MODULO D: EMPAQUE Y EMBARQUE

CREATE INDEX idx_pallet_fecha_empaque
    ON PALLET (fechaEmpaque);
    
CREATE INDEX idx_contenedor_puerto_fecha
    ON CONTENEDOR (puertoSalida, fechaEmbarque);

CREATE INDEX idx_pallet_ticket_pallet
    ON PALLET_TICKET (palletID);

CREATE INDEX idx_pallet_ticket_ticket
    ON PALLET_TICKET (ticketAcopioID);

CREATE INDEX idx_contenedor_pallet_contenedor
    ON CONTENEDOR_PALLET (contenedorID);

CREATE INDEX idx_contenedor_pallet_pallet
    ON CONTENEDOR_PALLET (palletID);