// =============================================================================
// 11 · MAPA   (map points of the IPTU properties · Azure Maps visual)
// -----------------------------------------------------------------------------
// In production the points lived in a separate workbook on SharePoint.
// Here they are the Excel table "TabelaPontosMapa" inside the fictitious workbook,
// with invented coordinates scattered around the fictitious cities.
// =============================================================================
let
    Fonte = Excel.Workbook(
        File.Contents(CaminhoArquivo),
        null,
        true
    ),

    TabelaPontosMapa_Table =
        Fonte{[Item="TabelaPontosMapa", Kind="Table"]}[Data],

    #"Tipo Alterado" =
        Table.TransformColumnTypes(
            TabelaPontosMapa_Table,
            {
                {"ID_PONTO", type text},
                {"DENOMINACAO", type text},
                {"LATITUDE", type number},
                {"LONGITUDE", type number}
            }
        )
in
    #"Tipo Alterado"
