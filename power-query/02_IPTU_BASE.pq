// =============================================================================
// 02 · IPTU_BASE   (prepared base · feeds every IPTU table)
// -----------------------------------------------------------------------------
// Starts from the staging query, never from the file (one source rule).
//
//   1. Cleans header names again (safety net) and fixes the owner typo
//   2. Removes blank rows
//   3. Trims, cleans and UPPER-CASES the registration text columns.
//      This matters: the 10 "company-paid vs tenant-paid" measures depend on
//      SITUAÇÃO being exactly "ALUGADO PARA TERCEIROS" (no trailing space,
//      no lower case).
//   4. Standardizes city names: abbreviations and spelling variants become one
//      name, so a city is not split in two in the visuals.
//
// The city list below matches the FICTITIOUS data in /data. In production the
// same function held the real abbreviations used by the team.
// =============================================================================
let

    Fonte = #"IPTU_2025-2026 REESTRUTURADO",

    #"Cabeçalhos Padronizados" =
        Table.TransformColumnNames(
            Fonte,
            each Text.Trim(Text.Clean(_))
        ),

    #"Cabeçalhos Corrigidos" =
        Table.RenameColumns(
            #"Cabeçalhos Padronizados",
            {
                {"PROPRIÉTARIO REAL", "PROPRIETÁRIO REAL"}
            },
            MissingField.Ignore
        ),

    #"Linhas em Branco Removidas" =
        Table.SelectRows(
            #"Cabeçalhos Corrigidos",
            each
                not List.IsEmpty(
                    List.RemoveMatchingItems(
                        Record.FieldValues(_),
                        {"", null}
                    )
                )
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
        "ESTABELECIMENTO PAGADOR"
    },

    ColunasTextoExistentes =
        List.Intersect({
            ColunasTextoDesejadas,
            Table.ColumnNames(#"Linhas em Branco Removidas")
        }),

    #"Textos Padronizados" =
        Table.TransformColumns(
            #"Linhas em Branco Removidas",
            List.Transform(
                ColunasTextoExistentes,
                (Coluna) => {
                    Coluna,
                    each
                        if _ = null then
                            null
                        else
                            Text.Upper(
                                Text.Clean(
                                    Text.Trim(
                                        Text.From(_)
                                    )
                                )
                            ),
                    type text
                }
            )
        ),

    // Runs AFTER Text.Upper, so every variant arrives already in upper case.
    PadronizarCidade =
        (Cidade as nullable text) as nullable text =>
            if Cidade = null then null
            else if Cidade = "RP" then "RIBEIRÃO PRETO"
            else if Cidade = "RIBEIRAO PRETO" then "RIBEIRÃO PRETO"
            else if Cidade = "CWB" then "CURITIBA"
            else if Cidade = "FLN" then "FLORIANÓPOLIS"
            else if Cidade = "FLORIANOPOLIS" then "FLORIANÓPOLIS"
            else if Cidade = "POA" then "PORTO ALEGRE"
            else if Cidade = "SSA" then "SALVADOR"
            else if Cidade = "UBERLANDIA" then "UBERLÂNDIA"
            else Cidade,

    #"Cidades Padronizadas" =
        Table.TransformColumns(
            #"Textos Padronizados",
            {
                {
                    "CIDADE",
                    PadronizarCidade,
                    type text
                }
            }
        )
in
    #"Cidades Padronizadas"
