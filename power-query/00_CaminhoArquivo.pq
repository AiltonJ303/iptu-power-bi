// =============================================================================
// 00 · CaminhoArquivo  (parameter)
// -----------------------------------------------------------------------------
// Full path of the fictitious workbook on YOUR computer. Every query that reads
// the file uses this parameter, so the source is set in one place only.
// In production the file lived on SharePoint and was read with Web.Contents();
// for this repository it is read locally with File.Contents().
//
// How to create it in Power BI Desktop:
//   Home > Transform data > Manage Parameters > New
//   Name: CaminhoArquivo · Type: Text · Current value: the path below
// =============================================================================
"C:\Users\<your-user>\Downloads\iptu-power-bi\data\IMPOSTOS_FICTICIO.xlsx"
    meta [IsParameterQuery = true, Type = "Text", IsParameterQueryRequired = true]
