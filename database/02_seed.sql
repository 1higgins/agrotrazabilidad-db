USE agrotrazabilidad_db;

-- Desactivar temporalmente verificación si se desea reiniciar, pero el orden respeta todas las FK
SET FOREIGN_KEY_CHECKS = 1;

-- =====================================================================
-- MODULO A: GESTION DE PRODUCTORES, PARCELAS Y CERTIFICACIONES
-- =====================================================================

-- 1. TIPO_ASOCIACION
INSERT INTO TIPO_ASOCIACION (asociacionID, nombreAsociacion) VALUES
(1, 'Socio de Cooperativa'),
(2, 'Independiente'),
(3, 'Proveedor Directo');

-- 2. BANCO
INSERT INTO BANCO (bancoID, nombreBanco) VALUES
(1, 'Banco de Crédito del Perú (BCP)'),
(2, 'BBVA Perú'),
(3, 'Interbank'),
(4, 'Agrobanco');

-- 3. PRODUCTOR (DNI: 8 dígitos | RUC: 11 dígitos | Teléfono: empieza con 9 y tiene 9 dígitos)
INSERT INTO PRODUCTOR (dniRuc, nombreRazonSocial, numeroTelefono, tipoAsociacionID, bancoID, numeroCuenta) VALUES
('45891234', 'Juan Carlos Quispe Mamani', '987654321', 1, 4, '0011-0458-91234001'),
('10712345678', 'Fundo Santa Rosa E.I.R.L.', '945123789', 3, 1, '191-24587963-0-12'),
('72345619', 'María Elena Huamán Condori', '912345678', 1, 2, '0011-0123-0200456789'),
('20601234567', 'Cooperativa Agraria Valle Verde Ltda.', '998877665', 1, 1, '193-99887766-0-45'),
('41239876', 'Roberto Carlos Mendoza Ríos', '963852741', 2, 3, '200-3004567891');

-- 4. UBIGEO (6 dígitos reales de zonas agroexportadoras del Perú)
INSERT INTO UBIGEO (codigoUbigeo, departamento, provincia, distrito) VALUES
('110101', 'Ica', 'Ica', 'Ica'),
('130101', 'La Libertad', 'Trujillo', 'Trujillo'),
('200701', 'Piura', 'Sullana', 'Sullana'),
('120301', 'Junín', 'Chanchamayo', 'Chanchamayo'),
('150601', 'Lima', 'Huaral', 'Huaral');

-- 5. PARCELA (Polígonos válidos SRID 4326 cerrados: primer punto = último punto)
INSERT INTO PARCELA (parcelaID, codigoCatastralSunarp, dniRucProductor, codigoUbigeo, sectorAgricola, areaTotalHectareas, coordenadaPoligonal) VALUES
(1, 'SUNARP-ICA-00101', '45891234', '110101', 'Valle de Villacurí - Sector A', 12.50,
 ST_GeomFromText('POLYGON((-14.0100 -75.7800, -14.0100 -75.7750, -14.0150 -75.7750, -14.0150 -75.7800, -14.0100 -75.7800))', 4326)),
(2, 'SUNARP-LAL-00205', '10712345678', '130101', 'Irrigación Chavimochic - Moche', 28.00,
 ST_GeomFromText('POLYGON((-8.1500 -78.9800, -8.1500 -78.9700, -8.1600 -78.9700, -8.1600 -78.9800, -8.1500 -78.9800))', 4326)),
(3, 'SUNARP-PIU-00312', '72345619', '200701', 'Valle del Chira - Cieneguillo', 8.75,
 ST_GeomFromText('POLYGON((-4.9100 -80.6500, -4.9100 -80.6450, -4.9150 -80.6450, -4.9150 -80.6500, -4.9100 -80.6500))', 4326)),
(4, 'SUNARP-JUN-00418', '20601234567', '120301', 'Sector Perené Alto', 15.20,
 ST_GeomFromText('POLYGON((-10.9500 -75.2300, -10.9500 -75.2250, -10.9550 -75.2250, -10.9550 -75.2300, -10.9500 -75.2300))', 4326)),
(5, 'SUNARP-LIM-00522', '41239876', '150601', 'Valle de Chancay - Irrigación La Esperanza', 6.40,
 ST_GeomFromText('POLYGON((-11.5500 -77.2200, -11.5500 -77.2150, -11.5550 -77.2150, -11.5550 -77.2200, -11.5500 -77.2200))', 4326));

