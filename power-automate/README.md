# Power Automate · tax-slip alert e-mail

A scheduled cloud flow reads the same Excel table that feeds Power BI and e-mails the
real estate team a table with the slips that were issued, are not paid yet and are
still within the deadline. If there is nothing to report, no e-mail is sent.

> Why not from Power BI? IT governance did not allow access to the Power BI API, so
> the alert reads the spreadsheet directly. Consequence: the "days
> to due date" rule lives in two places (the flow and the report) and must be
> changed in both.

## Steps

| # | Action | What it does |
|---|---|---|
| 0 | Initialize variable × 4 | builds the column names of the **current year** and today's date as a number |
| 1 | Recurrence | 1st of every month, 07:00 (Brasília) |
| 2 | List rows present in a table (Excel) | reads the table · **Pagination ON (5000)** |
| 3 | Filter array | keeps only the slips that need attention (rule below) |
| 4 | Condition | `length(body('Filter_array')) > 0` — no rows, no e-mail |
| 5 | Select | picks and formats the e-mail columns |
| 6 | Create HTML table | builds the table |
| 7 | Send an e-mail (V2) | sends it to the team mailbox |

### Step 0 — variables (this is what makes the flow follow the year by itself)

The sheet columns carry the year in their name (`DATA DE VENCIMENTO 2026`). Instead of
typing the year, the flow writes it from the clock:

| Name | Type | Value |
|---|---|---|
| `colEmissao` | String | `concat('DATA DE EMISSÃO ',formatDateTime(utcNow(),'yyyy'))` |
| `colVencimento` | String | `concat('DATA DE VENCIMENTO ',formatDateTime(utcNow(),'yyyy'))` |
| `colPagamento` | String | `concat('DATA DE PAGAMENTO ',formatDateTime(utcNow(),'yyyy'))` |
| `hojeSerial` | Integer | `div(sub(ticks(startOfDay(utcNow())),ticks('1899-12-30T00:00:00Z')),864000000000)` |

It is the Power Query detector in reverse: Power Query **reads** the year from the
column name; the flow **writes** the year into the name it looks for.

**Dates arrive as numbers.** The Excel connector returned dates as Excel serial numbers
(`46097` = 16/03/2026) even with ISO 8601 selected. So today is converted to the same
scale (`hojeSerial`, days since 30/12/1899) and every date comparison becomes a simple
subtraction.

### Step 3 — the rule (Filter array, advanced mode: expression `is equal to` `true`)

```
and(
  not(empty(item()?[variables('colEmissao')])),    not(equals(item()?[variables('colEmissao')],'-')),
  not(empty(item()?[variables('colVencimento')])), not(equals(item()?[variables('colVencimento')],'-')),
  or(empty(item()?[variables('colPagamento')]),
     equals(item()?[variables('colPagamento')],'-'),
     equals(item()?[variables('colPagamento')],'N/A')),
  greaterOrEquals(sub(int(item()?[variables('colVencimento')]),variables('hojeSerial')),0),
  or(greaterOrEquals(sub(variables('hojeSerial'),int(item()?[variables('colEmissao')])),0),
     lessOrEquals(sub(int(item()?[variables('colVencimento')]),variables('hojeSerial')),3))
)
```

Read top to bottom: slip issued · due date filled in · **not paid** (empty, `-` or `N/A`) ·
today is not past the due date · and it was already issued **or** is due within 3 days.
A slip leaves the list the moment someone fills in its payment date.

The `greaterOrEquals(..., 0)` is mandatory: without it, "due within 3 days" also accepts
every date in the past and the e-mail would carry the whole base.

### Step 5 — Select

| Key (e-mail header) | Value |
|---|---|
| `CIDADE` | dynamic content `CIDADE` |
| `UF` | dynamic content `UF` |
| `MATRÍCULA(S)` | dynamic content `MATRÍCULA(S)` |
| `ÍNDICE CADASTRAL` | dynamic content `ÍNDICE CADASTRAL` |
| `Guia Prevista` | `addDays('1899-12-30T00:00:00Z',int(item()?[variables('colEmissao')]),'dd/MM/yyyy')` |
| `Data de Vencimento` | `addDays('1899-12-30T00:00:00Z',int(item()?[variables('colVencimento')]),'dd/MM/yyyy')` |

### Step 7 — e-mail body

Paste [`email-body.html`](email-body.html) with the body field in **code view** (`</>`),
otherwise the `<style>` block is shown as plain text.

## Lessons from building it

| Trap | What happened | Fix |
|---|---|---|
| Pagination off | the connector read only 256 of the rows, silently | Settings → Pagination → 5000 |
| Column renamed in the sheet | the filter looked for a column that no longer existed, returned 0 rows, and the flow finished **green** without sending anything | column names built from variables + a yearly checklist |
| Start time with `Z` | `Z` means UTC, so the e-mail arrived at 04:00 instead of 07:00 | start time `...T10:00:00Z` = 07:00 Brasília |
| Expression pasted into the field | it became text, not a formula (`'False' is not a valid boolean`) | always insert through the `fx` editor |
| CSS in the e-mail | shown as text | body in code view (`</>`) |

## Yearly routine

Every December, create next year's columns in the sheet (`DATA DE EMISSÃO 2027`,
`DATA DE VENCIMENTO 2027`, `DATA DE PAGAMENTO 2027`, `VR ... 2027`) with a single space
before the year. Power BI and the flow pick them up on 1 January with no code change.
