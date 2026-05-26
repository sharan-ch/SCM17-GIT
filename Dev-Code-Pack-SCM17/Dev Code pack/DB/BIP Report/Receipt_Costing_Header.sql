SELECT
    'key'                              AS key,
    NULL                               otm_reference,
    NULL                               po_line_number,
    header.reference_number,
    header.otm_reference_creation_date otm_reference_creation_date,
    NULL                               item_description,
    NULL                               receipt_num,
    NULL                               reference_type,
    NULL                               cost_profile,
    NULL                               costed_date,
    NULL                               transaction_quantity,
    NULL                               transaction_uom,
    header.transaction_currency,
    NULL                               lookup_type,
    NULL                               cost_org_id,
    NULL                               cost_book_id,
    NULL                               valuation_structure_id,
    NULL                               valuation_unit_id,
    NULL                               created_by,
    NULL                               creation_date,
    NULL                               last_updated_by,
    NULL                               last_update_date,
    NULL                               instance_id,
    header.po_header_id                po_headers_id,
    header.provider_operating_unit,
    header.receiver_operating_unit,
    header.incoterms,
    header.amount,
    header.status,
    header.asn_number                  asn_no,
    header.cat_invoice_number,
    NULL                               otm_status,
    header.leg,
    header.rate_type                   rate_type,
    header.rate_date                   rate_date,
    header.invoice_id                  invoice_id,
    header.segment1                    segment1,
    header.CASE_ID
