// =============================================================================
// 09 · STG_TAXA_OCUPACAO   (staging · occupancy fee on federal land)
// -----------------------------------------------------------------------------
// Occupancy fee ("taxa de ocupação") is charged by the federal government on
// properties built on federal land. Key: NÚMERO RIP (federal property registry).
//
// Reads the sheet "TAXA DE OCUPAÇÃO - REESTRUTURAD", removes the payment-slip
// number columns (COF ...) and types the columns.
//
// Two honest notes about this query:
//  - The year columns are listed by hand (VR PAGO 2023 ... 2026). Unlike the IPTU
//    queries, a new year here needs a manual edit. Next step would be the same
//    pattern detector used in FATO_IPTU.
//  - In production, the TOTAIS row was removed by comparing the 2026 total with a
//    fixed number. That breaks silently as soon as any amount changes, so this
//    public version removes it by STRUCTURE (a row without NÚMERO RIP), the same
//    rule used for the IPTU base.
//  - CENTRO DE CUSTO ("61.00.00.4908") is typed as TEXT from the start. Typed as a
//    whole number, it lost its dots under the Brazilian locale and turned into an
//    error under the US locale (found while testing with the fictitious data).
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),
    #"TAXA DE OCUPAÇÃO - REESTRUTURAD_Sheet" = Fonte{[Item="TAXA DE OCUPAÇÃO - REESTRUTURAD",Kind="Sheet"]}[Data],
    #"Cabeçalhos Promovidos" = Table.PromoteHeaders(#"TAXA DE OCUPAÇÃO - REESTRUTURAD_Sheet", [PromoteAllScalars=true]),
    #"Tipo Alterado" = Table.TransformColumnTypes(#"Cabeçalhos Promovidos",{{"ENDEREÇO", type text}, {"MUNICÍPIO", type text}, {"UF", type text}, {"MATRÍCULAS", type any}, {"PROPRIETÁRIA", type text}, {"LOCATÁRIA", type text}, {"ESTABELECIMENTO", Int64.Type}, {"CENTRO DE CUSTO", type text}, {"NÚMERO RIP", Int64.Type}, {"VR PAGO 2023", type number}, {"COF -2023", type text}, {"VR PAGO 2024", type number}, {"COF -2024", type text}, {"VR PAGO 2025", type number}, {"COF-2025", type text}, {"VR PAGO 2026", type number}, {"COF-2026", type any}}),
    // TOTAIS row and blank rows have no RIP number
    #"Linhas Filtradas" = Table.SelectRows(#"Tipo Alterado", each [NÚMERO RIP] <> null),
    #"Colunas Removidas" = Table.RemoveColumns(#"Linhas Filtradas",{"COF-2026", "COF-2025", "COF -2024", "COF -2023"}),
    #"Tipo Alterado1" = Table.TransformColumnTypes(#"Colunas Removidas",{{"NÚMERO RIP", type text}}),
    #"Texto em Maiúscula" = Table.TransformColumns(#"Tipo Alterado1",{{"MUNICÍPIO", Text.Upper, type text}}),
    #"Tipo Alterado2" = Table.TransformColumnTypes(#"Texto em Maiúscula",{{"CENTRO DE CUSTO", type text}, {"ESTABELECIMENTO", type text}})
in
    #"Tipo Alterado2"
