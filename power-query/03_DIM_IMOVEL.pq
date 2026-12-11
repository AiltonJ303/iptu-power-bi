// =============================================================================
// 03 · DIM_IMOVEL   (dimension · one row per property)
// -----------------------------------------------------------------------------
// Key: ÍNDICE CADASTRAL (the city's cadastral index).
// MATRÍCULA(S) was ruled out as a key: one cell can hold several registry numbers
// ("12.345 e 67.890") and the formats are inconsistent.
//
// Note: Table.Distinct without a column list only removes rows that are identical
// in ALL columns. It does not guarantee a unique key by itself — the key was
// checked separately (distinct count = row count).
// =============================================================================
let
    Fonte = IPTU_BASE,

    #"Colunas Cadastrais Mantidas" =
        Table.SelectColumns(
            Fonte,
            {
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
            }
        ),

    #"Duplicatas Exatas Removidas" =
        Table.Distinct(
            #"Colunas Cadastrais Mantidas"
        ),

    #"Chave Válida" =
        Table.SelectRows(
            #"Duplicatas Exatas Removidas",
            each
                let
                    Ind =
                        if [ÍNDICE CADASTRAL] = null
                        then ""
                        else Text.Trim(Text.From([ÍNDICE CADASTRAL]))
                in
                    Ind <> ""
        )
in
    #"Chave Válida"
