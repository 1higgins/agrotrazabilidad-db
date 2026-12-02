USE agrotrazabilidad_db;
SET NAMES utf8mb4;


-- AUDITORIA DE CERTIFICACIONES VENCIDAS O QUE ESTAN POR VENCER EN LOS PROXIMOS 30 DIAS.
SELECT
    prod.dniRuc,
    prod.nombreRazonSocial AS Productor,
    p.codigoCatastralSunarp,
    c.nombreCertificacion,
    cp.fechaEmision,
    cp.fechaVencimiento,

    CASE
        WHEN cp.fechaVencimiento < CURDATE() THEN 'VENCIDA'
        WHEN cp.fechaVencimiento BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY) THEN 'PROXIMO A VENCER'
        ELSE 'VIGENTE'
    END AS estadoAlertaCertificacion

FROM CERTIFICACION_PARCELA cp
JOIN PARCELA p ON cp.parcelaID = p.parcelaID
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
JOIN CERTIFICACION c ON cp.certificacionID = c.certificacionID
ORDER BY cp.fechaEmision ASC;

-- VALIDACION BLOQUEANTE DE COSECHA POR PERIODO CARENCIA
SELECT
    ai.codigoActa,
    l.codigoLote,
    l.nombreCultivo,
    p.codigoCatastralSunarp,
    pq.nombreComercial AS productoQuimico,
    t.fechaAplicacion,
    t.fechaLiberacionCosecha,
    ai.fechaCosechaPlanificada,

    CASE
        WHEN ai.fechaCosechaPlanificada < t.fechaLiberacionCosecha THEN 'BLOQUEADO: CARENCIA ACTIVA'
        ELSE 'HABILITADO'
    END AS estadoValidacion

FROM ACTA_INSPECCION ai
JOIN LOTE l ON ai.codigoActa = l.codigoLote
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN TRATAMIENTO t ON l.codigoLote = t.codigoLote
JOIN PRODUCTO_QUIMICO pq ON t.productoID = pq.productoID

WHERE ai.fechaCosechaPlanificada < t.fechaLiberacionCosecha;

-- CONSOLIDACION DE CONTENEDORES PROGRAMADOS PARA EMBARCARSE EN LA SEMANA ACTUAL
SELECT 
    c.contenedorID,
    c.naviera,
    c.puertoSalida,
    c.puertoDestino,
    c.temperaturaReefer,
    c.fechaEmbarque,
    COUNT(DISTINCT cp.palletID) AS totalPallets,
    COUNT(DISTINCT p.parcelaID) AS totalParcelas,
    COUNT(DISTINCT ta.nombreAsociacion) AS TotalCooperativas

FROM CONTENEDOR c
JOIN CONTENEDOR_PALLET cp ON c.contenedorID = cp.contenedorID
JOIN PALLET_TICKET pt ON cp.palletID = pt.palletID
JOIN TICKET_ACOPIO ta_acopio ON pt.ticketAcopioID = ta_acopio.codigoTicket
JOIN LOTE l ON ta_acopio.codigoLote = l.codigoLote
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
JOIN TIPO_ASOCIACION ta ON prod.tipoAsociacionID = ta.asociacionID
WHERE YEARWEEK(c.fechaEmbarque, 1) = YEARWEEK(CURDATE(), 1)
GROUP BY 
    c.contenedorID, 
    c.naviera, 
    c.puertoSalida, 
    c.puertoDestino, 
    c.temperaturaReefer, 
    c.fechaEmbarque
ORDER BY c.fechaEmbarque DESC;

-- RENDIMIENTO ESTIMADO VS VOUMEN REAL ACOPIADO POR EL LOTE
SELECT 
    l.nombreCultivo,
    p.ubigeo,
    p.codigoCatastralSunarp,
    p.areaTotalHectareas,
    (l.rendimientoEstimado * 1000) AS Rendimiento_Estimado_Kg,
    COALESCE(SUM(t.pesoBruto - t.tara), 0.00) AS Volumen_Real_Acopiado_Kg,
    (COALESCE(SUM(t.pesoBruto - t.tara), 0.00) - (l.rendimientoEstimado * 1000)) AS Desviacion_Kg