FROM
    (
        WITH po_hdr AS (
            SELECT DISTINCT
                aia.invoice_id,
                pha.segment1,
                rsh.attribute20                AS reference_number,--nvl(rsh.attribute20, pha.segment1)
                nvl(to_char(rsh.shipped_date, 'yyyy-MM-dd'),
                    '2025-01-01')              AS otm_reference_creation_date,
                SUM(
                    CASE
                        WHEN pha.currency_code = 'USD' THEN
                            (pla.quantity * pla.unit_price)
                        ELSE
                            nvl((pla.quantity * pla.unit_price), 0) * nvl(gdr.conversion_rate, 1)
                    END
                )                              AS amount,
                nvl(pha.document_status, 'NA') AS status,
                nvl(pha.currency_code, 'NA')   AS transaction_currency,
                pha.rate_type,
                pha.rate_date,
       -- hro_sold.name                      AS provider_operating_unit,
      --  hro_recv.name                      AS receiver_operating_unit,
                CASE
                    WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                         AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    ELSE
                        hro_sold.name
                END                            AS provider_operating_unit,
                CASE
                    WHEN hro_recv.name = 'AE01 Trading PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN hro_sold.name = 'AE01 Trading PS BU'
                         AND hro_recv.name = 'AE01 Trading PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    ELSE
                        hro_recv.name
                END                            AS receiver_operating_unit,
                CASE
                    WHEN (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%AE01%'
                         AND (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) NOT IN ( 'EG01 Mantrac PS BU' ) THEN
                        'Leg-1'
                    WHEN (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%EG03%'
                         OR (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%FREEZONE%'
                         OR (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%FZ%'
                         AND upper(hro_recv.name) LIKE '%EG01%' THEN
                        'Leg-2'
                    ELSE
                        'Unknown'
                END                            AS leg,
                nvl(at.name, 'NA')             AS incoterms,
                nvl(rsh.shipment_num, 'N/A')   AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')    AS cat_invoice_number,
                pha.po_header_id,
                rsh.attribute18                AS CASE_ID
            FROM
                     po_headers_all pha
                JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
                JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                                   AND pha.po_header_id = plla.po_header_id
                JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                                 AND pla.po_line_id = pda.po_line_id
                JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                               AND plla.ship_to_organization_id = msi.organization_id
                JOIN poz_suppliers                ps ON pha.vendor_id = ps.vendor_id
                JOIN poz_supplier_sites_all_m     ps_sites ON pha.vendor_site_id = ps_sites.vendor_site_id
                                                          AND ps.vendor_id = ps_sites.vendor_id
                JOIN hr_organization_units        org_bu_sold ON pla.prc_bu_id = org_bu_sold.organization_id
                JOIN inv_org_parameters           invp ON plla.ship_to_organization_id = invp.organization_id
                JOIN hr_organization_units        org_bu_recv ON invp.business_unit_id = org_bu_recv.organization_id
                LEFT JOIN hr_organization_units        hro_sold ON org_bu_sold.organization_id = hro_sold.organization_id
                LEFT JOIN hr_organization_units        hro_recv ON org_bu_recv.organization_id = hro_recv.organization_id
                JOIN ap_terms_tl                  at ON pha.terms_id = at.term_id
                                       AND language = 'US'
                LEFT JOIN rcv_transactions             rt ON pha.po_header_id = rt.po_header_id
                                                 AND pla.po_line_id = rt.po_line_id
                                                 AND rt.po_line_location_id = plla.line_location_id
                                                 AND rt.transaction_type = 'RECEIVE'
                LEFT JOIN rcv_shipment_headers         rsh ON rt.shipment_header_id = rsh.shipment_header_id
                                                      AND rsh.attribute20 IS NOT NULL
                LEFT JOIN rcv_shipment_lines           rsl ON rt.shipment_header_id = rsh.shipment_header_id
                                                    AND rt.shipment_line_id = rsl.shipment_line_id
                LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                                                       AND aila.inventory_item_id = msi.inventory_item_id
                                                       AND aila.po_line_id = pla.po_line_id
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                LEFT JOIN gl_daily_rates               gdr ON gdr.from_currency = pha.currency_code
                                                AND gdr.to_currency = 'USD'
                                                AND gdr.conversion_type = pha.rate_type
                                                AND gdr.conversion_date = trunc(pha.rate_date)
            WHERE
                    1 = 1
                AND pha.document_status NOT IN ( 'OPEN', 'INCOMPLETE' )
                AND rsh.attribute20 IS NOT NULL
		--Below Parameter added by Saranya on April 16 2026--
                AND ( pha.last_update_date > :p_last_run_date
                      OR pla.last_update_date > :p_last_run_date
                      OR plla.last_update_date > :p_last_run_date
                      OR pda.last_update_date > :p_last_run_date
                      OR rt.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date )
	
        --AND pha.segment1 IN ( 'EG01-P000140', 'EG01-P000181', 'AE01-P001085', 'AE01-P000922', 'AE01-P001055',                              'AE01-P000430', 'EG01-PO000011' )
       -- AND rsh.attribute20 IN ( 'UTFINV1234', '10012026001' )
            GROUP BY
                aia.invoice_id,
                pha.segment1,
                rsh.attribute20,
                nvl(to_char(rsh.shipped_date, 'yyyy-MM-dd'),
                    '2025-01-01'),
                gdr.conversion_rate,
                nvl(pha.document_status, 'NA'),
                nvl(pha.currency_code, 'NA'),
                pha.rate_type,
                pha.rate_date,
                hro_sold.name,
                hro_recv.name,
                nvl(at.name, 'NA'),
                nvl(rsh.shipment_num, 'N/A'),
                nvl(aia.invoice_num, 'N/A'),
                pha.po_header_id,
                rsh.attribute18
        ), po_charges AS (
            SELECT
                aia.invoice_id,
                pha.segment1,
                pla.attribute2                 AS reference_number,--nvl(pla.attribute2, pha.segment1)
                nvl(to_char(pha.creation_date, 'yyyy-MM-dd'),
                    '2025-01-01')              AS otm_reference_creation_date,
                SUM(
                    CASE
                        WHEN pha.currency_code = 'USD' THEN
                            pla.amount
                        ELSE
                            nvl(pla.amount, 0) * nvl(gdr.conversion_rate, 1)
                    END
                )                              AS amount,
                nvl(pha.document_status, 'NA') AS status,
                nvl(pha.currency_code, 'NA')   AS transaction_currency,
                pha.rate_type,
                pha.rate_date,
                CASE
                    WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                         AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    ELSE
                        hro_sold.name
                END                            AS provider_operating_unit,
                CASE
                    WHEN hro_recv.name = 'AE01 Trading PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN hro_sold.name = 'AE01 Trading PS BU'
                         AND hro_recv.name = 'AE01 Trading PS BU' THEN
                        'EG03 FZ Mantrac PS BU'
                    ELSE
                        hro_recv.name
                END                            AS receiver_operating_unit,
                CASE
                    WHEN (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%AE01%'
                         AND (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) NOT IN ( 'EG01 Mantrac PS BU' ) THEN
                        'Leg-1'
                    WHEN (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%EG03%'
                         OR (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%FREEZONE%'
                         OR (
                        CASE
                            WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                                'EG03 FZ Mantrac PS BU'
                            WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                                 AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                                'EG03 FZ Mantrac PS BU'
                            ELSE
                                hro_sold.name
                        END
                    ) LIKE '%FZ%'
                         AND upper(hro_recv.name) LIKE '%EG01%' THEN
                        'Leg-2'
                    ELSE
                        'Unknown'
                END                            AS leg,
                NULL                           AS incoterms,
                NULL                           AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')    AS cat_invoice_number,
                pha.po_header_id,
                NULL                           AS CASE_ID
            FROM
                     po_headers_all pha
                JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
                JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                                   AND pha.po_header_id = plla.po_header_id
                JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                                 AND pla.po_line_id = pda.po_line_id
                LEFT JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                                    AND plla.ship_to_organization_id = msi.organization_id
                JOIN hr_organization_units        org_bu_sold ON pla.prc_bu_id = org_bu_sold.organization_id
                JOIN inv_org_parameters           invp ON plla.ship_to_organization_id = invp.organization_id
                JOIN hr_organization_units        org_bu_recv ON invp.business_unit_id = org_bu_recv.organization_id
                LEFT JOIN hr_organization_units        hro_sold ON org_bu_sold.organization_id = hro_sold.organization_id
                LEFT JOIN hr_organization_units        hro_recv ON org_bu_recv.organization_id = hro_recv.organization_id
                LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ITEM'
                LEFT JOIN gl_daily_rates               gdr ON gdr.from_currency = pha.currency_code
                                                AND gdr.to_currency = 'USD'
                                                AND gdr.conversion_type = pha.rate_type
                                                AND gdr.conversion_date = trunc(pha.rate_date)
            WHERE
                pla.attribute2 IS NOT NULL
       -- AND pha.segment1 IN ( 'EG01-P000140', 'EG01-P000181', 'AE01-P001085', 'AE01-P000922', 'AE01-P001055',                              'AE01-P000430', 'EG01-PO000011' )
		--Below Parameter added by Saranya on April 16 2026--
                AND ( pha.last_update_date > :p_last_run_date
                      OR pla.last_update_date > :p_last_run_date
                      OR plla.last_update_date > :p_last_run_date
                      OR pda.last_update_date > :p_last_run_date
                      OR msi.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date
                      OR aid.last_update_date > :p_last_run_date )
            GROUP BY
                aia.invoice_id,
                pha.segment1,
                pla.attribute2,
                nvl(to_char(pha.creation_date, 'yyyy-MM-dd'),
                    '2025-01-01'),
                gdr.conversion_rate,
                nvl(pha.document_status, 'NA'),
                nvl(pha.currency_code, 'NA'),
                pha.rate_type,
                pha.rate_date,
                CASE
                        WHEN upper(hro_sold.name) LIKE '%EG01%' THEN
                            'EG03 FZ Mantrac PS BU'
                        WHEN hro_sold.name = 'EG01 Mantrac PS BU'
                             AND hro_recv.name = 'EG01 Mantrac PS BU' THEN
                            'EG03 FZ Mantrac PS BU'
                        ELSE
                            hro_sold.name
                END,
                CASE
                        WHEN hro_recv.name = 'AE01 Trading PS BU' THEN
                            'EG03 FZ Mantrac PS BU'
                        WHEN hro_sold.name = 'AE01 Trading PS BU'
                             AND hro_recv.name = 'AE01 Trading PS BU' THEN
                            'EG03 FZ Mantrac PS BU'
                        ELSE
                            hro_recv.name
                END,
                nvl(aia.invoice_num, 'N/A'),
                pha.po_header_id,
                hro_sold.name,
                hro_recv.name
        )
        SELECT
            *
        FROM
            po_hdr
        UNION
        SELECT
            *
        FROM
            po_charges
        ORDER BY
            3,
            11
    ) header


/*WITH po_hdr AS (
    SELECT DISTINCT --aia.invoice_id,
        nvl(rsh.attribute20, pha.segment1) AS reference_number,
  
        nvl(to_char(rsh.shipped_date, 'yyyy-MM-dd'),--shipped_date
            '2025-01-01')                  AS "otm reference creation date",
   
        SUM(
            CASE
                WHEN pha.currency_code = 'USD' THEN
                    (pla.quantity * pla.unit_price)-- nvl(aila.amount, 0)
                ELSE
                    nvl((pla.quantity * pla.unit_price), 0) * nvl(gdr.conversion_rate, 1)
            END
        )                                  AS amount,
        nvl(pha.document_status, 'NA')     AS status,
        nvl(pha.currency_code, 'NA')       AS transaction_currency,
        pha.rate_type,
        pha.rate_date,
        hro_sold.name                      AS provider_operating_unit,
        hro_recv.name                      AS receiver_operating_unit,
        nvl(at.name, 'NA')                 AS incoterms,
        nvl(rsh.shipment_num, 'N/A')       AS "ASN_NUMBER",
        nvl(aia.invoice_num, 'N/A')       AS cat_invoice_number,
        pha.po_header_id
    FROM
             po_headers_all pha
        JOIN po_lines_all             pla ON pha.po_header_id = pla.po_header_id
        JOIN po_line_locations_all    plla ON pla.po_line_id = plla.po_line_id
                                           AND pha.po_header_id = plla.po_header_id
        JOIN po_distributions_all     pda ON pha.po_header_id = pda.po_header_id
                                         AND pla.po_line_id = pda.po_line_id
        JOIN egp_system_items_b       msi ON pla.item_id = msi.inventory_item_id
                                       AND plla.ship_to_organization_id = msi.organization_id
        JOIN poz_suppliers            ps ON pha.vendor_id = ps.vendor_id
        JOIN poz_supplier_sites_all_m ps_sites ON pha.vendor_site_id = ps_sites.vendor_site_id
                                                  AND ps.vendor_id = ps_sites.vendor_id
        JOIN hr_organization_units    org_bu_sold ON pla.prc_bu_id = org_bu_sold.organization_id
        JOIN inv_org_parameters       invp ON plla.ship_to_organization_id = invp.organization_id
        JOIN hr_organization_units    org_bu_recv ON invp.business_unit_id = org_bu_recv.organization_id
        LEFT JOIN hr_organization_units    hro_sold ON org_bu_sold.organization_id = hro_sold.organization_id
        LEFT JOIN hr_organization_units    hro_recv ON org_bu_recv.organization_id = hro_recv.organization_id
        JOIN ap_terms_tl              at ON pha.terms_id = at.term_id
                               AND language = 'US'
                           
						 
        LEFT JOIN rcv_transactions         rt ON pha.po_header_id = rt.po_header_id
                                         AND pla.po_line_id = rt.po_line_id
    --ON ( pda.po_distribution_id = rt.po_distribution_id
                                       --OR pla.po_line_id = rt.po_line_id )
                                         AND rt.po_line_location_id = plla.line_location_id
                                         AND rt.transaction_type = 'RECEIVE'--'DELIVER'
        LEFT JOIN rcv_shipment_headers     rsh ON rt.shipment_header_id = rsh.shipment_header_id
                                              AND rsh.attribute20 IS NOT NULL
        LEFT JOIN rcv_shipment_lines       rsl ON rt.shipment_header_id = rsh.shipment_header_id
                                            AND rt.shipment_line_id = rsl.shipment_line_id
    
    
										  
       LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                                               AND aila.inventory_item_id = msi.inventory_item_id
                                               AND aila.po_line_id = pla.po_line_id
        LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
        LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                      AND aila.line_number = aid.invoice_line_number
                                                      AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                                                 
        LEFT JOIN gl_daily_rates           gdr ON gdr.from_currency = pha.currency_code
                                        AND gdr.to_currency = 'USD'
                                        AND gdr.conversion_type = pha.rate_type
                                        AND gdr.conversion_date = trunc(pha.rate_date)
    WHERE
            1 = 1
--AND pha.segment1 = 'AE01-P000430'
and pha.document_status not in ('OPEN','INCOMPLETE')
--AND pha.segment1 not IN ( 'EG01-P000140')
--and pha.segment1='EG01-P000181'
   --AND pha.segment1 IN ('AE01-P001055', 'AE01-P000430', 'EG01-PO000011' )-- 'AE01-P000203'
      -- AND pha.segment1 IN ( 'EG01-P000140', 'EG01-P000181', 'AE01-P001085', 'AE01-P000922' )
    GROUP BY --aia.invoice_id,
        nvl(rsh.attribute20, pha.segment1),
        nvl(to_char(rsh.shipped_date, 'yyyy-MM-dd'),
            '2025-01-01'),
        gdr.conversion_rate,
        nvl(pha.document_status, 'NA'),
        nvl(pha.currency_code, 'NA'),
        pha.rate_type,
        pha.rate_date,
        hro_sold.name,
        hro_recv.name,
        nvl(at.name, 'NA'),
        nvl(rsh.shipment_num, 'N/A'),
       nvl(aia.invoice_num, 'N/A'),
        pha.po_header_id
), po_charges AS (
    SELECT DISTINCT
        nvl(pla.attribute2, pha.segment1) AS reference_number,
        nvl(to_char(pha.creation_date, 'yyyy-MM-dd'),
            '2025-01-01')                 AS "otm reference creation date",
        SUM(
            CASE
                WHEN pha.currency_code = 'USD' THEN
                   pla.AMOUNT-- (pla.quantity * pla.unit_price)-- nvl(aila.amount, 0)
                ELSE
                    nvl(pla.AMOUNT,0)* nvl(gdr.conversion_rate, 1)--(pla.quantity * pla.unit_price), 0)
            END
        )                                 AS amount,
        nvl(pha.document_status, 'NA')    AS status,
        nvl(pha.currency_code, 'NA')      AS transaction_currency,
        pha.rate_type,
        pha.rate_date,
        hro_sold.name                     AS provider_operating_unit,
        hro_recv.name                     AS receiver_operating_unit,
        NULL                              AS incoterms,
        NULL                              AS "ASN_NUMBER",
        nvl(aia.invoice_num, 'N/A')   AS cat_invoice_number,
        pha.po_header_id
    FROM
             po_headers_all pha
        JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
        JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                           AND pha.po_header_id = plla.po_header_id
        JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                         AND pla.po_line_id = pda.po_line_id
        LEFT JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                            AND plla.ship_to_organization_id = msi.organization_id

											-- BU resolution
        JOIN hr_organization_units        org_bu_sold ON pla.prc_bu_id = org_bu_sold.organization_id
        JOIN inv_org_parameters           invp ON plla.ship_to_organization_id = invp.organization_id
        JOIN hr_organization_units        org_bu_recv ON invp.business_unit_id = org_bu_recv.organization_id
        LEFT JOIN hr_organization_units        hro_sold ON org_bu_sold.organization_id = hro_sold.organization_id
        LEFT JOIN hr_organization_units        hro_recv ON org_bu_recv.organization_id = hro_recv.organization_id
        LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
        LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
        LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                      AND aila.line_number = aid.invoice_line_number
                                                      AND upper(aid.line_type_lookup_code) = 'ITEM'
        LEFT JOIN gl_daily_rates               gdr ON gdr.from_currency = pha.currency_code
                                        AND gdr.to_currency = 'USD'
                                        AND gdr.conversion_type = pha.rate_type
                                        AND gdr.conversion_date = trunc(pha.rate_date)
    WHERE
            1 = 1
        AND pla.attribute2 IS NOT NULL
and pha.document_status not in ('OPEN','INCOMPLETE')
--AND pha.segment1 not IN ( 'EG01-P000140')
--and pha.document_status not in ('Incomplete')
       -- AND pha.segment1 IN ( 'EG01-P000140', 'EG01-P000181', 'AE01-P001085', 'AE01-P000922' )
    GROUP BY --aia.invoice_id,
        nvl(pla.attribute2, pha.segment1),
        nvl(to_char(pha.creation_date, 'yyyy-MM-dd'),
            '2025-01-01'),
        gdr.conversion_rate,
        nvl(pha.document_status, 'NA'),
        nvl(pha.currency_code, 'NA'),
        pha.rate_type,
        pha.rate_date,
        hro_sold.name,
        hro_recv.name,
    --nvl(at.name, 'NA'),
      nvl(aia.invoice_num, 'N/A'),
        pha.po_header_id
)
SELECT
    *
FROM
    po_hdr
UNION
SELECT
    *
FROM
    po_charges*/