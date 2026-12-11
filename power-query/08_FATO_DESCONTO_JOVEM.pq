// =============================================================================
// 08 · FATO_DESCONTO_JOVEM   (fact · youth apprentice discount per month)
// -----------------------------------------------------------------------------
// Grain: one row per month × year.
// Output: MÊS | CNPJ | ÍNDICE CADASTRAL | ENDEREÇO | ANO | CONTRATADOS | SAL_1_4
//         | VALOR | MES_NUM
//
//   1. Fill down: the property data is typed only on the first row of the table
//   2. Drop the "Total de Desconto" row
//   3. Unpivot the year blocks, classify each column (CONTRATADOS / SAL_1_4 / VALOR)
//      and read the year from the last 4 characters of the header
//   4. "1/4 SAL.MÍNIMO 2024" is the wage used for 2025, so that block gets year + 1
//   5. Pivot back to one column per measure, add a month number for sorting
//
// Not related to the model by a relationship: the DAX uses TREATAS on ANO.
// =============================================================================
let
    Fonte = JOVENS,
    Preenchido = Table.FillDown(Fonte, {"CNPJ","ÍNDICE CADASTRAL","ENDEREÇO"}),
    SoMeses = Table.SelectRows(Preenchido,
        each [MÊS] <> null and [MÊS] <> "Total de Desconto"),
    Despivotado = Table.UnpivotOtherColumns(SoMeses,
        {"MÊS","CNPJ","ÍNDICE CADASTRAL","ENDEREÇO"}, "Coluna", "Num"),
    Tipo = Table.AddColumn(Despivotado, "Tipo",
        each if Text.StartsWith(Text.Trim([Coluna]),"CONTRATADOS") then "CONTRATADOS"
        else if Text.StartsWith(Text.Trim([Coluna]),"1/4") then "SAL_1_4"
        else "VALOR", type text),
    Ano = Table.AddColumn(Tipo, "ANO",
        each Number.From(Text.End(Text.Trim([Coluna]),4))
             + (if [Tipo] = "SAL_1_4" then 1 else 0), Int64.Type),
    Limpo = Table.RemoveColumns(Ano, {"Coluna"}),
    Pivotado = Table.Pivot(Limpo, {"CONTRATADOS","SAL_1_4","VALOR"}, "Tipo", "Num", List.Sum),
    MesNum = Table.AddColumn(Pivotado, "MES_NUM",
        each List.PositionOf(
            {"Janeiro","Fevereiro","Março","Abril","Maio","Junho",
             "Julho","Agosto","Setembro","Outubro","Novembro","Dezembro"},
            Text.Proper(Text.Trim([MÊS]))) + 1, Int64.Type),
    #"Tipo Alterado" = Table.TransformColumnTypes(MesNum,{{"VALOR", Currency.Type}, {"SAL_1_4", Currency.Type}, {"CONTRATADOS", Int64.Type}, {"MÊS", type text}})
in
    #"Tipo Alterado"
