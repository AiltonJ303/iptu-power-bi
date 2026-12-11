// =============================================================================
// 12 · Mapa ocupação   (map points of the occupancy-fee areas)
// -----------------------------------------------------------------------------
// One inner point per federal-land polygon (the polygons came from KML files;
// an inner point is a point guaranteed to fall inside the shape, used to place
// the marker). In production: a separate workbook on SharePoint. Here: the
// Excel table "PontosMapaTaxaOcupacao" in the fictitious workbook.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),
    PontosMapaTaxaOcupacao_Table = Fonte{[Item="PontosMapaTaxaOcupacao",Kind="Table"]}[Data],
    #"Tipo Alterado" = Table.TransformColumnTypes(PontosMapaTaxaOcupacao_Table,{{"id_poligono", type text}, {"nome", type text}, {"categoria", type text}, {"latitude", type number}, {"longitude", type number}, {"arquivo_origem", type text}, {"geometria_corrigida", type text}, {"ponto_interno_validado", type text}})
in
    #"Tipo Alterado"
