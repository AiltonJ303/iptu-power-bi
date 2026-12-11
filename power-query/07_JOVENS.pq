// =============================================================================
// 07 · JOVENS   (staging · load disabled)
// -----------------------------------------------------------------------------
// Reads the Excel TABLE "JOVENS" (youth apprentice discount program).
// Wide format: MÊS + one block per year (CONTRATADOS <year> · 1/4 SAL.MÍNIMO <year>
// · VALOR <year>), plus a "Total de Desconto" row at the bottom.
// The program grants a tax discount per apprentice hired:
//     discount = apprentices hired × 1/4 of the previous year's minimum wage
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),
    JOVENS_Table = Fonte{[Item="JOVENS", Kind="Table"]}[Data]
in
    JOVENS_Table
