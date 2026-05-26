SELECT
    'key'                  AS key,
    lines.po_number,
    lines.po_line_number,
    lines.po_line_id,
    lines.status,
    lines.unit_price,
    lines.item_number,
    lines.invoice_number,
    lines.uom,
    lines.quantity,
    lines.total_price,
    NULL                   AS created_by,
    NULL                   AS creation_date,
    NULL                   AS last_updated_by,
    NULL                   AS last_update_date,
    NULL                   AS instance_id,
    NULL                   AS otm_reference,
    lines.po_header_id,
    NULL                   AS line_id,
    NULL                   AS line_type,
    lines.cat_invoice_number,
    lines.original_item_price,
    lines.item_description,
    lines.asn_number,
    lines.reference_number AS reference_number,
    lines.invoice_id,
    lines.effective_provider_bu,
    lines.effective_receiver_bu,
    lines.leg,
    lines.to_header_number,
    lines.to_line_number
FROM
    (
        WITH bu_lookup AS (
            /******* Reusable BU lookup ********/
            SELECT
                bu_id,
                bu_name
            FROM
                fun_all_business_units_v
        ), po_dist AS (
            /******* Logical Receipt ********/
            SELECT DISTINCT
                aia.invoice_id,
                rsh.shipment_num                      AS asn_number,
                pla.po_line_id,
                pla.line_status                       AS status,
                pha.segment1                          AS po_number,
                pla.line_num                          AS po_line_number,
                msi.item_number,
                pla.item_description,
                nvl(aia.invoice_num, 'N/A')           AS cat_invoice_number,
                aia.invoice_num                       AS invoice_number,
                pla.uom_code                          AS uom,
                pla.unit_price                        AS original_item_price,
                MAX(cst.txn_unit_cost)                AS unit_price,
                pla.quantity,
                SUM(pla.quantity * cst.txn_unit_cost) AS total_price,
                pha.po_header_id,
                prov_bu.bu_name                       AS provider_bu,
                recv_bu.bu_name                       AS receiver_bu,
                -- Effective Provider BU
                CASE
                    WHEN prov_bu.bu_name LIKE '%EG03%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'AE01 Trading PS BU'
                    WHEN prov_bu.bu_name LIKE '%EG01%'
                         AND recv_bu.bu_name LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'AE11 FreeZone PP BU'
                    ELSE
                        prov_bu.bu_name
                END                                   AS effective_provider_bu,
                -- Effective Receiver BU
                CASE
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        recv_bu.bu_name
                END                                   AS effective_receiver_bu,
                -- LEG derivation
                CASE
                    WHEN prov_bu.bu_name LIKE '%EG03%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%AE01%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'Leg-2'
                    WHEN prov_bu.bu_name LIKE '%EG01%'
                         AND recv_bu.bu_name LIKE '%EG01%' THEN
                        'Leg-2'
                    WHEN prov_bu.bu_name = 'AE11 FreeZone PS BU'
                         AND recv_bu.bu_name = 'EG03 FZ Delta PS BU' THEN
                        'Leg-2'
                    WHEN recv_bu.bu_name LIKE '%EG01%'
                         AND ( prov_bu.bu_name LIKE '%EG03%'
                               OR prov_bu.bu_name LIKE '%FZ%'
                               OR upper(prov_bu.bu_name) LIKE '%FREEZONE%'
                               OR prov_bu.bu_name LIKE '%AE11%' ) THEN
                        'Leg-2'
                    ELSE
                        NULL
                END                                   AS leg,
                rsh.attribute20                       AS reference_number,
                NULL                                  AS to_header_number,
                NULL                                  to_line_number
            FROM
                     po_headers_all pha
                JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
                JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                                   AND pha.po_header_id = plla.po_header_id
                JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                                 AND pla.po_line_id = pda.po_line_id
                LEFT JOIN bu_lookup                    prov_bu ON prov_bu.bu_id = pha.prc_bu_id
                LEFT JOIN bu_lookup                    recv_bu ON recv_bu.bu_id = pha.req_bu_id
                LEFT JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                                    AND plla.ship_to_organization_id = msi.organization_id
                LEFT JOIN rcv_transactions             rt ON pda.po_distribution_id = rt.po_distribution_id
                                                 AND pla.po_line_id = rt.po_line_id
                                                 AND rt.po_line_location_id = plla.line_location_id
                                                 AND rt.transaction_type = 'DELIVER'
                LEFT JOIN rcv_shipment_lines           rsl ON rt.shipment_line_id = rsl.shipment_line_id
                LEFT JOIN rcv_shipment_headers         rsh ON rt.shipment_header_id = rsh.shipment_header_id
                                                      AND rsh.attribute20 IS NOT NULL
                LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                LEFT JOIN cst_transactions             ct ON ct.rcv_transaction_id = rt.transaction_id
                                                 AND ct.inventory_item_id = msi.inventory_item_id
                                                 AND ct.inventory_org_id = msi.organization_id
                                                 AND ct.accounting_status = 'F'
                LEFT JOIN cst_transaction_costs        cst ON cst.transaction_id = ct.transaction_id
                                                       AND cst.currency_code = 'USD'
                                                       AND cst.txn_unit_cost IS NOT NULL
                LEFT JOIN cst_cost_books_b             ccb ON cst.cost_book_id = ccb.cost_book_id
                                                  AND ct.cost_book_id = ccb.cost_book_id
                                                  AND ccb.cost_book_code = 'PRIMARY'
            WHERE
                rsh.attribute20 IS NOT NULL
                AND pha.document_status NOT IN ( 'OPEN', 'INCOMPLETE' )
                AND ( pha.last_update_date > :p_last_run_date
                      OR pla.last_update_date > :p_last_run_date
                      OR plla.last_update_date > :p_last_run_date
                      OR pda.last_update_date > :p_last_run_date
                      OR rt.last_update_date > :p_last_run_date
                      OR rsl.last_update_date > :p_last_run_date
                      OR rsh.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date
                      OR aid.last_update_date > :p_last_run_date
                      OR ct.last_update_date > :p_last_run_date
                      OR cst.last_update_date > :p_last_run_date
                      OR ccb.last_update_date > :p_last_run_date )
            GROUP BY
                aia.invoice_id,
                rsh.shipment_num,
                pha.po_header_id,
                pha.segment1,
                pla.line_num,
                pla.po_line_id,
                pla.line_status,
                pla.unit_price,
                msi.item_number,
                pla.item_description,
                aia.invoice_num,
                pla.uom_code,
                pla.quantity,
                prov_bu.bu_name,
                recv_bu.bu_name,
                rsh.attribute20
        ), inv_dist AS (
            /******* Mantrac OTM AP Charges (Invoice-matched) ********/
            SELECT
                aia.invoice_id,
                NULL                                              AS asn_number,
                aila.line_number                                  AS po_line_id,
                NULL                                              AS status,
                NULL                                              AS po_number,
                aila.line_number                                  AS po_line_number,
                NULL                                              AS item_number,
                aila.description                                  AS item_description,
                nvl(aia.invoice_num, 'N/A')                       AS cat_invoice_number,
                aia.invoice_num                                   AS invoice_number,
                NULL                                              AS uom,
                NULL                                              AS original_item_price,
                aila.amount                                       AS unit_price,
                nvl(aila.quantity_invoiced, 0)                    AS quantity,
                SUM(aila.amount * nvl(aila.quantity_invoiced, 1)) AS total_price,
                NULL                                              AS po_header_id,
                pd.provider_bu,
                pd.receiver_bu,
                pd.effective_provider_bu,
                pd.effective_receiver_bu,
                pd.leg,
                pd.reference_number                               AS reference_number,
                NULL                                              AS to_header_number,
                NULL                                              AS to_line_number
            FROM
                ap_invoice_lines_all         aila
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                                                 AND aila.line_type_lookup_code = 'ITEM'
                                                 AND aila.match_type = 'NOT_MATCHED'
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                LEFT JOIN (
                    SELECT DISTINCT
                        invoice_id,
                        provider_bu,
                        receiver_bu,
                        effective_provider_bu,
                        effective_receiver_bu,
                        leg,
                        reference_number
                    FROM
                        po_dist
                )                            pd ON pd.invoice_id = aia.invoice_id
            WHERE
                aia.invoice_id IN (
                    SELECT
                        invoice_id
                    FROM
                        po_dist
                )
            GROUP BY
                aia.invoice_id,
                aila.line_number,
                aila.description,
                nvl(aia.invoice_num, 'N/A'),
                aia.invoice_num,
                aila.amount,
                nvl(aila.quantity_invoiced, 0),
                pd.provider_bu,
                pd.receiver_bu,
                pd.effective_provider_bu,
                pd.effective_receiver_bu,
                pd.leg,
                pd.reference_number
        ), po_charges AS (
            /******* Mantrac PO Charges ********/
            SELECT DISTINCT
                aia.invoice_id,
                NULL                                       AS asn_number,
                pla.po_line_id,
                pla.line_status                            AS status,
                pha.segment1                               AS po_number,
                pla.line_num                               AS po_line_number,
                msi.item_number,
                pla.item_description,
                nvl(aia.invoice_num, 'N/A')                AS cat_invoice_number,
                aia.invoice_num                            AS invoice_number,
                pla.uom_code                               AS uom,
                pla.list_price                             AS original_item_price,--unit_price
                pla.list_price                             AS unit_price,--base_model_price
                pla.quantity,
                SUM(nvl(pla.quantity, 1) * pla.list_price) AS total_price,--base_model_price
                pha.po_header_id,
                prov_bu.bu_name                            AS provider_bu,
                recv_bu.bu_name                            AS receiver_bu,
                -- Effective Provider BU
                CASE
                    WHEN prov_bu.bu_name LIKE '%EG03%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'AE01 Trading PS BU'
                    WHEN prov_bu.bu_name LIKE '%EG01%'
                         AND recv_bu.bu_name LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'AE11 FreeZone PP BU'
                    ELSE
                        prov_bu.bu_name
                END                                        AS effective_provider_bu,
                -- Effective Receiver BU
                CASE
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        recv_bu.bu_name
                END                                        AS effective_receiver_bu,
                -- LEG derivation
                CASE
                    WHEN prov_bu.bu_name LIKE '%EG03%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%AE01%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE01%'
                         AND recv_bu.bu_name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN prov_bu.bu_name LIKE '%AE11%'
                         AND recv_bu.bu_name LIKE '%AE11%' THEN
                        'Leg-2'
                    WHEN prov_bu.bu_name LIKE '%EG01%'
                         AND recv_bu.bu_name LIKE '%EG01%' THEN
                        'Leg-2'
                    WHEN prov_bu.bu_name = 'AE11 FreeZone PS BU'
                         AND recv_bu.bu_name = 'EG03 FZ Delta PS BU' THEN
                        'Leg-2'
                    WHEN recv_bu.bu_name LIKE '%EG01%'
                         AND ( prov_bu.bu_name LIKE '%EG03%'
                               OR prov_bu.bu_name LIKE '%FZ%'
                               OR upper(prov_bu.bu_name) LIKE '%FREEZONE%'
                               OR prov_bu.bu_name LIKE '%AE11%' ) THEN
                        'Leg-2'
                    ELSE
                        NULL
                END                                        AS leg,
                pla.attribute2                             AS reference_number,
                NULL                                       AS to_header_number,
                NULL                                       AS to_line_number
            FROM
                     po_headers_all pha
                JOIN po_lines_all                 pla ON pha.po_header_id = pla.po_header_id
                JOIN po_line_locations_all        plla ON pla.po_line_id = plla.po_line_id
                                                   AND pha.po_header_id = plla.po_header_id
                JOIN po_distributions_all         pda ON pha.po_header_id = pda.po_header_id
                                                 AND pla.po_line_id = pda.po_line_id
                LEFT JOIN bu_lookup                    prov_bu ON prov_bu.bu_id = pha.prc_bu_id
                LEFT JOIN bu_lookup                    recv_bu ON recv_bu.bu_id = pha.req_bu_id
                LEFT JOIN egp_system_items_b           msi ON pla.item_id = msi.inventory_item_id
                                                    AND plla.ship_to_organization_id = msi.organization_id
                LEFT JOIN ap_invoice_lines_all         aila ON aila.po_distribution_id = pda.po_distribution_id
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
            WHERE
                pla.attribute2 IS NOT NULL
                AND pha.document_status NOT IN ( 'INCOMPLETE' )
                AND ( pha.last_update_date > :p_last_run_date
                      OR pla.last_update_date > :p_last_run_date
                      OR plla.last_update_date > :p_last_run_date
                      OR pda.last_update_date > :p_last_run_date
                      OR aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date
                      OR aid.last_update_date > :p_last_run_date )
            GROUP BY
                aia.invoice_id,
                pha.po_header_id,
                pha.segment1,
                pla.line_num,
                pla.po_line_id,
                pla.line_status,
                pla.list_price,--base_model_price,
                --pla.unit_price,
                msi.item_number,
                pla.item_description,
                aia.invoice_num,
                pla.uom_code,
                pla.quantity,
                prov_bu.bu_name,
                recv_bu.bu_name,
                pla.attribute2
        ), ap_service_charges AS (
            /******* Mantrac OTM AP Service Charges (Non-matched) ********/
            SELECT
                aia.invoice_id,
                NULL                                              AS asn_number,
                aila.line_number                                  AS po_line_id,
                NULL                                              AS status,
                NULL                                              AS po_number,
                aila.line_number                                  AS po_line_number,
                NULL                                              AS item_number,
                aila.description                                  AS item_description,
                nvl(aia.invoice_num, 'N/A')                       AS cat_invoice_number,
                aia.invoice_num                                   AS invoice_number,
                NULL                                              AS uom,
                NULL                                              AS original_item_price,
                aila.amount                                       AS unit_price,
                nvl(aila.quantity_invoiced, 0)                    AS quantity,
                SUM(aila.amount * nvl(aila.quantity_invoiced, 1)) AS total_price,
                NULL                                              AS po_header_id,
                ap_bu.bu_name                                     AS provider_bu,
                -- Receiver BU derived from Provider BU
                CASE
                    WHEN ap_bu.bu_name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%EG03%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%AE11%'
                         OR upper(ap_bu.bu_name) LIKE '%FREEZONE%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%EG01%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        NULL
                END                                               AS receiver_bu,
                -- Effective Provider BU
                CASE
                    WHEN ap_bu.bu_name LIKE '%AE11%'
                         OR upper(ap_bu.bu_name) LIKE '%FREEZONE%' THEN
                        'AE11 FreeZone PP BU'
                    WHEN ap_bu.bu_name LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    ELSE
                        ap_bu.bu_name
                END                                               AS effective_provider_bu,
                -- Effective Receiver BU
                CASE
                    WHEN ap_bu.bu_name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%EG03%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%AE11%'
                         OR upper(ap_bu.bu_name) LIKE '%FREEZONE%' THEN
                        'EG01 Mantrac PS BU'
                    WHEN ap_bu.bu_name LIKE '%EG01%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        NULL
                END                                               AS effective_receiver_bu,
                -- LEG derivation
                CASE
                    WHEN ap_bu.bu_name LIKE '%AE01%' THEN
                        'Leg-1'
                    WHEN ap_bu.bu_name LIKE '%EG03%' THEN
                        'Leg-2'
                    WHEN ap_bu.bu_name LIKE '%AE11%'
                         OR upper(ap_bu.bu_name) LIKE '%FREEZONE%' THEN
                        'Leg-2'
                    WHEN ap_bu.bu_name LIKE '%EG01%' THEN
                        'Leg-2'
                    ELSE
                        NULL
                END                                               AS leg,
                aila.attribute2                                   AS reference_number,
                NULL                                              AS to_header_number,
                NULL                                              AS to_line_number
            FROM
                ap_invoice_lines_all         aila
                LEFT JOIN ap_invoices_all              aia ON aila.invoice_id = aia.invoice_id
                                                 AND aila.line_type_lookup_code = 'ITEM'
                                                 AND aila.match_type = 'NOT_MATCHED'
                LEFT JOIN ap_invoice_distributions_all aid ON aila.invoice_id = aid.invoice_id
                                                              AND aila.line_number = aid.invoice_line_number
                                                              AND upper(aid.line_type_lookup_code) = 'ACCRUAL'
                LEFT JOIN bu_lookup                    ap_bu ON ap_bu.bu_id = aia.org_id
            WHERE
                aila.attribute2 IS NOT NULL
                AND ( aila.last_update_date > :p_last_run_date
                      OR aia.last_update_date > :p_last_run_date
                      OR aid.last_update_date > :p_last_run_date )
            GROUP BY
                aia.invoice_id,
                aila.line_number,
                aila.description,
                nvl(aia.invoice_num, 'N/A'),
                aia.invoice_num,
                aila.amount,
                nvl(aila.quantity_invoiced, 0),
                ap_bu.bu_name,
                aila.attribute2
        ), to_shipment AS (
            /******* TO Shipment ********/
            SELECT DISTINCT
                NULL                                 AS invoice_id,
                nvl(rsh.shipment_num, 'N/A')         AS asn_number,
                NULL                                 AS po_line_id,
                NULL                                 AS status,
                NULL                                 AS po_number,
                NULL                                 AS po_line_number,
                msi.item_number,
                msib.description                     AS item_description,
                NULL                                 AS cat_invoice_number,
                NULL                                 AS invoice_number,
                tol.QTY_UOM_CODE AS uom,
                NULL                                 AS original_item_price,
                ctc.UNIT_COST                            AS unit_price,
                tol.SHIPPED_QTY                                 AS quantity,
                nvl(ccdl.entered_currency_amount, 0) AS total_price,
                NULL                                 AS po_header_id,
      -- Provider BU from shipper_bu (the FZE side)
                shipper_bu.name                      AS provider_bu,
                -- Receiver BU from receiver_bu (the Parts DC side)
                receiver_bu.name                     AS receiver_bu,
                -- Effective Provider BU
                CASE
                    WHEN shipper_bu.name LIKE '%EG03%'
                         AND receiver_bu.name LIKE '%EG03%' THEN
                        'AE01 Trading PS BU'
                    WHEN shipper_bu.name LIKE '%EG01%'
                         AND receiver_bu.name LIKE '%EG01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN shipper_bu.name LIKE '%AE11%'
                         AND receiver_bu.name LIKE '%AE11%' THEN
                        'AE11 FreeZone PP BU'
                    ELSE
                        shipper_bu.name
                END                                  AS effective_provider_bu,
                -- Effective Receiver BU
                CASE
                    WHEN shipper_bu.name LIKE '%AE01%'
                         AND receiver_bu.name LIKE '%AE01%' THEN
                        'EG03 FZ Mantrac PS BU'
                    WHEN shipper_bu.name LIKE '%AE11%'
                         AND receiver_bu.name LIKE '%AE11%' THEN
                        'EG01 Mantrac PS BU'
                    ELSE
                        receiver_bu.name
                END                                  AS effective_receiver_bu,
                -- LEG derivation
                CASE
                    WHEN shipper_bu.name LIKE '%EG03%'
                         AND receiver_bu.name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN shipper_bu.name LIKE '%AE01%'
                         AND receiver_bu.name LIKE '%AE01%' THEN
                        'Leg-1'
                    WHEN shipper_bu.name LIKE '%AE01%'
                         AND receiver_bu.name LIKE '%EG03%' THEN
                        'Leg-1'
                    WHEN shipper_bu.name LIKE '%AE11%'
                         AND receiver_bu.name LIKE '%AE11%' THEN
                        'Leg-2'
                    WHEN shipper_bu.name LIKE '%EG01%'
                         AND receiver_bu.name LIKE '%EG01%' THEN
                        'Leg-2'
                    WHEN shipper_bu.name = 'AE11 FreeZone PS BU'
                         AND receiver_bu.name = 'EG03 FZ Delta PS BU' THEN
                        'Leg-2'
                    WHEN receiver_bu.name LIKE '%EG01%'
                         AND ( shipper_bu.name LIKE '%EG03%'
                               OR shipper_bu.name LIKE '%FZ%'
                               OR upper(shipper_bu.name) LIKE '%FREEZONE%'
                               OR shipper_bu.name LIKE '%AE11%' ) THEN
                        'Leg-2'
                    ELSE
                        NULL
                END                                  AS leg,
                wnd.attribute2                       AS reference_number,
                toh.header_number                    AS to_header_number,
                tol.line_number                      AS to_line_number
            FROM
                rcv_shipment_headers        rsh
                LEFT JOIN rcv_shipment_lines          rsl ON rsh.shipment_header_id = rsl.shipment_header_id
                --LEFT JOIN rcv_transactions            rt ON rsl.shipment_line_id = rt.shipment_line_id                                                 AND rt.transaction_type = 'RECEIVE'
                LEFT JOIN wsh_new_deliveries          wnd ON rsh.shipment_num = wnd.delivery_name
                LEFT JOIN inv_transfer_order_headers  toh ON rsl.transfer_order_header_id = toh.header_id
                LEFT JOIN inv_transfer_order_lines    tol ON rsl.transfer_order_line_id = tol.line_id
                                                          AND tol.header_id = toh.header_id
                LEFT JOIN egp_system_items_b          msi ON tol.inventory_item_id = msi.inventory_item_id
                                                    AND tol.source_organization_id = msi.organization_id
                LEFT JOIN egp_system_items_tl         msib ON msi.inventory_item_id = msib.inventory_item_id
                                                      AND msi.organization_id = msib.organization_id
                                                      AND msib.language = 'US'
                LEFT JOIN inv_org_parameters          provider_org ON tol.source_organization_id = provider_org.organization_id
                LEFT JOIN inv_org_parameters          receiver_org ON tol.destination_organization_id = receiver_org.organization_id
                LEFT JOIN hr_organization_units       receiver_bu ON receiver_org.business_unit_id = receiver_bu.organization_id
                LEFT JOIN hr_organization_units       shipper_bu ON provider_org.business_unit_id = shipper_bu.organization_id
                --LEFT JOIN cst_transactions            ct ON ct.rcv_transaction_id = rt.transaction_id
                  LEFT JOIN cst_cost_distributions      ccd ON ccd.transaction_number = toh.header_number
                                                        AND ccd.entity_code = 'INTRANSIT_INTERORG_TRANSFER'
                                                        AND ccd.cost_transaction_type = 'RECEIPT'--issue
                                                        AND ccd.base_currency_code = 'USD'
                LEFT JOIN cst_cost_distribution_lines ccdl ON ccd.distribution_id = ccdl.distribution_id
                                                              AND ccdl.dr_cr_sign = 'DR'
                                                              left join  cst_transaction_costs       ctc on ctc.transaction_id=ccd.transaction_id
            WHERE
                    1 = 1
               -- AND toh.header_number = '273109'
    --and receiver_org.organization_code LIKE '%DC%'
                --AND receiver_bu.name LIKE '%Parts%'
              --  AND shipper_bu.name = 'FZE'
                AND wnd.attribute2 IS NOT NULL
                AND ( rsh.last_update_date > :p_last_run_date
                      OR rsl.last_update_date > :p_last_run_date
                      --OR rt.last_update_date > :p_last_run_date
                      OR toh.last_update_date > :p_last_run_date
                      OR tol.last_update_date > :p_last_run_date
                      --OR ct.last_update_date > :p_last_run_date
                      OR ccd.last_update_date > :p_last_run_date
                      OR ccdl.last_update_date > :p_last_run_date )
        )
        -- Final UNION ALL across all 5 CTEs
        SELECT
            'Logical Receipt' AS source,
            invoice_id,
            asn_number,
            po_line_id,
            status,
            po_number,
            po_line_number,
            item_number,
            item_description,
            cat_invoice_number,
            invoice_number,
            uom,
            original_item_price,
            unit_price,
            quantity,
            total_price,
            po_header_id,
            provider_bu,
            receiver_bu,
            effective_provider_bu,
            effective_receiver_bu,
            leg,
            reference_number,
            to_header_number,
            to_line_number
        FROM
            po_dist
        UNION ALL
        SELECT
            'Mantrac OTM AP Charges' AS source,
            invoice_id,
            asn_number,
            po_line_id,
            status,
            po_number,
            po_line_number,
            item_number,
            item_description,
            cat_invoice_number,
            invoice_number,
            uom,
            original_item_price,
            unit_price,
            quantity,
            total_price,
            po_header_id,
            provider_bu,
            receiver_bu,
            effective_provider_bu,
            effective_receiver_bu,
            leg,
            reference_number,
            to_header_number,
            to_line_number
        FROM
            inv_dist
        UNION ALL
        SELECT
            'Mantrac PO Charges' AS source,
            invoice_id,
            asn_number,
            po_line_id,
            status,
            po_number,
            po_line_number,
            item_number,
            item_description,
            cat_invoice_number,
            invoice_number,
            uom,
            original_item_price,
            unit_price,
            quantity,
            total_price,
            po_header_id,
            provider_bu,
            receiver_bu,
            effective_provider_bu,
            effective_receiver_bu,
            leg,
            reference_number,
            to_header_number,
            to_line_number
        FROM
            po_charges
        UNION ALL
        SELECT
            'Mantrac OTM AP Charges' AS source,
            invoice_id,
            asn_number,
            po_line_id,
            status,
            po_number,
            po_line_number,
            item_number,
            item_description,
            cat_invoice_number,
            invoice_number,
            uom,
            original_item_price,
            unit_price,
            quantity,
            total_price,
            po_header_id,
            provider_bu,
            receiver_bu,
            effective_provider_bu,
            effective_receiver_bu,
            leg,
            reference_number,
            to_header_number,
            to_line_number
        FROM
            ap_service_charges
        UNION ALL
        SELECT
            'To Shipment' AS source,
            invoice_id,
            asn_number,
            po_line_id,
            status,
            po_number,
            po_line_number,
            item_number,
            item_description,
            cat_invoice_number,
            invoice_number,
            uom,
            original_item_price,
            unit_price,
            quantity,
            total_price,
            po_header_id,
            provider_bu,
            receiver_bu,
            effective_provider_bu,
            effective_receiver_bu,
            leg,
            reference_number,
            to_header_number,
            to_line_number
        FROM
            to_shipment
    ) lines
ORDER BY
    5,
    6,
    9