USE agrotrazabilidad_db;
SET NAMES utf8mb4;

-- 1. AUDITORIA DE CERTIFICACIONES VENCIDAS O QUE ESTAN POR VENCER EN LOS PROXIMOS 30 DIAS
SELECT
    prod.dniRuc,
    prod.nombreRazonSocial AS Productor,
    p.codigoCatastralSunarp,
    c.nombreCertificacion,
    cp.fechaEmision,
    cp.fechaVencimiento,
    cp.estadoVigencia AS estadoRegistrado,
    CASE
        WHEN cp.fechaVencimiento < CURDATE() THEN 'VENCIDA'
        WHEN cp.fechaVencimiento BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY) THEN 'PROXIMO A VENCER'
        ELSE 'VIGENTE'
    END AS estadoAlertaCertificacion
FROM CERTIFICACION_PARCELA cp
JOIN PARCELA p ON cp.parcelaID = p.parcelaID
JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
JOIN CERTIFICACION c ON cp.certificacionID = c.certificacionID
WHERE cp.fechaVencimiento <= DATE_ADD(CURDATE(), INTERVAL 30 DAY)
ORDER BY cp.fechaVencimiento ASC;

-- 2. VALIDACION BLOQUEANTE DE COSECHA POR PERIODO DE CARENCIA
-- CORREGIDO: JOIN correcto usando ai.codigoLote = l.codigoLote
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
JOIN LOTE l ON ai.codigoLote = l.codigoLote
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN TRATAMIENTO t ON l.codigoLote = t.codigoLote
JOIN PRODUCTO_QUIMICO pq ON t.productoID = pq.productoID
WHERE ai.fechaCosechaPlanificada < t.fechaLiberacionCosecha
ORDER BY ai.codigoActa;

-- 3. CONSOLIDACION DE CONTENEDORES PROGRAMADOS PARA EMBARCARSE EN LA SEMANA ACTUAL
SELECT 
    c.contenedorID,
    c.naviera,
    c.puertoSalida,
    c.puertoDestino,
    c.temperaturaReefer,
    c.fechaEmbarque,
    COUNT(DISTINCT cp.palletID) AS totalPallets,
    COUNT(DISTINCT p.parcelaID) AS totalParcelas,
    COUNT(DISTINCT ta.nombreAsociacion) AS totalTiposAsociacion
FROM CONTENEDOR c
LEFT JOIN CONTENEDOR_PALLET cp ON c.contenedorID = cp.contenedorID
LEFT JOIN PALLET_TICKET pt ON cp.palletID = pt.palletID
LEFT JOIN TICKET_ACOPIO ta_acopio ON pt.ticketAcopioID = ta_acopio.codigoTicket
LEFT JOIN LOTE l ON ta_acopio.codigoLote = l.codigoLote
LEFT JOIN PARCELA p ON l.parcelaID = p.parcelaID
LEFT JOIN PRODUCTOR prod ON p.dniRucProductor = prod.dniRuc
LEFT JOIN TIPO_ASOCIACION ta ON prod.tipoAsociacionID = ta.asociacionID
WHERE YEARWEEK(c.fechaEmbarque, 1) = YEARWEEK(CURDATE(), 1)
GROUP BY 
    c.contenedorID, 
    c.naviera, 
    c.puertoSalida, 
    c.puertoDestino, 
    c.temperaturaReefer, 
    c.fechaEmbarque
ORDER BY c.fechaEmbarque DESC;

-- 4. RENDIMIENTO ESTIMADO VS VOLUMEN REAL ACOPIADO POR LOTE
-- CORREGIDO: p.codigoUbigeo en lugar de p.ubigeo + JOIN con UBIGEO
SELECT 
    l.codigoLote,
    l.nombreCultivo,
    p.codigoUbigeo,
    CONCAT(u.departamento, ' - ', u.provincia, ' - ', u.distrito) AS ubicacion,
    p.codigoCatastralSunarp,
    p.areaTotalHectareas,
    (l.rendimientoEstimado * 1000) AS Rendimiento_Estimado_Kg,
    COALESCE(SUM(t.pesoBruto - t.tara), 0.00) AS Volumen_Real_Acopiado_Kg,
    (COALESCE(SUM(t.pesoBruto - t.tara), 0.00) - (l.rendimientoEstimado * 1000)) AS Desviacion_Kg
FROM LOTE l
JOIN PARCELA p ON l.parcelaID = p.parcelaID
JOIN UBIGEO u ON p.codigoUbigeo = u.codigoUbigeo
LEFT JOIN TICKET_ACOPIO t ON l.codigoLote = t.codigoLote
GROUP BY 
    l.codigoLote,
    l.nombreCultivo,
    p.codigoUbigeo,
    u.departamento,
    u.provincia,
    u.distrito,
    p.codigoCatastralSunarp,
    p.areaTotalHectareas,
    l.rendimientoEstimado
ORDER BY l.nombreCultivo, Desviacion_Kg DESC;