FROM LOTE l
JOIN PARCELA p ON l.parcelaID = p.parcelaID
LEFT JOIN TICKET_ACOPIO t ON l.codigoLote = t.codigoLote
GROUP BY 
    l.codigoLote,
    l.nombreCultivo,
    p.ubigeo,
    p.codigoCatastralSunarp,
    p.areaTotalHectareas,
    l.rendimientoEstimado
ORDER BY l.nombreCultivo, Desviacion_Kg DESC;

-- PROMEDIO MENSUAL DE DESCARTE POR CALIDAD POR PRODUCTOR Y CULTIVO
SELECT 
    DATE_FORMAT(t.fechaHoraRecepcion, '%Y-%m') AS Anio_Mes,
    prod.dniRuc,
    prod.nombreRazonSocial AS Productor,
    l.nombreCultivo,
    AVG(cc.porcentajePlaga) AS Promedio_Plaga_Pct,
    AVG(cc.porcentajeDeformidad) AS Promedio_Deformidad_Pct,
    AVG(cc.porcentajeMadurez) AS Promedio_Madurez_Pct,
    AVG(cc.porcentajePlaga + cc.porcentajeDeformidad + cc.porcentajeMadurez) AS Promedio_Total_Descarte_Pct
FROM CONTROL_CALIDAD cc
JOIN TICKET_ACOPIO t ON cc.ticketAcopioID = t.codigoTicket
JOIN LOTE l ON t.codigoLote = l.codigoLote
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
GROUP BY 
    Anio_Mes,
    prod.dniRuc,
    prod.nombreRazonSocial,
    l.nombreCultivo
ORDER BY Promedio_Total_Descarte_Pct DESC;

-- PRODUCTIVIDAD Y RESULTADOS POR INSPECTOR FITOSANITARIO
SELECT 
    i.inspectorID,
    i.nombresCompletos AS Inspector,
    i.licenciaAutorizacion AS Licencia_SENASA,
    COUNT(ai.codigoActa) AS Total_Inspecciones_Realizadas,
    SUM(CASE WHEN ai.estadoHabilitadoCosecha = 1 THEN 1 ELSE 0 END) AS Lotes_Aprobados_Habilitados,
    SUM(CASE WHEN ai.estadoHabilitadoCosecha = 0 THEN 1 ELSE 0 END) AS Lotes_Rechazados
FROM INSPECTOR i
LEFT JOIN ACTA_INSPECCION ai ON i.inspectorID = ai.inspectorID
GROUP BY 
    i.inspectorID,
    i.nombresCompletos,
    i.licenciaAutorizacion
ORDER BY Total_Inspecciones_Realizadas DESC;

-- TRAZABILIDAD COMPLETA DESDE EL CONTENEDOR AHSTA EL PRODUCTOR Y PARCELA
SELECT
    c.contenedorID,
    c.naviera,
    c.puertoSalida,
    c.puertoDestino,
    c.fechaEmbarque,
    c.temperaturaReefer,
    pal.codigoTrazabilidad AS codigoPallet,
    cp.posicionEstiba,
    pt.cantidadFrutaAsignada AS kgEnPallet,
    ta.codigoTicket,
    ta.fechaHoraRecepcion,
    l.codigoLote,
    l.nombreCultivo,
    par.codigoCatastralSunarp,
    par.ubigeo,
    prod.dniRuc,
    prod.nombreRazonSocial AS productor,
    tas.nombreAsociacion AS tipoAsociacion
FROM CONTENEDOR c
JOIN CONTENEDOR_PALLET cp ON c.contenedorID = cp.contenedorID
JOIN PALLET pal ON cp.palletID = pal.palletID
JOIN PALLET_TICKET pt ON pal.palletID = pt.palletID
JOIN TICKET_ACOPIO ta ON pt.ticketAcopioID = ta.codigoTicket
JOIN LOTE l ON ta.codigoLote = l.codigoLote
JOIN PARCELA par ON l.parcelaID = par.parcelaID
JOIN PRODUCTOR prod ON par.dniRucProductor = prod.dniRuc
JOIN TIPO_ASOCIACION tas ON prod.tipoAsociacionID = tas.asociacionID
ORDER BY c.contenedorID, pal.codigoTrazabilidad, ta.codigoTicket;

