# Data model

One Power BI model with two modules — **IPTU** (municipal property tax) and **Taxa de
Ocupação** (federal occupancy fee) — sharing the year dimension.

![Data model](../images/07_data_model.png)

## Query lineage (Power Query)

```
Excel workbook (one file, read through the CaminhoArquivo parameter)
│
├─ sheet BASE_OFICIAL_IPTU ──► IPTU_2025-2026 REESTRUTURADO (staging, load off)
│                                   └─► IPTU_BASE
│                                         ├─► DIM_IMOVEL
│                                         ├─► FATO_IPTU ──► DIM_TIPO_VALOR
│                                         └─► FATO_GUIA
├─ table JOVENS ─────────────► JOVENS (staging) ──► FATO_DESCONTO_JOVEM
├─ sheet TAXA DE OCUPAÇÃO ───► STG_TAXA_OCUPACAO ──► FATO_TAXA_OCUPACAO
├─ table TabelaPontosMapa ───► MAPA
└─ table PontosMapaTaxaOcupacao ► Mapa ocupação
```

**One source rule:** only `IPTU_2025-2026 REESTRUTURADO` opens the IPTU sheet. Every
other IPTU query starts with `Fonte = <another query>`. Once, a copy of the base was
reading the file on its own with an older filter: the TOTAL row slipped into the fact
table and half of the KPI cards doubled, with no error anywhere.

## Tables

| Table | Type | Grain (one row per…) | Key / main columns |
|---|---|---|---|
| `DIM_IMOVEL` | dimension | property | `ÍNDICE CADASTRAL` · SITUAÇÃO, CIDADE, UF, owner |
| `DIM_ANO` | dimension (calculated) | year, 2017–2035 | `ANO` |
| `DIM_TIPO_VALOR` | dimension | value type | `TIPO_VALOR` (VR INTEGRAL · VR PAGO · VR IMPUGNADO) |
| `FATO_IPTU` | fact | property × year × value type | ÍNDICE CADASTRAL, ANO, TIPO_VALOR, VALOR |
| `FATO_GUIA` | fact | property × slip year | dates (issue, due, payment), amounts, STATUS_GUIA |
| `FATO_TAXA_OCUPACAO` | fact | federal property (RIP) × year | NÚMERO RIP, ANO, VR_PAGO |
| `FATO_DESCONTO_JOVEM` | fact (no relationship) | month × year | CONTRATADOS, SAL_1_4, VALOR |
| `DIM_ANO_COMPARACAO` | disconnected table | year | feeds a manual year slicer |
| `MAPA`, `Mapa ocupação` | map points | point | latitude / longitude |
| `IPTU_BASE` | prepared base (loaded) | property | read by one tooltip measure (notes) |

## Relationships

As shown in the model view. All are **one-to-many, single direction** (dimension filters fact).

| From (1) | To (*) |
|---|---|
| `DIM_IMOVEL[ÍNDICE CADASTRAL]` | `FATO_IPTU[ÍNDICE CADASTRAL]` |
| `DIM_IMOVEL[ÍNDICE CADASTRAL]` | `FATO_GUIA[ÍNDICE CADASTRAL]` |
| `DIM_TIPO_VALOR[TIPO_VALOR]` | `FATO_IPTU[TIPO_VALOR]` |
| `DIM_ANO[ANO]` | `FATO_IPTU[ANO]` |
| `DIM_ANO[ANO]` | `FATO_GUIA[ANO]` |
| `DIM_ANO[ANO]` | `FATO_TAXA_OCUPACAO[ANO]` |

Not related on purpose:

- `FATO_DESCONTO_JOVEM` — the year reaches it through `TREATAS` inside one measure.
- `DIM_ANO_COMPARACAO` — read by the "measure as filter" measures of the comparison chart.

## Design decisions

1. **Cadastral index as the key, not the registry number.** `MATRÍCULA(S)` can hold
   several numbers in one cell and changes format from city to city.
2. **Long format for amounts.** The sheet adds columns every year; unpivoting turns them
   into rows, and the year comes from the column name. New year = no code change.
3. **Wide-then-stacked for slips.** Dates are compared within the same row and an empty
   payment date *is* the information, so `FATO_GUIA` builds one table per year and
   stacks them instead of unpivoting (unpivot drops nulls).
4. **Tax year from the column name.** A 2026 slip issued in November 2025 still belongs
   to 2026.
5. **Rows identified by structure, never by value.** The TOTAL row is the one without
   index and registry number — a fixed amount would change next month and the filter
   would fail silently.
6. **Fail loudly.** If the naming convention breaks, `FATO_GUIA` raises an error instead
   of loading an empty or frozen table.
7. **A value-type dimension born from the fact.** The three types are not typed anywhere.
8. **Year slicer that follows the calendar.** On the slips page the slicer uses two
   calculated columns of `DIM_ANO`: `ANO RELATIVO` (labels "Ano anterior / Ano atual /
   Próximo ano", sorted by `ANO`) and `ANO NA LISTA DE GUIAS` (limits the list). What the
   report saves is the label "Ano atual", so it moves to 2027 by itself. Safe because
   the dataset refreshes daily (`TODAY()` in calculated columns only changes on refresh).

## Not included in this repository

- The `.pbix` file and the real data (company property).
- Budget-target measures that depend on a budget source not connected to this model.
- One test measure and one measure flagged for review in the production file.
