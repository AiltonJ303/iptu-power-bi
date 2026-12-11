// =============================================================================
// 10 · FATO_TAXA_OCUPACAO   (fact · occupancy fee paid per property per year)
// -----------------------------------------------------------------------------
// Grain: one row per RIP × year.
// Unpivots the "VR PAGO <year>" columns into ANO + VR_PAGO, keeping the
// registration columns. "VR PAGO 2025" -> ANO = 2025.
// Related to DIM_ANO[ANO] (one-to-many).
// =============================================================================
let
    Fonte = STG_TAXA_OCUPACAO,
    #"Colunas Não Dinâmicas" = Table.UnpivotOtherColumns(Fonte, {"ENDEREÇO", "MUNICÍPIO", "UF", "MATRÍCULAS", "PROPRIETÁRIA", "LOCATÁRIA", "ESTABELECIMENTO", "CENTRO DE CUSTO", "NÚMERO RIP"}, "Atributo", "Valor"),
    #"Colunas Renomeadas" = Table.RenameColumns(#"Colunas Não Dinâmicas",{{"Atributo", "ANO"}, {"Valor", "VR_PAGO"}}),
    #"Valor Substituído" = Table.ReplaceValue(#"Colunas Renomeadas","VR PAGO","",Replacer.ReplaceText,{"ANO"}),
    #"Tipo Alterado" = Table.TransformColumnTypes(#"Valor Substituído",{{"ANO", Int64.Type}})
in
    #"Tipo Alterado"
