SELECT
    'key'                    AS key,
    dis.po_shipment_number,
    dis.distribution_amount,
    dis.invoice_num,
    dis.invoice_line_number  inv_line_num,
    dis.invoice_line_id,
    dis.receipt_num,
    dis.receipt_transaction_id,
    dis.code_combination_id,
    dis.company_segment,
    dis.branch_segment,
    dis.costcenter_segment,
    dis.account_segment,
    dis.interco_segment,
    dis.future_segment1,
    dis.future_segment2,
    dis.shipment_number,
    dis.event_name,
    dis.inventory_id,
    dis.cost_distribution_id,
    dis.to_number,
    dis.to_line_number,
    NULL                     created_by,
    NULL                     creation_date,
    NULL                     last_updated_by,
    NULL                     last_update_date,
    NULL                     instance_id,
    dis.po_line_id           line_id,
    dis.po_header_id,
    dis.segment1,
    dis.otm_reference_number otm_reference,
    NULL                     distributions_id,
    NULL                     distribution_type,
    dis.otm_shipment_id,
    dis.asn_number,
    dis.receipt_line_num,
    dis.entered_amount,
    dis.accounted_amount,
    dis.entered_currency,
    dis.exchange_rate,
    dis.exchange_rate_date,
    dis.ledger_currency,
    dis.sold_to_branch,
    dis.sold_to_cc,
    NULL                     cost_cc_segments,
    dis.invoice_id           invoice_id,
    dis.coo,
    dis.hsn_code,
    dis.case_id
