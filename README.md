# Property Tax (IPTU) Analytics · Power BI

Power BI solution built for the real estate department of a Brazilian group to control
**IPTU** (municipal property tax) for 355 properties, plus the **federal occupancy fee**
on properties built on federal land.

`Power BI` · `Power Query (M)` · `ETL` · `Data Modeling` · `DAX` · `Power Automate`

> All data in this repository is **fictitious** (the sample workbook has 300 invented properties). The screenshots come from the real
> report with values, addresses, identifiers and locations hidden.

---

## The problem

Ten years of property-tax data (2017–2026) lived in one spreadsheet that **grew
sideways**: every year added a new block of columns (`VR PAGO 2025`, `VR PAGO 2026`…).
On top of that:

- the same city was written in several ways (abbreviations, missing accents, extra spaces);
- `-`, `N/A` and `-----` were used instead of empty cells;
- a TOTAL row sat at the bottom of the data;
- a one-letter typo in a header (`VR IMPGUNADO`) made **four years of appeal values
  disappear from the totals without any error message**;
- due dates of the tax slips were followed by hand.

## The solution

```mermaid
flowchart LR
    A[(Excel workbook<br/>grows one block<br/>of columns per year)] --> B[Staging query<br/>the ONLY one that<br/>reads the file]
    B --> C[IPTU_BASE<br/>clean text, cities,<br/>status]
    C --> D[DIM_IMOVEL]
    C --> E[FATO_IPTU<br/>unpivot: year read<br/>from column name]
    C --> F[FATO_GUIA<br/>one table per year,<br/>stacked]
    E --> G[DIM_TIPO_VALOR]
    D & E & F & G --> H[Star schema<br/>+ DAX measures]
    H --> I[Power BI report<br/>IPTU + occupancy fee]
    A --> J[Power Automate<br/>scheduled flow]
    J --> K[E-mail to the team<br/>slips not paid yet]
```

## Results

| Before | After |
|---|---|
| A new year meant editing columns and formulas | New year loads **with no code change**: columns are found by pattern |
| A header typo silently dropped 4 years of appeal values | Typos fixed by pattern; the appeal values are back in the totals |
| TOTAL row removed with a fixed value that changes every month | TOTAL row identified by its **structure** (no index, no registry number) |
| Two queries reading the same file doubled half of the KPI cards, with no error | **One source rule**: only one query reads the file |
| Company-paid and tenant-paid taxes mixed together | Split in DAX and validated: both sides add up to the total, **matching the spreadsheet to the cent** |
| Due dates followed by hand | Scheduled **e-mail alert** with the slips issued and not paid yet |

## Screenshots

| | |
|---|---|
| ![Module hub](images/01_home.png) **Module hub** — entry page for the IPTU and occupancy-fee modules | ![Financial overview](images/02_financial_overview.png) **Financial overview** — assessed, paid, discount and appealed amounts, company vs tenant, 6-year comparison |
| ![Tax slips](images/03_tax_slips.png) **Tax slips & due dates** — status of every slip and the list still waiting for payment | ![Property map](images/04_property_map.png) **Property map** — Azure Maps (blurred here) |
| ![Youth discount](images/05_youth_discount.png) **Youth program discount** — apprentices × ¼ of the minimum wage, per month | ![Occupancy fee](images/06_occupancy_fee.png) **Occupancy fee** — federal fee per property and year-over-year change |

![Data model](images/07_data_model.png)

## ETL highlights

| Technique | What it solves | File |
|---|---|---|
| **Detect-and-apply**: one step lists the columns that match a pattern (`VR ` + 4-digit year), the next step transforms only those | No column name for a specific year is written anywhere | [01_IPTU_2025-2026_REESTRUTURADO.pq](power-query/01_IPTU_2025-2026_REESTRUTURADO.pq) |
| **Typo fixed by pattern** (`IMPGUNADO` → `IMPUGNADO`) | Brought back the appeal values that were being dropped | [01_IPTU_2025-2026_REESTRUTURADO.pq](power-query/01_IPTU_2025-2026_REESTRUTURADO.pq) |
| **Keep empty "cycle" columns** | Next year's columns can be created in December, only with headers, and are not discarded | [01_IPTU_2025-2026_REESTRUTURADO.pq](power-query/01_IPTU_2025-2026_REESTRUTURADO.pq) |
| **Money typed as text read by its format** (comma → Brazilian, no comma → dot is the decimal, unreadable → null) | `R$ 1.234,56` and `617.38` both load right, `748,,90` becomes empty, and one bad cell never breaks the refresh | [01_IPTU_2025-2026_REESTRUTURADO.pq](power-query/01_IPTU_2025-2026_REESTRUTURADO.pq) |
| **Identify rows by structure** | TOTAL row removed because it has no index and no registry number | [01_IPTU_2025-2026_REESTRUTURADO.pq](power-query/01_IPTU_2025-2026_REESTRUTURADO.pq) |
| **City standardization function** | `RP`, `RIBEIRAO PRETO` and `Ribeirão Preto` become one city | [02_IPTU_BASE.pq](power-query/02_IPTU_BASE.pq) |
| **Unpivot with year from the header** | Turns "one column per year" into rows | [04_FATO_IPTU.pq](power-query/04_FATO_IPTU.pq) |
| **Stack one table per year + fail loudly** | Slips keep their empty payment date (unpivot would drop it); a broken naming convention raises an error instead of freezing the report | [06_FATO_GUIA.pq](power-query/06_FATO_GUIA.pq) |
| **Dimension born from the fact** | Value types are not typed by hand; a new type appears by itself | [05_DIM_TIPO_VALOR.pq](power-query/05_DIM_TIPO_VALOR.pq) |
| **Fill down + unpivot + pivot** | Youth program sheet with one block per year becomes a monthly fact | [08_FATO_DESCONTO_JOVEM.pq](power-query/08_FATO_DESCONTO_JOVEM.pq) |