-- 6. LOTE
INSERT INTO LOTE (codigoLote, parcelaID, nombreCultivo, fechaSiembra, rendimientoEstimado, edadPlantas) VALUES
(1, 1, 'Palta Hass', '2021-06-15', 18.50, 5),
(2, 2, 'Arándano Biloxi', '2023-03-10', 22.00, 3),
(3, 3, 'Mango Kent', '2019-09-20', 25.40, 7),
(4, 4, 'Café Arábica', '2020-11-05', 12.80, 6),
(5, 5, 'Palta Hass', '2022-04-12', 14.00, 4);

-- 7. CERTIFICACION
INSERT INTO CERTIFICACION (certificacionID, nombreCertificacion, entidadEmisora) VALUES
(1, 'GLOBALG.A.P. IFA v6', 'Control Union Certifications'),
(2, 'USDA Organic / EU Organic', 'Kiwa BCS Öko-Garantie'),
(3, 'Fair Trade (Comercio Justo)', 'FLOCERT'),
(4, 'Certificación Lugar de Producción SENASA', 'SENASA Perú');

-- 8. CERTIFICACION_PARCELA
-- Parcelas 1, 2, 3, 4 tienen certificaciones VIGENTES; Parcela 5 tiene una VENCIDA para probar rechazos
INSERT INTO CERTIFICACION_PARCELA (parcelaCertificacionID, certificacionID, parcelaID, fechaEmision, fechaVencimiento, estadoVigencia) VALUES
(1, 1, 1, '2026-01-15', '2027-01-14', 'VIGENTE'),
(2, 4, 1, '2026-02-01', '2027-01-31', 'VIGENTE'),
(3, 1, 2, '2026-03-01', '2027-02-28', 'VIGENTE'),
(4, 2, 2, '2026-03-01', '2027-02-28', 'VIGENTE'),
(5, 1, 3, '2026-04-10', '2027-04-09', 'VIGENTE'),
(6, 2, 4, '2026-01-20', '2027-01-19', 'VIGENTE'),
(7, 3, 4, '2026-01-20', '2027-01-19', 'VIGENTE'),
(8, 1, 5, '2025-05-01', '2026-04-30', 'VENCIDA');

-- =====================================================================
-- MODULO B: INSPECCION Y CONTROL FITOSANITARIO
-- =====================================================================

-- 9. INSPECTOR
INSERT INTO INSPECTOR (inspectorID, nombresCompletos, licenciaAutorizacion) VALUES
('INSP-001', 'Ing. Carlos Alberto Vargas Salazar', 'SENASA-LIC-2026-8841'),
('INSP-002', 'Ing. Lucía Fernanda Paredes Gamarra', 'SENASA-LIC-2026-9912'),
('INSP-003', 'Ing. Jorge Luis Tello Espinoza', 'SENASA-LIC-2026-7734');

-- 10. PRODUCTO_QUIMICO
INSERT INTO PRODUCTO_QUIMICO (productoID, nombreComercial, periodoCarenciaDias) VALUES
(1, 'Abamectina 1.8 EC (Acaricida)', 14),
(2, 'Azoxystrobin 250 SC (Fungicida)', 7),
(3, 'Spinosad 120 SC (Insecticida Orgánico)', 3),
(4, 'Imidacloprid 350 SC (Insecticida Sistémico)', 21);

-- 11. TRATAMIENTO (fechaLiberacionCosecha = fechaAplicacion + periodoCarenciaDias)
INSERT INTO TRATAMIENTO (tratamientoID, productoID, codigoLote, fechaAplicacion, fechaLiberacionCosecha, periodoCarenciaDias) VALUES
-- Lote 1: Aplicado 2026-10-01 + 14 días = 2026-10-15 (Libre para cosecha en noviembre)
(1, 1, 1, '2026-10-01', '2026-10-15', 14),
-- Lote 2: Aplicado 2026-10-25 + 3 días = 2026-10-28 (Libre para cosecha en noviembre)
(2, 3, 2, '2026-10-25', '2026-10-28', 3),
-- Lote 3: Aplicado 2026-11-10 + 21 días = 2026-12-01 (En carencia activa si se intenta cosechar el 2026-11-20)
(3, 4, 3, '2026-11-10', '2026-12-01', 21),
-- Lote 4: Aplicado 2026-09-15 + 7 días = 2026-09-22 (Libre)
(4, 2, 4, '2026-09-15', '2026-09-22', 7);