-- DETECCION DE PALLETS QUE MEZCLAN MAS DE UN PRODUCTOR O MAS DE UN LOTE
SELECT
    pal.palletID,
    pal.codigoTrazabilidad,
    pal.fechaEmpaque,
    pal.pesoTotalKg,
    COUNT(DISTINCT pt.ticketAcopioID) AS cantidadTickets,
    COUNT(DISTINCT l.codigoLote) AS cantidadLotes,
    COUNT(DISTINCT prod.dniRuc) AS cantidadProductores,
    GROUP_CONCAT(DISTINCT prod.nombreRazonSocial ORDER BY prod.nombreRazonSocial SEPARATOR ' | ') AS productoresInvolucrados
FROM PALLET pal
JOIN PALLET_TICKET pt ON pal.palletID = pt.palletID
JOIN TICKET_ACOPIO ta ON pt.ticketAcopioID = ta.codigoTicket
JOIN LOTE l ON ta.codigoLote = l.codigoLote
JOIN PARCELA par ON l.parcelaID = par.parcelaID
JOIN PRODUCTOR prod ON par.dniRucProductor = prod.dniRuc
GROUP BY
    pal.palletID,
    pal.codigoTrazabilidad,
    pal.fechaEmpaque,
    pal.pesoTotalKg
HAVING COUNT(DISTINCT l.codigoLote) > 1
    OR COUNT(DISTINCT prod.dniRuc) > 1
ORDER BY cantidadProductores DESC, cantidadLotes DESC;

-- RANKING DE VOLUMEN NETO Y FACTURACION POR CULTIVO Y PUERTO DE SALIDA

WITH resumen_cultivo_puerto AS (
    SELECT
        COALESCE(c.puertoSalida, 'SIN EMBARQUE ASIGNADO') AS puertoSalida,
        l.nombreCultivo,
        COUNT(DISTINCT liq.codigoLiquidacion) AS totalLiquidaciones,
        SUM(liq.pesoNetoPagable) AS pesoNetoTotalKg,
        SUM(liq.montoTotalPagar) AS montoTotalSoles
    FROM LIQUIDACION liq
    JOIN TICKET_ACOPIO ta ON liq.ticketAcopioID = ta.codigoTicket
    JOIN LOTE l ON ta.codigoLote = l.codigoLote
    LEFT JOIN PALLET_TICKET pt ON ta.codigoTicket = pt.ticketAcopioID
    LEFT JOIN CONTENEDOR_PALLET cp ON pt.palletID = cp.palletID
    LEFT JOIN CONTENEDOR c ON cp.contenedorID = c.contenedorID
    GROUP BY
        COALESCE(c.puertoSalida, 'SIN EMBARQUE ASIGNADO'),
        l.nombreCultivo
)
SELECT
    puertoSalida,
    nombreCultivo,
    totalLiquidaciones,
    ROUND(pesoNetoTotalKg, 2) AS pesoNetoTotalKg,
    ROUND(montoTotalSoles, 2) AS montoTotalSoles,
    RANK() OVER (PARTITION BY puertoSalida ORDER BY pesoNetoTotalKg DESC) AS rankingEnPuerto,
    ROUND(
        (pesoNetoTotalKg / NULLIF(SUM(pesoNetoTotalKg) OVER (PARTITION BY puertoSalida), 0)) * 100,
        2
    ) AS pctParticipacionKgEnPuerto
FROM resumen_cultivo_puerto
ORDER BY puertoSalida, rankingEnPuerto;

-- AUDITORIA DE TRATAMIENTOS Y VERIFICACION DE FECHA LIBERACION
SELECT
    tr.tratamientoID,
    l.codigoLote,
    l.nombreCultivo,
    pq.nombreComercial AS productoQuimico,
    tr.fechaAplicacion,
    tr.periodoCarenciaDias,
    tr.fechaLiberacionCosecha AS fechaLiberacionRegistrada,
    fnFechaLiberacionTratamiento(tr.fechaAplicacion, tr.periodoCarenciaDias) AS fechaLiberacionCalculada,
    CASE
        WHEN tr.fechaLiberacionCosecha = fnFechaLiberacionTratamiento(tr.fechaAplicacion, tr.periodoCarenciaDias)
            THEN 'OK - COINCIDE'
        ELSE 'REVISAR DIFERENCIA'
    END AS estadoCalculoCarencia
FROM TRATAMIENTO tr
JOIN LOTE l ON tr.codigoLote = l.codigoLote
JOIN PRODUCTO_QUIMICO pq ON tr.productoID = pq.productoID
ORDER BY tr.fechaAplicacion DESC, tr.tratamientoID;