DAX worth a look: the company-vs-tenant split with `KEEPFILTERS`
([03](dax/03_company_vs_tenant.dax)), `TREATAS` to use a table with no relationship
([09](dax/09_youth_discount.dax)), estimated amount of open slips from the previous year
([06](dax/06_tax_slips.dax)) and "measure as a filter" for a 6-year window that moves
every January ([07](dax/07_year_axis_filters.dax)).

## Repository structure

```
iptu-power-bi/
├── README.md
├── data/
│   ├── IMPOSTOS_FICTICIO.xlsx        fictitious workbook, same structure as the real one
│   └── gerar_planilha_ficticia.py    script that generated it (defects planted on purpose)
├── power-query/                      one .pq file per query, in load order
├── dax/                              measures grouped by theme
├── power-automate/                   alert flow: steps, expressions and e-mail body
├── docs/
│   └── data-model.md                 star schema, relationships and design decisions
└── images/                           report screenshots (sensitive data hidden)
```

## How to reproduce

1. Download this repository (green **Code** button → **Download ZIP**) and unzip it.
2. Open **Power BI Desktop** → *Transform data*.
3. Create the parameter `CaminhoArquivo` with the full path of `data/IMPOSTOS_FICTICIO.xlsx`
   (see [00_CaminhoArquivo.pq](power-query/00_CaminhoArquivo.pq)).
4. For each file in `power-query/`, in order: *New Source → Blank Query → Advanced Editor*,
   paste the code and give the query the name written in the file header
   (e.g. `IPTU_2025-2026 REESTRUTURADO`, `IPTU_BASE`). Disable load on the staging queries.
5. *Close & Apply*, then create the calculated tables/column and the measures from `dax/`.
6. Create the relationships listed in [docs/data-model.md](docs/data-model.md).

The queries give the same result with the Brazilian or the US locale.

To regenerate the fictitious data: `pip install openpyxl` and
`python data/gerar_planilha_ficticia.py`.

## What I learned

- **The dangerous errors are the quiet ones.** A typo, a fixed-value filter or a second
  query reading the same file never raised an error; they just showed wrong numbers.
  Now every rule identifies data by structure, and the model fails loudly when the
  convention breaks.
- **Design for next year, not for this year.** Reading the year from the column name
  removed the yearly code edit, in Power Query and in Power Automate.
- **Test with dirty data on purpose.** The fictitious workbook carries the same defects
  as the real one. Running the ETL on it showed that, under the Brazilian locale, a
  plain conversion turned `617.38` (typed as text) into 61,738 without any error, and
  that a cost-center code lost its dots. Both are fixed in this version.
- **Validate with an equation.** `company + tenant = total` in any filter is a test that
  catches both missing and double-counted properties.
- **Understand the business rule before the formula.** "Who pays the tax" and "when a
  slip is really pending" shaped the model more than any DAX trick.

---

### 🇧🇷 Resumo em português

Solução em Power BI para o controle de **IPTU** de 355 imóveis de um grupo brasileiro,
com 10 anos de histórico (2017–2026), mais a **taxa de ocupação** de imóveis da União.
A planilha de origem crescia para o lado a cada ano, tinha cidades escritas de várias
formas, marcadores como `-` e `N/A` e um erro de digitação que apagava em silêncio os
valores impugnados de quatro anos. O ETL em Power Query encontra as colunas por padrão
(ano novo entra sem mexer no código), remove a linha de total pela estrutura e corrige os
erros de digitação. O modelo é um esquema estrela com medidas DAX que separam o que o
grupo paga do que o locatário paga, batendo no centavo com a planilha. Um fluxo no
Power Automate avisa o setor por e-mail das guias emitidas e ainda não pagas.
**Todos os dados deste repositório são fictícios.**

---

**Ailton José · Data & BI Analyst**
[LinkedIn](https://www.linkedin.com/in/ailton-jose-b830732b3/) · [GitHub](https://github.com/AiltonJ303)
