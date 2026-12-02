# 🌱 AgroTrazabilidad DB

Sistema de base de datos relacional en **MySQL** diseñado para gestionar y garantizar la **trazabilidad agroexportadora de extremo a extremo**.

---

## Descripción General

El modelo permite controlar el ciclo productivo y logístico de cultivos de agroexportación en el Perú, asegurando el cumplimiento fitosanitario, la calidad en planta de acopio y la liquidación transparente al productor.

### Módulos del Sistema

1. **Módulo A — Productores, Parcelas y Certificaciones:** Gestión de productores (individuales, cooperativas o proveedores directos), geolocalización poligonal de parcelas, lotes de cultivo y vigencia de certificaciones agrícolas.
2. **Módulo B — Inspección y Control Fitosanitario:** Registro de aplicaciones de productos químicos, cálculo automático de períodos de carencia y actas de inspección que habilitan o bloquean la cosecha.
3. **Módulo C — Acopio, Calidad y Liquidación:** Recepción en planta mediante tickets de acopio (peso bruto, tara y jabas), evaluación de descartes (plaga, deformidad, madurez) y cálculo del peso neto pagable por mercado (*Exportación* o *Mercado Nacional*).
4. **Módulo D — Empaque y Embarque:** Asignación de lotes acopiados hacia pallets trazables y consolidación en contenedores *reefer* con control de temperatura, naviera, estiba y puertos de origen/destino.

---

## Estructura del Repositorio

```text
agrotrazabilidad-db-main/
├── database/
│   ├── 01_schema.sql        # Creación de la BD, 18 tablas, restricciones e integridad referencial
│   ├── 02_seed.sql          # Datos de prueba realistas (productores, parcelas, lotes, embarques)
│   ├── 03_queries.sql       # Consultas analíticas, auditoría y trazabilidad inversa
│   ├── 04_views_procs.sql   # Vistas y procedimientos almacenados
│   ├── 05_functions.sql     # Funciones almacenadas para reglas de negocio y cálculos
│   └── 06_indexes.sql       # Índices compuestos y simples para optimización de consultas
├── docs/
│   └── prueba.docs          # Documentación complementaria
├── .gitignore
└── README.md
```
## Despligue
Ejecutar los scripts en el siguiente orden, guiarse por la enumeración:
- 01_schema.sql
- 02_seed.sql
- 03_queries.sql
- 04_views_procs.sql
- 05_functions.sql
- 06_indexes.sql 