FROM
    (
        WITH po_dist AS (
            SELECT DISTINCT
                aia.invoice_id,
                nvl(rsh.shipment_num, 'N/A')            AS shipment_number,
                'PO Logical Receipt'                    AS event_name,
                nvl(msi.inventory_item_id, 0)           AS inventory_id,
                nvl(ccd.distribution_id, 0)             AS cost_distribution_id,
                nvl(pda.tax_exclusive_amount, 0)        AS distribution_amount,
                nvl(rsh.attribute19, 'N/A')             AS "OTM_SHIPMENT_ID",
                rsh.attribute20                         AS "OTM_REFERENCE_NUMBER",--nvl(rsh.attribute20, pha.segment1)
                nvl(rsh.shipment_num, 'N/A')            AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')             AS invoice_num,
                nvl(aila.line_number, 0)                AS invoice_line_number,
                nvl(aila.invoice_id, 0)                 AS invoice_line_id,
                nvl(rsh.receipt_num, 'N/A')             AS receipt_num,
                nvl(rsl.line_num, 0)                    AS receipt_line_num,
                nvl(rt.transaction_id, 0)               AS receipt_transaction_id,
                NULL                                    AS "TO_NUMBER",
                NULL                                    AS "TO_LINE_NUMBER",
                nvl(plla.shipment_num, 0)               AS po_shipment_number,
                nvl(ccdl.entered_currency_amount, 0)    AS entered_amount,
                nvl(pda.amount_billed, 0)               AS accounted_amount,
                nvl(pha.currency_code, 'N/A')           AS entered_currency,
                nvl(pha.rate, 0)                        AS exchange_rate,
                nvl(pha.rate_date, DATE '1900-01-01')   AS exchange_rate_date,
                nvl(gl.currency_code, 'N/A')            AS ledger_currency,
                nvl(org_bu_sold.name, 'N/A')            AS sold_to_branch,
                nvl(org_bu_recv.name, 'N/A')            AS sold_to_cc,
                nvl(gcc.segment1, 'N/A')                AS company_segment,
                nvl(gcc.segment4, 'N/A')                AS branch_segment,
                nvl(gcc.segment3, 'N/A')                AS costcenter_segment,
                nvl(gcc.segment2, 'N/A')                AS account_segment,
                nvl(gcc.segment5, 'N/A')                AS interco_segment,
                nvl(gcc.segment6, 'N/A')                AS future_segment1,
                nvl(gcc.segment7, 'N/A')                AS future_segment2,
                nvl(pha.po_header_id, 0)                AS po_header_id,
                nvl(pla.po_line_id, 0)                  AS po_line_id,
                nvl(pha.segment1, 'N/A')                AS segment1,
                gl.ledger_id,
                gcc.code_combination_id,
                nvl(plla.country_of_origin_code, 'N/A') AS coo,
                nvl(msi.attribute1, 'N/A')              AS hsn_code,   -- adjust attribute# to your HSN DFF mapping
                nvl(rsh.attribute18, 'N/A')             AS case_id
            FROM
                     po_headers_all pha
                JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
                JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                                   AND pha.po_header_id = plla.po_header_id
                JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                               AND plla.ship_to_organization_id = msi.organization_id
                JOIN hr_organization_units        org_bu_sold ON pla.prc_bu_id = org_bu_sold.organization_id
                JOIN inv_org_parameters           invp ON plla.ship_to_organization_id = invp.organization_id
                JOIN hr_organization_units        org_bu_recv ON invp.business_unit_id = org_bu_recv.organization_id
                JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                                 AND pla.po_line_id = pda.po_line_id
                JOIN fun_all_business_units_v     bu ON pha.prc_bu_id = bu.bu_id
                JOIN gl_ledgers                   gl ON bu.primary_ledger_id = gl.ledger_id
                LEFT JOIN rcv_transactions             rt ON ( pda.po_distribution_id = rt.po_distribution_id
                                                   AND pla.po_line_id = rt.po_line_id )
                                                 AND rt.po_line_location_id = plla.line_location_id
                                                 AND rt.transaction_type = 'DELIVER'
                LEFT JOIN rcv_shipment_lines           rsl ON rt.shipment_line_id = rsl.shipment_line_id
                LEFT JOIN rcv_shipment_headers         rsh ON rt.shipment_header_id = rsh.shipment_header_id
                                                      AND rsh.attribute20 IS NOT NULL
                LEFT JOIN inv_transfer_order_headers   toh ON toh.header_id = rsl.transfer_order_header_id
                LEFT JOIN inv_transfer_order_lines     tol ON tol.header_id = rsl.transfer_order_header_id
                                                          AND tol.line_id = rsl.transfer_order_line_id
                                                          AND tol.inventory_item_id = msi.inventory_item_id
                                                          AND tol.header_id = toh.header_id
                LEFT JOIN fos_source_event_doc_info    fos ON fos.source_document_id = rt.po_line_location_id
                                                           AND fos.inventory_item_id = msi.inventory_item_id
                LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                LEFT JOIN cst_cost_distributions       ccd ON ccd.transaction_number = pha.segment1
                                                        AND ccd.ledger_id = gl.ledger_id
                                                        AND ccd.cost_transaction_type = 'ISSUE'
                                                        AND ccd.inventory_item_id = msi.inventory_item_id
                LEFT JOIN cst_cost_distribution_lines  ccdl ON ccd.distribution_id = ccdl.distribution_id
                                                              AND ccdl.dr_cr_sign = 'CR'
                                                              AND ccdl.accounting_line_type = 'INTER_ORGANIZATION_GAIN_LOSS'
                LEFT JOIN xla_distribution_links       xdl ON xdl.source_distribution_id_num_1 = ccdl.distribution_line_id
                LEFT JOIN xla_ae_lines                 xal ON xal.ae_header_id = xdl.ae_header_id
                                              AND xal.ledger_id = gl.ledger_id
                                              AND xal.accounting_class_code = 'INTER_ORGANIZATION_GAIN_LOSS'
                JOIN gl_code_combinations         gcc ON gcc.code_combination_id = xal.code_combination_id
            WHERE
                    1 = 1
                AND msi.item_number IS NOT NULL
                AND pha.document_status NOT IN ( 'OPEN', 'INCOMPLETE' )
                --and pha.segment1='AE01-P000922'
                                AND ( pda.last_update_date > :p_last_run_date
                      OR rt.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR ccd.last_update_date > :p_last_run_date
                      OR ccdl.last_update_date > :p_last_run_date
                      OR xal.last_update_date > :p_last_run_date )
        ), inv_dist AS (
            SELECT
                aia.invoice_id,
                NULL                               AS shipment_number,
                'CAT AP Invoice'                   AS event_name,
                nvl(aila.inventory_item_id, NULL)  AS inventory_id,
                NULL                               AS cost_distribution_id,
                nvl(aila.amount, 0)                AS distribution_amount,
                NULL                               AS "OTM_SHIPMENT_ID",
                pd.otm_reference_number            AS "OTM_REFERENCE_NUMBER",
                NULL                               AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')        AS invoice_num,
                nvl(aila.line_number, 0)           AS invoice_line_number,
                nvl(aila.invoice_id, 0)            AS invoice_line_id,
                NULL                               AS receipt_num,
                NULL                               AS receipt_line_num,
                NULL                               AS receipt_transaction_id,
                NULL                               AS "TO_NUMBER",
                NULL                               AS "TO_LINE_NUMBER",
                NULL                               AS po_shipment_number,
                nvl(aila.amount, 0)                AS entered_amount,
                NULL                               AS accounted_amount,
                NULL                               AS entered_currency,
                NULL                               AS exchange_rate,
                NULL                               AS exchange_rate_date,
                NULL                               AS ledger_currency,
                pd.sold_to_branch                  AS sold_to_branch,
                pd.sold_to_cc                      AS sold_to_cc,
                nvl(gcc.segment1, 'N/A')           AS company_segment,
                nvl(gcc.segment4, 'N/A')           AS branch_segment,
                nvl(gcc.segment3, 'N/A')           AS costcenter_segment,
                nvl(gcc.segment2, 'N/A')           AS account_segment,
                nvl(gcc.segment5, 'N/A')           AS interco_segment,
                nvl(gcc.segment6, 'N/A')           AS future_segment1,
                nvl(gcc.segment7, 'N/A')           AS future_segment2,
                aia.invoice_id                     AS po_header_id,
                aila.line_number                   AS po_line_id,
                NULL                               AS segment1,
                NULL                               AS ledger_id,
                gcc.code_combination_id,
      
        -- No RCV_SHIPMENT_HEADERS join in inv_dist; COO/HSN from invoice line DFF if available
                nvl(aila.country_of_supply, 'N/A') AS coo,      -- remap to correct DFF attribute for COO
                NULL                               AS hsn_code, -- remap to correct DFF attribute for HSN
                NULL                               AS case_id   -- no shipment header in this CTE

            FROM
                ap_invoice_lines_all         aila
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                                                 AND line_type_lookup_code = 'ITEM'
                                                 AND aila.match_type = 'NOT_MATCHED'
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                LEFT JOIN gl_code_combinations         gcc ON gcc.code_combination_id = accts_pay_code_combination_id
                LEFT JOIN (
                    SELECT DISTINCT
                        invoice_id,
                        sold_to_branch,
                        sold_to_cc,
                       -- effective_provider_bu,
                       -- effective_receiver_bu,
                        --leg,
                        otm_reference_number
                    FROM
                        po_dist
                )                            pd ON pd.invoice_id = aia.invoice_id
            WHERE
                    1 = 1
                AND aia.invoice_id IN (
                    SELECT
                        invoice_id
                    FROM
                        po_dist
                )
        ), po_charges AS (
            SELECT DISTINCT
                aia.invoice_id,
                NULL                                    AS shipment_number,
                'Mantrac Service PO Charges'            AS event_name,
                nvl(msi.inventory_item_id, NULL)        AS inventory_id,
                NULL                                    AS cost_distribution_id,
                NULL                                    AS distribution_amount,
                NULL                                    AS "OTM_SHIPMENT_ID",
                nvl(pla.attribute2, 'N/A')              AS "OTM_REFERENCE_NUMBER",
                NULL                                    AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')             AS invoice_num,
                nvl(aila.line_number, 0)                AS invoice_line_number,
                nvl(aila.invoice_id, 0)                 AS invoice_line_id,
                NULL                                    AS receipt_num,
                NULL                                    AS receipt_line_num,
                NULL                                    AS receipt_transaction_id,
                NULL                                    AS "TO_NUMBER",
                NULL                                    AS "TO_LINE_NUMBER",
                NULL                                    AS po_shipment_number,
                nvl(pla.quantity * pla.unit_price, 0)   AS entered_amount,
                nvl(pda.amount_billed, 0)               AS accounted_amount,
                nvl(pha.currency_code, 'N/A')           AS entered_currency,
                nvl(pha.rate, 0)                        AS exchange_rate,
                nvl(pha.rate_date, DATE '1900-01-01')   AS exchange_rate_date,
                NULL                                    AS ledger_currency,
                provider_bu.name                        AS sold_to_branch,
                receiver_bu.name                        AS sold_to_cc,
                nvl(gcc.segment1, 'N/A')                AS company_segment,
                nvl(gcc.segment4, 'N/A')                AS branch_segment,
                nvl(gcc.segment3, 'N/A')                AS costcenter_segment,
                nvl(gcc.segment2, 'N/A')                AS account_segment,
                nvl(gcc.segment5, 'N/A')                AS interco_segment,
                nvl(gcc.segment6, 'N/A')                AS future_segment1,
                nvl(gcc.segment7, 'N/A')                AS future_segment2,
                nvl(pha.po_header_id, 0)                AS po_header_id,
                nvl(pla.po_line_id, 0)                  AS po_line_id,
                nvl(pha.segment1, 'N/A')                AS segment1,
                NULL                                    AS ledger_id,
                gcc.code_combination_id,
      
        -- Service PO — no item master or shipment header; use PO line DFF if mapped
                nvl(plla.country_of_origin_code, 'N/A') AS coo,      -- remap attribute# per your PO line DFF for COO
                nvl(msi.attribute1, 'N/A')              AS hsn_code, -- remap attribute# per your PO line DFF for HSN  nvl(pla.attribute4, 'N/A') 
                NULL                                    AS case_id   -- no RCV_SHIPMENT_HEADERS in this CTE

            FROM
                     po_headers_all pha
                JOIN po_lines_all          pla ON pha.po_header_id = pla.po_header_id
                LEFT JOIN po_line_locations_all plla ON pla.po_line_id = plla.po_line_id
                                                        AND pha.po_header_id = plla.po_header_id
                LEFT JOIN po_distributions_all  pda ON pha.po_header_id = pda.po_header_id
                                                      AND pla.po_line_id = pda.po_line_id
                LEFT JOIN egp_system_items_b    msi ON pla.item_id = msi.inventory_item_id
                                                    AND plla.ship_to_organization_id = msi.organization_id
                LEFT JOIN ap_invoice_lines_all  aila ON aila.po_line_id = pla.po_line_id
                LEFT JOIN ap_invoices_all       aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN hr_organization_units provider_bu ON pla.prc_bu_id = provider_bu.organization_id
                LEFT JOIN inv_org_parameters    invp ON plla.ship_to_organization_id = invp.organization_id
                LEFT JOIN hr_organization_units receiver_bu ON invp.business_unit_id = receiver_bu.organization_id
                LEFT JOIN gl_code_combinations  gcc ON pda.code_combination_id = gcc.code_combination_id
            WHERE
                    1 = 1
                   and pla.attribute2 IS NOT NULL
                AND pha.document_status NOT IN ( 'INCOMPLETE' )
                --and pha.segment1='AE01-P000922'
                AND ( pha.last_update_date > :p_last_run_date
                      OR pla.last_update_date > :p_last_run_date
                      OR plla.last_update_date > :p_last_run_date
                      OR pda.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date )
                AND pla.attribute2 IS NOT NULL
        ), ap_service_charges AS (
            SELECT DISTINCT
                aia.invoice_id,
                NULL                               AS shipment_number,
                'Mantrac Service AP Charges'       AS event_name,
                nvl(msi.inventory_item_id, 0)      AS inventory_id,
                NULL                               AS cost_distribution_id,
                aila.amount                        AS distribution_amount,
                NULL                               AS "OTM_SHIPMENT_ID",
                aila.attribute2                    AS "OTM_REFERENCE_NUMBER",
                NULL                               AS "ASN_NUMBER",
                nvl(aia.invoice_num, 'N/A')        AS invoice_num,
                nvl(aila.line_number, 0)           AS invoice_line_number,
                nvl(aila.invoice_id, 0)            AS invoice_line_id,
                NULL                               AS receipt_num,
                NULL                               AS receipt_line_num,
                NULL                               AS receipt_transaction_id,
                NULL                               AS "TO_NUMBER",
                NULL                               AS "TO_LINE_NUMBER",
                NULL                               AS po_shipment_number,
                NULL                               AS entered_amount,
                NULL                               AS accounted_amount,
                NULL                               AS entered_currency,
                NULL                               AS exchange_rate,
                NULL                               AS exchange_rate_date,
                NULL                               AS ledger_currency,
                bu.bu_name                         AS sold_to_branch,
               /* CASE
                    WHEN upper(bu.bu_name) LIKE '%UTF%' THEN
                        'Leg-1'
                    WHEN upper(bu.bu_name) LIKE '%FZE%' THEN
                        'Leg-2'
                    ELSE
                        'Unknown'
                END  */
                CASE
                    WHEN bu.bu_name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN bu.bu_name LIKE '%EG03%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN bu.bu_name LIKE '%AE11%'
                         OR upper(bu.bu_name) LIKE '%FREEZONE%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN bu.bu_name LIKE '%EG01%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        NULL
                END                                AS sold_to_cc,
                nvl(gcc.segment1, 'N/A')           AS company_segment,
                nvl(gcc.segment4, 'N/A')           AS branch_segment,
                nvl(gcc.segment3, 'N/A')           AS costcenter_segment,
                nvl(gcc.segment2, 'N/A')           AS account_segment,
                nvl(gcc.segment5, 'N/A')           AS interco_segment,
                nvl(gcc.segment6, 'N/A')           AS future_segment1,
                nvl(gcc.segment7, 'N/A')           AS future_segment2,
                NULL                               AS po_header_id,
                NULL                               AS po_line_id,
                NULL                               AS segment1,
                NULL                               AS ledger_id,
                gcc.code_combination_id,
      
        -- Service AP — no shipment header; COO/HSN from AP invoice line DFF
                nvl(aila.country_of_supply, 'N/A') AS coo,      -- remap to your COO DFF attribute
                NULL                               AS hsn_code, -- remap to your HSN DFF attribute -- nvl(aila.attribute1, 'N/A') 
                NULL                               AS case_id   -- no RCV_SHIPMENT_HEADERS in this CTE

            FROM
                     ap_invoices_all aia
                INNER JOIN ap_invoice_lines_all         aila ON aia.invoice_id = aila.invoice_id
                LEFT JOIN egp_system_items_b           msi ON aila.inventory_item_id = msi.inventory_item_id
                                                    AND aila.org_id = msi.organization_id
                INNER JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                               AND aila.line_number = aid.invoice_line_number
                                                               AND upper(aid.line_type_lookup_code) = 'ITEM'
                INNER JOIN gl_code_combinations         gcc ON aid.dist_code_combination_id = gcc.code_combination_id
                                                       AND gcc.enabled_flag = 'Y'
                INNER JOIN fun_all_business_units_v     bu ON aia.org_id = bu.bu_id
            WHERE
                    1 = 1
                AND aila.attribute2 IS NOT NULL
                AND ( aia.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aid.last_update_date > :p_last_run_date )
        ), to_shipment AS (
            SELECT DISTINCT
                NULL                                   AS invoice_id,
                nvl(rsh.shipment_num, 'N/A')           AS shipment_number,
                'TO Shipment'                          AS event_name,
                nvl(msi.inventory_item_id, 0)          AS inventory_id,
                nvl(ccd.distribution_id, 0)            AS cost_distribution_id,
                NULL                                   AS distribution_amount,
                nvl(wnd.attribute1, 'N/A')             AS "OTM_SHIPMENT_ID",
                nvl(wnd.attribute2, 'N/A')             AS "OTM_REFERENCE_NUMBER",
                nvl(rsh.shipment_num, 'N/A')           AS "ASN_NUMBER",
                NULL                                   AS invoice_num,
                NULL                                   AS invoice_line_number,
                NULL                                   AS invoice_line_id,
                nvl(rsh.receipt_num, 'N/A')            AS receipt_num,
                nvl(rsl.line_num, 0)                   AS receipt_line_num,
                nvl(ccd.transaction_id, 0)             AS receipt_transaction_id,
                nvl(toh.header_number, 0)              AS "TO_NUMBER",
                tol.line_number                        AS "TO_LINE_NUMBER",
                NULL                                   AS po_shipment_number,
                nvl(ccdl.entered_currency_amount, 0)   AS entered_amount,
                ccdl.entered_currency_amount           AS accounted_amount,
                tol.CURRENCY_CODE                                AS entered_currency,
                NULL                                   AS exchange_rate,
                NULL                                   AS exchange_rate_date,
                NULL                                   AS ledger_currency,
                shipper_bu.name                        AS sold_to_branch,
                receiver_bu.name                       AS sold_to_cc,
                nvl(gcc.segment1, 'N/A')               AS company_segment,
                nvl(gcc.segment4, 'N/A')               AS branch_segment,
                nvl(gcc.segment3, 'N/A')               AS costcenter_segment,
                nvl(gcc.segment2, 'N/A')               AS account_segment,
                nvl(gcc.segment5, 'N/A')               AS interco_segment,
                nvl(gcc.segment6, 'N/A')               AS future_segment1,
                nvl(gcc.segment7, 'N/A')               AS future_segment2,
                NULL                                   AS po_header_id,
                NULL                                   AS po_line_id,
                NULL                                   AS segment1,
                NULL                                   AS ledger_id,
                gcc.code_combination_id,
                nvl(rsl.country_of_origin_code, 'N/A') AS coo,
                nvl(msi.attribute1, 'N/A')             AS hsn_code,  -- adjust attribute# to your HSN DFF mapping
                nvl(rsh.attribute18, 'N/A')            AS case_id
            FROM
                rcv_shipment_headers        rsh
                LEFT JOIN rcv_shipment_lines          rsl ON rsh.shipment_header_id = rsl.shipment_header_id
               -- LEFT JOIN rcv_transactions            rt ON rsl.shipment_line_id = rt.shipment_line_id
                                                -- AND rt.transaction_type = 'RECEIVE'
                LEFT JOIN inv_transfer_order_headers  toh ON rsl.transfer_order_header_id = toh.header_id
                LEFT JOIN inv_transfer_order_lines    tol ON rsl.transfer_order_line_id = tol.line_id
                                                          AND tol.header_id = toh.header_id
                LEFT JOIN wsh_new_deliveries          wnd ON rsh.shipment_num = wnd.delivery_name
                LEFT JOIN egp_system_items_b          msi ON --rt.organization_id = msi.organization_id AND 
                 rsl.item_id = msi.inventory_item_id
                                                    AND rsh.organization_id = msi.organization_id
                LEFT JOIN inv_org_parameters          provider_org ON tol.source_organization_id = provider_org.organization_id
                LEFT JOIN inv_org_parameters          receiver_org ON tol.destination_organization_id = receiver_org.organization_id
                LEFT JOIN hr_organization_units       receiver_bu ON receiver_org.business_unit_id = receiver_bu.organization_id
                LEFT JOIN hr_organization_units       shipper_bu ON provider_org.business_unit_id = shipper_bu.organization_id
               -- LEFT JOIN cst_transactions            ct ON ct.rcv_transaction_id = rt.transaction_id
                LEFT JOIN cst_cost_distributions      ccd ON ccd.transaction_number = toh.header_number
                                                        AND ccd.entity_code = 'INTRANSIT_INTERORG_TRANSFER'
                                                        AND ccd.cost_transaction_type = 'ISSUE'--'RECEIPT'--issue
                                                        AND ccd.base_currency_code = 'USD'
                LEFT JOIN cst_cost_distribution_lines ccdl ON ccd.distribution_id = ccdl.distribution_id
                                                              AND ccdl.dr_cr_sign = 'DR'--'CR'-- AND ccdl.accounting_line_type = 'INTERCOMPANY_AR'
                LEFT JOIN gl_code_combinations        gcc ON ccdl.sla_code_combination_id = gcc.code_combination_id
            WHERE
                    1 = 1
                AND wnd.attribute2 IS NOT NULL
    --AND toh.header_number = '273109'
      --  AND receiver_org.organization_code LIKE '%DC%'
      --  AND receiver_bu.name LIKE '%Parts%'
       -- AND shipper_bu.name = 'FZE'
          --      AND rsh.attribute20 IS NOT NULL
      --  AND rt.transaction_date >= sysdate - 30
       -- AND gcc.enabled_flag = 'Y'
           --     AND ccdl.entered_currency_amount IS NOT NULL
                AND ( rsh.last_update_date > :p_last_run_date
                      OR rsl.last_update_date > :p_last_run_date
                     -- OR rt.last_update_date > :p_last_run_date
                      --OR ct.last_update_date > :p_last_run_date
                      OR ccd.last_update_date > :p_last_run_date
                      OR ccdl.last_update_date > :p_last_run_date )
        )
        SELECT
            *
        FROM
            po_dist
        UNION
        SELECT
            *
        FROM
            inv_dist
        UNION
        SELECT
            *
        FROM
            po_charges
        UNION
        SELECT
            *
        FROM
            ap_service_charges
        UNION
        SELECT
            *
        FROM
            to_shipment
    ) dis
ORDER BY
    3,
    33,
    34