-- 12. ACTA_INSPECCION
-- Regla: si estadoHabilitadoCosecha = 0, observaciones es obligatorio y no vacío
INSERT INTO ACTA_INSPECCION (codigoActa, inspectorID, codigoLote, fechaInspeccion, fechaCosechaPlanificada, estadoHabilitadoCosecha, observaciones) VALUES
(1, 'INSP-001', 1, '2026-11-01', '2026-11-05', 1, 'Lote cumple carencia de Abamectina y certificaciones GLOBALG.A.P./SENASA vigentes.'),
(2, 'INSP-002', 2, '2026-11-02', '2026-11-06', 1, 'Arándano en óptimo estado fitosanitario y certificación orgánica vigente.'),
(3, 'INSP-003', 3, '2026-11-15', '2026-11-20', 0, 'RECHAZADO: Periodo de carencia vigente por aplicación de Imidacloprid hasta el 2026-12-01.'),
(4, 'INSP-003', 3, '2026-12-02', '2026-12-04', 1, 'Re-inspección aprobada tras cumplirse el periodo de carencia el 2026-12-01.'),
(5, 'INSP-001', 4, '2026-11-03', '2026-11-08', 1, 'Lote de café habilitado bajo normas Fair Trade y Orgánico.'),
(6, 'INSP-002', 5, '2026-11-04', '2026-11-10', 0, 'RECHAZADO: Certificación GLOBALG.A.P. de la parcela venció el 2026-04-30.');

-- =====================================================================
-- MODULO C: PROCESO DE ACOPIO, PESAJE Y CONTROL DE DESCARTE
-- =====================================================================

-- 13. TICKET_ACOPIO (Solo de lotes habilitados: 1, 2, 3 tras 02-dic, y 4)
INSERT INTO TICKET_ACOPIO (codigoTicket, codigoLote, transportistaID, fechaHoraRecepcion, cantidadJabas, pesoBruto, tara) VALUES
(1, 1, 'TRANS-ICA-01', '2026-11-05 08:30:00', 120, 2520.00, 120.00), -- Fruta sin tara: 2400.00 kg
(2, 1, 'TRANS-ICA-02', '2026-11-06 09:15:00', 100, 2100.00, 100.00), -- Fruta sin tara: 2000.00 kg
(3, 2, 'TRANS-LAL-01', '2026-11-06 10:45:00', 150, 1650.00, 150.00), -- Fruta sin tara: 1500.00 kg
(4, 4, 'TRANS-JUN-01', '2026-11-08 14:20:00', 80,  3280.00, 80.00),  -- Fruta sin tara: 3200.00 kg
(5, 3, 'TRANS-PIU-01', '2026-12-04 11:00:00', 140, 2940.00, 140.00); -- Fruta sin tara: 2800.00 kg

-- 14. CALIBRE
INSERT INTO CALIBRE (calibreID, nombreCultivo, descripcionCalibre) VALUES
(1, 'Palta Hass', 'Calibre 14-16 (Exportación Premium Europa/EE.UU.)'),
(2, 'Palta Hass', 'Calibre 20-22 (Exportación Estándar)'),
(3, 'Arándano Biloxi', 'Jumbo > 18mm (Exportación Asia/EE.UU.)'),
(4, 'Mango Kent', 'Calibre 7-9 (Exportación Aérea/Marítima)'),
(5, 'Café Arábica', 'Grano Oro Verde > 84 pts taza (Especialidad)');

-- 15. CONTROL_CALIDAD (Suma de porcentajes <= 100)
INSERT INTO CONTROL_CALIDAD (codigoCalidad, ticketAcopioID, porcentajePlaga, porcentajeDeformidad, porcentajeMadurez, calibreID) VALUES
-- Ticket 1: 2.00 + 1.50 + 1.50 = 5.00% descarte -> Peso Neto = 2400 * 0.95 = 2280.00 kg
(1, 1, 2.00, 1.50, 1.50, 1),
-- Ticket 2: 1.00 + 2.00 + 2.00 = 5.00% descarte -> Peso Neto = 2000 * 0.95 = 1900.00 kg
(2, 2, 1.00, 2.00, 2.00, 2),
-- Ticket 3: 0.50 + 1.00 + 0.50 = 2.00% descarte -> Peso Neto = 1500 * 0.98 = 1470.00 kg
(3, 3, 0.50, 1.00, 0.50, 3),
-- Ticket 4: 0.00 + 1.25 + 1.25 = 2.50% descarte -> Peso Neto = 3200 * 0.975 = 3120.00 kg
(4, 4, 0.00, 1.25, 1.25, 5),
-- Ticket 5: 1.50 + 1.50 + 1.00 = 4.00% descarte -> Peso Neto = 2800 * 0.96 = 2688.00 kg
(5, 5, 1.50, 1.50, 1.00, 4);

