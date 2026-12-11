// =============================================================================
// 04 · FATO_IPTU   (fact · amounts in long format)
// -----------------------------------------------------------------------------
// Grain: one row per property × year × value type.
// Output columns: ÍNDICE CADASTRAL | ANO | TIPO_VALOR | VALOR
//
// The sheet has one column per year and type (VR INTEGRAL 2025, VR PAGO 2025...).
// Table.Unpivot turns those columns into rows ("turning the table on its side"),
// and the year is read from the LAST 4 CHARACTERS of the column name.
// Result: when the team adds "VR PAGO 2027", it loads with no code change.
//
// Value types: VR INTEGRAL (assessed), VR PAGO (paid), VR IMPUGNADO (under appeal).
// Table.Unpivot drops nulls, which is harmless for amounts.
// =============================================================================
let
    Fonte = IPTU_BASE,

    #"Índices Válidos" =
        Table.SelectRows(
            Fonte,
            each
                let
                    Ind =
                        if [ÍNDICE CADASTRAL] = null
                        then ""
                        else Text.Trim(Text.From([ÍNDICE CADASTRAL]))
                in
                    Ind <> ""
        ),

    // Detector: prefix + a 4-digit year at the end. No year is written by hand.
    ColunasFinanceiras =
        List.Select(
            Table.ColumnNames(#"Índices Válidos"),
            each
                (
                    Text.StartsWith(_, "VR INTEGRAL ")
                    or Text.StartsWith(_, "VR PAGO ")
                    or Text.StartsWith(_, "VR IMPUGNADO ")
                    or Text.StartsWith(_, "VR IMPGUNADO ")   // safety net for the old typo
                )
                and
                (
                    try Number.FromText(
                        Text.End(_, 4)
                    )
                    otherwise null
                ) <> null
        ),

    #"Colunas Necessárias Mantidas" =
        Table.SelectColumns(
            #"Índices Válidos",
            List.Combine({
                {"ÍNDICE CADASTRAL"},
                ColunasFinanceiras
            })
        ),

    #"Duplicatas Exatas Removidas" =
        Table.Distinct(
            #"Colunas Necessárias Mantidas"
        ),

    #"Colunas Financeiras Despivotadas" =
        Table.Unpivot(
            #"Duplicatas Exatas Removidas",
            ColunasFinanceiras,
            "ATRIBUTO",
            "VALOR"
        ),

    #"Ano Adicionado" =
        Table.AddColumn(
            #"Colunas Financeiras Despivotadas",
            "ANO",
            each
                Number.FromText(
                    Text.End([ATRIBUTO], 4)
                ),
            Int64.Type
        ),

    #"Tipo de Valor Adicionado" =
        Table.AddColumn(
            #"Ano Adicionado",
            "TIPO_VALOR",
            each
                Text.Replace(
                    Text.Trim(
                        Text.Start(
                            [ATRIBUTO],
                            Text.Length([ATRIBUTO]) - 4
                        )
                    ),
                    "IMPGUNADO",
                    "IMPUGNADO"
                ),
            type text
        ),

    #"Coluna Auxiliar Removida" =
        Table.RemoveColumns(
            #"Tipo de Valor Adicionado",
            {"ATRIBUTO"}
        ),

    #"Colunas Reordenadas" =
        Table.ReorderColumns(
            #"Coluna Auxiliar Removida",
            {
                "ÍNDICE CADASTRAL",
                "ANO",
                "TIPO_VALOR",
                "VALOR"
            }
        ),

    #"Tipos Finais Definidos" =
        Table.TransformColumnTypes(
            #"Colunas Reordenadas",
            {
                {"ÍNDICE CADASTRAL", type text},
                {"ANO", Int64.Type},
                {"TIPO_VALOR", type text},
                {"VALOR", type number}
            }
        ),

    #"Linhas Filtradas" = Table.SelectRows(#"Tipos Finais Definidos", each true)
in
    #"Linhas Filtradas"
