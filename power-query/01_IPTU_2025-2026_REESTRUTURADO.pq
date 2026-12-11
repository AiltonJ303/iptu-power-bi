// =============================================================================
// 01 · IPTU_2025-2026 REESTRUTURADO   (staging · load disabled)
// -----------------------------------------------------------------------------
// The ONLY query that opens the IPTU sheet. Every other IPTU query starts from
// another query (Fonte = <query>), never from the file. Two queries reading the
// same file = two versions of the truth that drift apart (this happened once and
// silently doubled half of the KPI cards).
//
// What it does, in order:
//   1. Reads the sheet BASE_OFICIAL_IPTU and promotes headers
//   2. Cleans header names (trailing spaces, invisible characters)
//   3. Fixes two header typos: "PROPRIÉTARIO" and "IMPGUNADO". The second one used
//      to drop 4 years of appeal values without any error message.
//   4. Removes fully blank rows
//   5. Keeps columns with data PLUS every "cycle" column (DATA / VR / COF + year),
//      even if still empty, so next year's columns can be created in advance
//   6. Converts money columns (prefix "VR ") and date columns (prefix "DATA ")
//      found BY PATTERN: no column name for a specific year is written anywhere.
//      Money typed as text is read by its format: with a comma it is Brazilian
//      ("1.234,56"), without a comma the dot is the decimal ("617.38").
//      (Found while testing with the fictitious data: under the Brazilian locale,
//      a plain Number.From turned "617.38" into 61,738 without any error.)
//   7. Removes the TOTAL row by its STRUCTURE (no cadastral index AND no registry
//      number), never by a fixed value that changes every month
//
// Naming convention the sheet must follow:  VR <TYPE> <YEAR> · DATA DE <X> <YEAR>
// =============================================================================
let
    Fonte =
        Excel.Workbook(
            File.Contents(CaminhoArquivo),
            null,
            true
        ),
    BASE_OFICIAL_IPTU_Sheet = Fonte{[Item="BASE_OFICIAL_IPTU",Kind="Sheet"]}[Data],
    #"Cabeçalhos Promovidos" =
        Table.PromoteHeaders(
            BASE_OFICIAL_IPTU_Sheet,
            [PromoteAllScalars = true]
        ),
    #"Cabeçalhos Limpos" =
        Table.TransformColumnNames(
            #"Cabeçalhos Promovidos",
            each Text.Trim(Text.Clean(_))
        ),
    #"Cabeçalhos Corrigidos" =
        Table.RenameColumns(
            #"Cabeçalhos Limpos",
            {
                {"PROPRIÉTARIO REAL", "PROPRIETÁRIO REAL"}
            },
            MissingField.Ignore
        ),
    ColunasComErroDeDigitacao =
        List.Select(
            Table.ColumnNames(#"Cabeçalhos Corrigidos"),
            each Text.Contains(_, "IMPGUNADO")
        ),
    #"Impugnado Corrigido" =
        Table.RenameColumns(
            #"Cabeçalhos Corrigidos",
            List.Transform(
                ColunasComErroDeDigitacao,
                each {_, Text.Replace(_, "IMPGUNADO", "IMPUGNADO")}
            ),
            MissingField.Ignore
        ),

    #"Linhas em Branco Removidas" =
        Table.SelectRows(
            #"Impugnado Corrigido",
            each
                not List.IsEmpty(
                    List.RemoveMatchingItems(
                        Record.FieldValues(_),
                        {"", null}
                    )
                )
        ),
    ColunasComDados =
        List.Select(
            Table.ColumnNames(#"Linhas em Branco Removidas"),
            (NomeColuna) =>
                List.AnyTrue(
                    List.Transform(
                        Table.Column(
                            #"Linhas em Branco Removidas",
                            NomeColuna
                        ),
                        (Valor) =>
                            try
                                if Valor = null then
                                    false
                                else if Value.Is(Valor, type text) then
                                    Text.Trim(Valor) <> ""
                                else
                                    true
                            otherwise
                                true
                    )
                )
        ),

    // A "cycle" column follows <TYPE> <YEAR>. It is kept even when empty.
    EhColunaDeCiclo =
        (Nome as text) as logical =>
            let
                Texto  = Text.Trim(Nome),
                Maiusc = Text.Upper(Texto),
                Ano    = try Number.FromText(Text.End(Texto, 4)) otherwise null
            in
                Ano <> null
                and (
                    Text.StartsWith(Maiusc, "DATA ")
                    or Text.StartsWith(Maiusc, "VR ")
                    or Text.StartsWith(Maiusc, "COF ")
                ),
    ColunasDeCiclo =
        List.Select(
            Table.ColumnNames(#"Linhas em Branco Removidas"),
            EhColunaDeCiclo
        ),
    #"Colunas Mantidas" =
        Table.SelectColumns(
            #"Linhas em Branco Removidas",
            List.Distinct(ColunasComDados & ColunasDeCiclo)
        ),

    ColunasTextoDesejadas = {
        "MATRÍCULA(S)",
        "SITUAÇÃO",
        "ENDEREÇO DO IMÓVEL",
        "CIDADE",
        "UF",
        "ÍNDICE CADASTRAL",
        "PROPRIETÁRIO REAL",
        "CNPJ PROPRIETÁRIO REAL",
        "CNPJ CADASTRO PREFEITURA",
        "ESTABELECIMENTO PAGADOR",
        "OBSERVAÇÕES"
    },
    ColunasTextoExistentes =
        List.Intersect(
            {
                ColunasTextoDesejadas,
                Table.ColumnNames(#"Colunas Mantidas")
            }
        ),
    #"Tipos Cadastrais" =
        Table.TransformColumnTypes(
            #"Colunas Mantidas",
            List.Transform(
                ColunasTextoExistentes,
                each {_, type text}
            ),
            "pt-BR"
        ),

    // Money columns found by prefix. Native number stays as is; text is read by
    // its format (comma -> pt-BR, no comma -> en-US); anything else -> null.
    // One bad cell never breaks the refresh.
    ColunasFinanceiras =
        List.Select(
            Table.ColumnNames(#"Tipos Cadastrais"),
            each Text.StartsWith(
                Text.Upper(_),
                "VR "
            )
        ),
    #"Valores Financeiros Convertidos" =
        Table.TransformColumns(
            #"Tipos Cadastrais",
            List.Transform(
                ColunasFinanceiras,
                (NomeColuna) => {
                    NomeColuna,
                    each
                        if _ = null then
                            null
                        else if Value.Is(_, type number) then
                            _
                        else
                            let
                                TextoValor =
                                    Text.Trim(
                                        Text.Replace(
                                            Text.Replace(Text.From(_), "R$", ""),
                                            "$",
                                            ""
                                        )
                                    ),
                                Cultura =
                                    if Text.Contains(TextoValor, ",")
                                    then "pt-BR"
                                    else "en-US"
                            in
                                try Number.FromText(TextoValor, Cultura)
                                otherwise null,
                    type number
                }
            )
        ),

    // Date columns found by prefix. "-" (the team's "no date" marker) becomes null.
    ColunasData =
        List.Select(
            Table.ColumnNames(#"Valores Financeiros Convertidos"),
            each Text.StartsWith(
                Text.Upper(_),
                "DATA "
            )
        ),
    #"Datas Convertidas" =
        Table.TransformColumns(
            #"Valores Financeiros Convertidos",
            List.Transform(
                ColunasData,
                (NomeColuna) => {
                    NomeColuna,
                    each
                        if _ = null then
                            null
                        else
                            try Date.From(_)
                            otherwise
                                try Date.FromText(
                                    Text.Trim(Text.From(_)),
                                    [Culture = "pt-BR"]
                                )
                                otherwise null,
                    type date
                }
            )
        ),

    // TOTAL row = no cadastral index AND no registry number (identified by shape, not by value)
    #"Linha de Total Removida" =
        Table.SelectRows(
            #"Datas Convertidas",
            each
                let
                    ValorIndice =
                        Record.FieldOrDefault(_, "ÍNDICE CADASTRAL", null),
                    ValorMatricula =
                        Record.FieldOrDefault(_, "MATRÍCULA(S)", null),
                    Ind =
                        if ValorIndice = null
                        then ""
                        else Text.Trim(Text.From(ValorIndice)),
                    Mat =
                        if ValorMatricula = null
                        then ""
                        else Text.Trim(Text.From(ValorMatricula))
                in
                    not ( Ind = "" and Mat = "" )
        ),
    #"Linhas Filtradas" = Table.SelectRows(#"Linha de Total Removida", each true)
in
    #"Linhas Filtradas"