-- 16. ESTADO_LIQUIDACION
INSERT INTO ESTADO_LIQUIDACION (id, codigo, nombre) VALUES
(1, 'PENDIENTE', 'Pendiente de Aprobación'),
(2, 'APROBADA', 'Aprobada para Pago'),
(3, 'PAGADA', 'Liquidación Pagada al Productor'),
(4, 'OBSERVADA', 'Observada por Discrepancia de Calidad');

-- 17. LIQUIDACION
-- Valores consistentes con fnPesoNetoPagable(ticket) * tarifaPorKilo
INSERT INTO LIQUIDACION (codigoLiquidacion, ticketAcopioID, estadoLiquidacionID, pesoNetoPagable, tipoMercado, montoTotalPagar, tarifaPorKilo) VALUES
(1, 1, 3, 2280.00, 'Exportacion',      14820.00, 6.50),  -- 2280.00 * 6.50
(2, 2, 3, 1900.00, 'Exportacion',      11400.00, 6.00),  -- 1900.00 * 6.00
(3, 3, 2, 1470.00, 'Exportacion',      18375.00, 12.50), -- 1470.00 * 12.50
(4, 4, 2, 3120.00, 'Exportacion',      34320.00, 11.00), -- 3120.00 * 11.00
(5, 5, 1, 2688.00, 'Mercado Nacional', 10214.40, 3.80);  -- 2688.00 * 3.80

-- =====================================================================
-- MODULO D: PROCESAMIENTO, EMPAQUE (TRAZABILIDAD GS1) Y EMBARQUE
-- =====================================================================

-- 18. PALLET
INSERT INTO PALLET (palletID, codigoTrazabilidad, fechaEmpaque, pesoTotalKg) VALUES
(1, 'GS1-128-PE-20261107-0001', '2026-11-07 16:00:00', 2200.00),
(2, 'GS1-128-PE-20261107-0002', '2026-11-07 18:30:00', 1980.00),
(3, 'GS1-128-PE-20261108-0003', '2026-11-08 15:00:00', 1450.00),
(4, 'GS1-128-PE-20261110-0004', '2026-11-10 12:00:00', 3100.00);

-- 19. CONTENEDOR (puertoSalida <> puertoDestino | temperaturaReefer BETWEEN -5.00 AND 20.00)
INSERT INTO CONTENEDOR (contenedorID, naviera, puertoSalida, puertoDestino, fechaEmbarque, temperaturaReefer) VALUES
(1, 'COSCO Shipping Lines', 'Puerto de Chancay', 'Puerto de Shanghái', '2026-11-12', 5.50),
(2, 'Maersk Line', 'Puerto del Callao', 'Puerto de Róterdam', '2026-11-15', 6.00),
(3, 'MSC Mediterranean Shipping', 'Puerto del Callao', 'Puerto de Hamburgo', '2026-11-18', 14.00);

-- 20. PALLET_TICKET (Trazabilidad relacional hacia los tickets de acopio)
INSERT INTO PALLET_TICKET (palletTicketID, palletID, ticketAcopioID, cantidadFrutaAsignada) VALUES
(1, 1, 1, 2200.00),
(2, 2, 1, 80.00),   -- Remanente del Ticket 1 consolidado en Pallet 2
(3, 2, 2, 1900.00), -- Mezcla trazable de Ticket 1 + Ticket 2 en Pallet 2
(4, 3, 3, 1450.00),
(5, 4, 4, 3100.00);

-- 21. CONTENEDOR_PALLET (palletID es UNIQUE: un pallet solo va en un contenedor)
INSERT INTO CONTENEDOR_PALLET (contenedorPalletID, contenedorID, palletID, posicionEstiba, fechaConsolidacion) VALUES
(1, 1, 1, 'Fila-01-Nivel-1', '2026-11-11 09:00:00'),
(2, 1, 3, 'Fila-01-Nivel-2', '2026-11-11 09:30:00'),
(3, 2, 2, 'Fila-02-Nivel-1', '2026-11-14 14:15:00'),
(4, 3, 4, 'Fila-01-Nivel-1', '2026-11-17 10:00:00');
 