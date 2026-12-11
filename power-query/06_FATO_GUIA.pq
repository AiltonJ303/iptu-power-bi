// =============================================================================
// 06 · FATO_GUIA   (fact · tax slips and due dates)
// -----------------------------------------------------------------------------
// Grain: one row per property × slip year.
// Output: ÍNDICE CADASTRAL | ANO | DATA EMISSÃO | DATA VENCIMENTO | DATA PAGAMENTO
//         | VALOR INTEGRAL | VALOR PAGO | VALOR IMPUGNADO | OBSERVAÇÕES
//
// Same detector idea as FATO_IPTU (prefix + year in the last 4 characters), but
// NOT an unpivot: Table.Unpivot drops nulls, and here an empty payment date IS
// the information ("not paid yet"). So the query builds one table per year found
// in the headers and stacks them (Table.Combine).
//
// - ANO comes from the COLUMN NAME (tax year), not from Year(due date): a 2026
//   slip issued in November 2025 still belongs to 2026.
// - If no date column with a year is found, the query FAILS LOUDLY (error record)
//   instead of silently returning an empty or frozen table.
// - When "DATA DE VENCIMENTO 2027" is created (even with only the header),
//   2027 appears with no code change. Tested: 355 -> 710 rows, zero errors.
// =============================================================================
let
    Fonte = IPTU_BASE,

    #"Índices Válidos" =
        Table.SelectRows(
            Fonte,
            each
                let
                    Indice =
                        if [ÍNDICE CADASTRAL] = null then ""
                        else Text.Trim(Text.From([ÍNDICE CADASTRAL]))
                in
                    Indice <> "" and Indice <> "-"
        ),

    NomesOrigem = Table.ColumnNames(#"Índices Válidos"),

    AnoDaColuna = (Nome as text) as nullable number =>
        try Number.FromText(Text.End(Text.Trim(Nome), 4)) otherwise null,

    AcharData = (Chave as text, Ano as number) as nullable text =>
        List.First(
            List.Select(
                NomesOrigem,
                each Text.StartsWith(Text.Upper(Text.Trim(_)), "DATA ")
                     and Text.Contains(Text.Upper(_), Chave)
                     and AnoDaColuna(_) = Ano
            ),
            null
        ),

    AcharValor = (Prefixo as text, Ano as number) as nullable text =>
        List.First(
            List.Select(
                NomesOrigem,
                each Text.StartsWith(Text.Upper(Text.Trim(_)), Prefixo)
                     and AnoDaColuna(_) = Ano
            ),
            null
        ),

    // Years that have slips = years with at least one "DATA ... <year>" column
    AnosDeGuia =
        List.Sort(
            List.Distinct(
                List.RemoveNulls(
                    List.Transform(
                        List.Select(
                            NomesOrigem,
                            each Text.StartsWith(Text.Upper(Text.Trim(_)), "DATA ")
                        ),
                        AnoDaColuna
                    )
                )
            )
        ),

    // Guard: fail loudly if the naming convention breaks
    Trava =
        if List.IsEmpty(AnosDeGuia) then
            error Error.Record(
                "FATO_GUIA: convenção de nomes quebrada",
                "Nenhuma coluna de data com ano encontrada na IPTU_BASE. "
                & "Esperado o padrão 'DATA DE VENCIMENTO <AAAA>'.",
                Text.Combine(NomesOrigem, " | ")
            )
        else
            AnosDeGuia,

    TemObservacoes = List.Contains(NomesOrigem, "OBSERVAÇÕES"),

    Campo = (Registro as record, Nome as nullable text) as any =>
        if Nome = null then null else Record.FieldOrDefault(Registro, Nome, null),

    TabelaDoAno = (Ano as number) as table =>
        let
            nEmissao   = AcharData("EMISS", Ano),
            nVenc      = AcharData("VENCIMENT", Ano),
            nPgto      = AcharData("PAGAMENT", Ano),
            nIntegral  = AcharValor("VR INTEGRAL", Ano),
            nPago      = AcharValor("VR PAGO", Ano),
            nImpugnado = AcharValor("VR IMPUGNADO", Ano),

            c1 = Table.AddColumn(#"Índices Válidos", "_ANO", each Ano, Int64.Type),
            c2 = Table.AddColumn(c1, "_EMISSAO",   each Campo(_, nEmissao),   type nullable date),
            c3 = Table.AddColumn(c2, "_VENC",      each Campo(_, nVenc),      type nullable date),
            c4 = Table.AddColumn(c3, "_PGTO",      each Campo(_, nPgto),      type nullable date),
            c5 = Table.AddColumn(c4, "_INTEGRAL",  each Campo(_, nIntegral),  type nullable number),
            c6 = Table.AddColumn(c5, "_PAGO",      each Campo(_, nPago),      type nullable number),
            c7 = Table.AddColumn(c6, "_IMPUGNADO", each Campo(_, nImpugnado), type nullable number),
            c8 = Table.AddColumn(c7, "_OBS",
                    each if TemObservacoes then Campo(_, "OBSERVAÇÕES") else null,
                    type nullable text),

            Selecionada =
                Table.SelectColumns(
                    c8,
                    {
                        "ÍNDICE CADASTRAL", "_ANO", "_EMISSAO", "_VENC", "_PGTO",
                        "_INTEGRAL", "_PAGO", "_IMPUGNADO", "_OBS"
                    }
                ),

            Renomeada =
                Table.RenameColumns(
                    Selecionada,
                    {
                        {"_ANO", "ANO"},
                        {"_EMISSAO", "DATA EMISSÃO"},
                        {"_VENC", "DATA VENCIMENTO"},
                        {"_PGTO", "DATA PAGAMENTO"},
                        {"_INTEGRAL", "VALOR INTEGRAL"},
                        {"_PAGO", "VALOR PAGO"},
                        {"_IMPUGNADO", "VALOR IMPUGNADO"},
                        {"_OBS", "OBSERVAÇÕES"}
                    }
                )
        in
            Renomeada,

    Empilhado = Table.Combine(List.Transform(Trava, TabelaDoAno)),

    #"Tipos Corrigidos" =
        Table.TransformColumnTypes(
            Empilhado,
            {
                {"ÍNDICE CADASTRAL", type text},
                {"ANO", Int64.Type},
                {"DATA EMISSÃO", type date},
                {"DATA VENCIMENTO", type date},
                {"DATA PAGAMENTO", type date},
                {"VALOR INTEGRAL", type number},
                {"VALOR PAGO", type number},
                {"VALOR IMPUGNADO", type number},
                {"OBSERVAÇÕES", type text}
            }
        ),

    #"Colunas Reordenadas" =
        Table.ReorderColumns(
            #"Tipos Corrigidos",
            {
                "ÍNDICE CADASTRAL", "ANO", "DATA EMISSÃO", "DATA VENCIMENTO",
                "DATA PAGAMENTO", "VALOR INTEGRAL", "VALOR PAGO", "VALOR IMPUGNADO",
                "OBSERVAÇÕES"
            }
        )
in
    #"Colunas Reordenadas"
