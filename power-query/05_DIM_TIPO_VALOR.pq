// =============================================================================
// 05 · DIM_TIPO_VALOR   (dimension · value types)
// -----------------------------------------------------------------------------
// A dimension "born from the fact": the value types are not typed anywhere,
// they are whatever is left in FATO_IPTU after the unpivot
// (VR IMPUGNADO, VR INTEGRAL, VR PAGO). A fourth type would appear by itself.
// =============================================================================
let
    Fonte = FATO_IPTU,

    #"Coluna Tipo Mantida" =
        Table.SelectColumns(
            Fonte,
            {"TIPO_VALOR"}
        ),

    #"Tipos Vazios Removidos" =
        Table.SelectRows(
            #"Coluna Tipo Mantida",
            each
                [TIPO_VALOR] <> null
                and Text.Trim([TIPO_VALOR]) <> ""
        ),

    #"Duplicatas Removidas" =
        Table.Distinct(
            #"Tipos Vazios Removidos"
        ),

    #"Tipos Ordenados" =
        Table.Sort(
            #"Duplicatas Removidas",
            {{"TIPO_VALOR", Order.Ascending}}
        )

in
    #"Tipos Ordenados"
