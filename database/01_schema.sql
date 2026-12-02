CREATE DATABASE IF NOT EXISTS agrotrazabilidad_db 
CHARACTER SET utf8mb4 
COLLATE utf8mb4_unicode_ci;

USE agrotrazabilidad_db;

-- ---------------------------------------------------------------------
-- MODULO A: GESTION DE PRODUCTORES, PARCELAS Y CERTIFICACIONES
-- ---------------------------------------------------------------------

CREATE TABLE TIPO_ASOCIACION (
    asociacionID INT AUTO_INCREMENT PRIMARY KEY,
    nombreAsociacion VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE BANCO (
    bancoID INT AUTO_INCREMENT PRIMARY KEY,
    nombreBanco VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE PRODUCTOR (
    dniRuc VARCHAR(11) NOT NULL PRIMARY KEY 
		CHECK (dniRuc REGEXP '^[0-9]{8}$|^[0-9]{11}$'),
    nombreRazonSocial VARCHAR(150) NOT NULL,
    numeroTelefono CHAR(9) NOT NULL
		CHECK (numeroTelefono REGEXP '^9[0-9]{8}$'),
    tipoAsociacionID INT NOT NULL,
	bancoID INT NOT NULL,
	numeroCuenta VARCHAR(30) NOT NULL,
    
    CONSTRAINT fk_tipo_asociacion
        FOREIGN KEY (tipoAsociacionID)
        REFERENCES TIPO_ASOCIACION(asociacionID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
	
    CONSTRAINT fk_productor_banco
        FOREIGN KEY (bancoID)
        REFERENCES BANCO(bancoID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE UBIGEO (
codigoUbigeo CHAR(6) PRIMARY KEY, 
departamento VARCHAR(50) NOT NULL, 
provincia VARCHAR(50) NOT NULL, 
distrito VARCHAR(50) NOT NULL
);

CREATE TABLE PARCELA (
    parcelaID INT AUTO_INCREMENT PRIMARY KEY,
    codigoCatastralSunarp VARCHAR(50) UNIQUE NOT NULL,
    dniRucProductor VARCHAR(11) NOT NULL,
    codigoUbigeo CHAR(6) NOT NULL,
    sectorAgricola VARCHAR(80) NOT NULL,
    areaTotalHectareas DECIMAL(10,2) NOT NULL
        CHECK (areaTotalHectareas > 0),
    coordenadaPoligonal POLYGON NOT NULL SRID 4326,
	
    CONSTRAINT fk_Parcela_Productor
        FOREIGN KEY (dniRucProductor)
        REFERENCES PRODUCTOR(dniRuc)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
        
	CONSTRAINT fk_parcela_ubigeo 
		FOREIGN KEY (codigoUbigeo)
		REFERENCES UBIGEO(codigoUbigeo) 
        ON UPDATE CASCADE 
        ON DELETE RESTRICT
);


CREATE TABLE LOTE (
    codigoLote INT AUTO_INCREMENT PRIMARY KEY,
    parcelaID INT NOT NULL,
    nombreCultivo VARCHAR(50) NOT NULL,
    fechaSiembra DATE NOT NULL,
    rendimientoEstimado DECIMAL(10,2) NOT NULL
        CHECK (rendimientoEstimado >= 0),
    edadPlantas INT NOT NULL CHECK (edadPlantas >= 0),

    CONSTRAINT fk_parcela_id
        FOREIGN KEY (parcelaID)
        REFERENCES PARCELA(parcelaID)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

CREATE TABLE CERTIFICACION (
    certificacionID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    nombreCertificacion VARCHAR(100) NOT NULL UNIQUE,
    entidadEmisora VARCHAR(100) NOT NULL
);

CREATE TABLE CERTIFICACION_PARCELA (
    parcelaCertificacionID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    certificacionID INT NOT NULL,
    parcelaID INT NOT NULL,
    fechaEmision DATE NOT NULL,
    fechaVencimiento DATE NOT NULL,
    estadoVigencia VARCHAR(30) NOT NULL DEFAULT 'VIGENTE',
	
    CONSTRAINT chk_fechas_certificacion
		CHECK (fechaVencimiento >= fechaEmision),
	
    CONSTRAINT chk_estado_vigencia
		CHECK (estadoVigencia IN ('VIGENTE','POR VENCER','VENCIDA','SUSPENDIDA')),
    
    CONSTRAINT fkCertificacionID
        FOREIGN KEY (certificacionID)
        REFERENCES CERTIFICACION(certificacionID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fkCertificacionParcela
        FOREIGN KEY (parcelaID)
        REFERENCES PARCELA(parcelaID)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- MODULO B: INSPECCION Y CONTROL FITOSANITARIO
-- ---------------------------------------------------------------------

CREATE TABLE INSPECTOR (
    inspectorID VARCHAR(15) NOT NULL PRIMARY KEY,
    nombresCompletos VARCHAR(150) NOT NULL,
    licenciaAutorizacion VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE PRODUCTO_QUIMICO (
    productoID INT AUTO_INCREMENT PRIMARY KEY,
    nombreComercial VARCHAR(100) NOT NULL UNIQUE,
    periodoCarenciaDias INT NOT NULL CHECK (periodoCarenciaDias >= 0)
);

CREATE TABLE TRATAMIENTO (
    tratamientoID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    productoID INT NOT NULL,
    codigoLote INT NOT NULL,
    fechaAplicacion DATE NOT NULL,
    fechaLiberacionCosecha DATE NOT NULL,
    periodoCarenciaDias INT NOT NULL 
        CHECK (periodoCarenciaDias >= 0),
    
    CONSTRAINT chk_fechas_tratamiento
		CHECK (fechaLiberacionCosecha >= fechaAplicacion),
        
    CONSTRAINT fkTratamientoProducto
        FOREIGN KEY (productoID)
        REFERENCES PRODUCTO_QUIMICO(productoID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fkTratamientoLote
        FOREIGN KEY (codigoLote)
        REFERENCES LOTE(codigoLote)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE ACTA_INSPECCION (
    codigoActa INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    inspectorID VARCHAR(15) NOT NULL,
    codigoLote INT NOT NULL,
    fechaInspeccion DATE NOT NULL,
    fechaCosechaPlanificada DATE NOT NULL,
    estadoHabilitadoCosecha BOOLEAN NOT NULL,
    observaciones TEXT,
	
    CONSTRAINT chk_fechas_acta
		CHECK (fechaCosechaPlanificada >= fechaInspeccion),
	
	CONSTRAINT chk_obs_rechazo
		CHECK (estadoHabilitadoCosecha = 1 OR (observaciones IS NOT NULL AND TRIM(observaciones) <> '')),

    CONSTRAINT fkActaInspector
        FOREIGN KEY (inspectorID)
        REFERENCES INSPECTOR(inspectorID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    
    CONSTRAINT fkActaLote
        FOREIGN KEY (codigoLote)
        REFERENCES LOTE(codigoLote)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- MODULO C: PROCESO DE ACOPIO, PESAJE Y CONTROL DE DESCARTE
-- ---------------------------------------------------------------------

CREATE TABLE TICKET_ACOPIO (
    codigoTicket INT AUTO_INCREMENT PRIMARY KEY,
    codigoLote INT NOT NULL,
    transportistaID VARCHAR(20) NOT NULL,
    fechaHoraRecepcion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    cantidadJabas INT UNSIGNED NOT NULL CHECK (cantidadJabas > 0),
    pesoBruto DECIMAL(10,2) NOT NULL CHECK (pesoBruto > 0),
    tara DECIMAL(10,2) NOT NULL CHECK (tara >= 0),
	
    CONSTRAINT chk_peso_bruto_mayor_tara CHECK (pesoBruto > tara),
    
    CONSTRAINT fk_ticket_lote
        FOREIGN KEY (codigoLote)
        REFERENCES LOTE(codigoLote)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);
CREATE TABLE CALIBRE (
	calibreID INT AUTO_INCREMENT PRIMARY KEY, 
	nombreCultivo VARCHAR(50) NOT NULL, 
	descripcionCalibre TEXT NOT NULL
);

CREATE TABLE CONTROL_CALIDAD (
    codigoCalidad INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    ticketAcopioID INT NOT NULL UNIQUE,
    porcentajePlaga DECIMAL(5,2) NOT NULL DEFAULT 0.00
        CHECK (porcentajePlaga BETWEEN 0 AND 100),
    porcentajeDeformidad DECIMAL(5,2) NOT NULL DEFAULT 0.00
        CHECK (porcentajeDeformidad BETWEEN 0 AND 100),
    porcentajeMadurez DECIMAL(5,2) NOT NULL DEFAULT 0.00
        CHECK (porcentajeMadurez BETWEEN 0 AND 100),
    calibreID INT NOT NULL,
	
    CONSTRAINT chk_suma_descarte_max_100
		CHECK ((porcentajePlaga + porcentajeDeformidad + porcentajeMadurez)<= 100),
        
	CONSTRAINT fk_control_calibre FOREIGN KEY (calibreID)
		REFERENCES CALIBRE(calibreID) 
        ON UPDATE CASCADE 
        ON DELETE RESTRICT,
        
    CONSTRAINT fkControlAcopio
        FOREIGN KEY (ticketAcopioID)
        REFERENCES TICKET_ACOPIO(codigoTicket)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE ESTADO_LIQUIDACION (
    id INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(20) UNIQUE NOT NULL,
    nombre VARCHAR(50) NOT NULL
);

CREATE TABLE LIQUIDACION (
    codigoLiquidacion INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    ticketAcopioID INT NOT NULL UNIQUE,
    estadoLiquidacionID INT NOT NULL,
    pesoNetoPagable DECIMAL(10,2) NOT NULL 
        CHECK (pesoNetoPagable > 0),
    tipoMercado VARCHAR(30) NOT NULL 
        CHECK (tipoMercado IN ('Exportacion', 'Mercado Nacional')),
    montoTotalPagar DECIMAL(12,2) NOT NULL CHECK (montoTotalPagar > 0),
    tarifaPorKilo DECIMAL(10, 2) NOT NULL 
        CHECK (tarifaPorKilo > 0),

    CONSTRAINT fkLiquidacionEstado
        FOREIGN KEY (estadoLiquidacionID)
        REFERENCES ESTADO_LIQUIDACION(id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
      
    CONSTRAINT fkLiquidacionAcopio
        FOREIGN KEY (ticketAcopioID)
        REFERENCES TICKET_ACOPIO(codigoTicket)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- MODULO D: PROCESAMIENTO EMPAQUE Y EMBARQUE
-- ---------------------------------------------------------------------

CREATE TABLE PALLET (
    palletID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    codigoTrazabilidad VARCHAR(100) NOT NULL UNIQUE,
    fechaEmpaque DATETIME NOT NULL,
    pesoTotalKg DECIMAL(10,2) NOT NULL
        CHECK (pesoTotalKg >= 0)
);

CREATE TABLE CONTENEDOR (
    contenedorID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    naviera VARCHAR(50) NOT NULL,
    puertoSalida VARCHAR(50) NOT NULL,
    puertoDestino VARCHAR(50) NOT NULL,
    fechaEmbarque DATE NOT NULL,
    temperaturaReefer DECIMAL(5,2) NOT NULL,
    
    CONSTRAINT chk_puertos_distintos 
		CHECK (puertoSalida <> puertoDestino),
	
    CONSTRAINT chk_temp_reefer 
		CHECK (temperaturaReefer BETWEEN -5.00 AND 20.00)

);

CREATE TABLE PALLET_TICKET (
    palletTicketID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    palletID INT NOT NULL,
    ticketAcopioID INT NOT NULL,
    cantidadFrutaAsignada DECIMAL(10,2) NOT NULL
        CHECK (cantidadFrutaAsignada > 0),
    
    CONSTRAINT uq_pallet_ticket UNIQUE (palletID, ticketAcopioID),

    CONSTRAINT fkPallet
        FOREIGN KEY (palletID)
        REFERENCES PALLET(palletID)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fkTicket
        FOREIGN KEY (ticketAcopioID)
        REFERENCES TICKET_ACOPIO(codigoTicket)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE CONTENEDOR_PALLET (
    contenedorPalletID INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    contenedorID INT NOT NULL,
    palletID INT NOT NULL UNIQUE,
    posicionEstiba VARCHAR(50),
    fechaConsolidacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fkContenedor
        FOREIGN KEY (contenedorID)
        REFERENCES CONTENEDOR(contenedorID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fkPalletContenedor
        FOREIGN KEY (palletID)
        REFERENCES PALLET(palletID)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);