-- 5. PROMEDIO MENSUAL DE DESCARTE POR CALIDAD POR PRODUCTOR Y CULTIVO
SELECT 
    DATE_FORMAT(t.fechaHoraRecepcion, '%Y-%m') AS Anio_Mes,
    prod.dniRuc,
    prod.nombreRazonSocial AS Productor,
    l.nombreCultivo,
    ROUND(AVG(cc.porcentajePlaga), 2) AS promedioPlaga,
    ROUND(AVG(cc.porcentajeDeformidad), 2) AS promedioDeformidad,
    ROUND(AVG(cc.porcentajeMadurez), 2) AS promedioMadurez,
    ROUND(AVG(cc.porcentajePlaga + cc.porcentajeDeformidad + cc.porcentajeMadurez), 2) AS promedioTotalDescarte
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
ORDER BY promedioTotalDescarte DESC;

-- 6. PRODUCTIVIDAD Y RESULTADOS POR INSPECTOR FITOSANITARIO
SELECT 
    i.inspectorID,
    i.nombresCompletos AS Inspector,
    i.licenciaAutorizacion AS licenciaSENASA,
    COUNT(ai.codigoActa) AS totalInspecciones,
    COALESCE(SUM(CASE WHEN ai.estadoHabilitadoCosecha = 1 THEN 1 ELSE 0 END), 0) AS lotesAprobadosHabilitados,
    COALESCE(SUM(CASE WHEN ai.estadoHabilitadoCosecha = 0 THEN 1 ELSE 0 END), 0) AS lotesRechazados
FROM INSPECTOR i
LEFT JOIN ACTA_INSPECCION ai ON i.inspectorID = ai.inspectorID
GROUP BY 
    i.inspectorID,
    i.nombresCompletos,
    i.licenciaAutorizacion
ORDER BY totalInspecciones DESC;

-- 7. TRAZABILIDAD COMPLETA DESDE EL CONTENEDOR HASTA EL PRODUCTOR Y PARCELA
-- CORREGIDO: par.codigoUbigeo en lugar de par.ubigeo + datos de UBIGEO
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
    par.codigoUbigeo,
    CONCAT(u.departamento, ' / ', u.distrito) AS origenGeografico,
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
JOIN UBIGEO u ON par.codigoUbigeo = u.codigoUbigeo
JOIN PRODUCTOR prod ON par.dniRucProductor = prod.dniRuc
JOIN TIPO_ASOCIACION tas ON prod.tipoAsociacionID = tas.asociacionID
ORDER BY c.contenedorID, pal.codigoTrazabilidad, ta.codigoTicket;

-- 8. DETECCION DE PALLETS QUE MEZCLAN MAS DE UN PRODUCTOR O MAS DE UN LOTE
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

-- 9. RANKING DE VOLUMEN NETO Y FACTURACION POR CULTIVO Y PUERTO DE SALIDA
-- CORREGIDO: Evita duplicar la liquidación cuando un ticket se reparte en varios pallets
WITH distribucion_ticket_puerto AS (
    SELECT
        liq.codigoLiquidacion,
        l.nombreCultivo,
        COALESCE(c.puertoSalida, 'SIN EMBARQUE ASIGNADO') AS puertoSalida,
        CASE 
            WHEN SUM(pt.cantidadFrutaAsignada) IS NULL THEN liq.pesoNetoPagable
            ELSE SUM(pt.cantidadFrutaAsignada)
        END AS kgAsignadosPuerto,
        CASE 
            WHEN SUM(pt.cantidadFrutaAsignada) IS NULL THEN liq.montoTotalPagar
            ELSE (SUM(pt.cantidadFrutaAsignada) / liq.pesoNetoPagable) * liq.montoTotalPagar
        END AS montoAsignadoPuerto
    FROM LIQUIDACION liq
    JOIN TICKET_ACOPIO ta ON liq.ticketAcopioID = ta.codigoTicket
    JOIN LOTE l ON ta.codigoLote = l.codigoLote
    LEFT JOIN PALLET_TICKET pt ON ta.codigoTicket = pt.ticketAcopioID
    LEFT JOIN CONTENEDOR_PALLET cp ON pt.palletID = cp.palletID
    LEFT JOIN CONTENEDOR c ON cp.contenedorID = c.contenedorID
    GROUP BY
        liq.codigoLiquidacion,
        l.nombreCultivo,
        liq.pesoNetoPagable,
        liq.montoTotalPagar,
        COALESCE(c.puertoSalida, 'SIN EMBARQUE ASIGNADO')
),
resumen_cultivo_puerto AS (
    SELECT
        puertoSalida,
        nombreCultivo,
        COUNT(DISTINCT codigoLiquidacion) AS totalLiquidaciones,
        SUM(kgAsignadosPuerto) AS pesoNetoTotalKg,
        SUM(montoAsignadoPuerto) AS montoTotalSoles
    FROM distribucion_ticket_puerto
    GROUP BY puertoSalida, nombreCultivo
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

-- 10. AUDITORIA DE TRATAMIENTOS Y VERIFICACION DE FECHA LIBERACION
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