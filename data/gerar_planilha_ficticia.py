"""
Generates IMPOSTOS_FICTICIO.xlsx — a FICTITIOUS workbook with the same structure as the
real source used by the IPTU Power BI model (sheets, column names, Excel tables).

Everything here is invented: owners, CNPJs, addresses, cadastral indexes, registry
numbers, values, dates and map points. CNPJs are generated with WRONG check digits on
purpose, so none of them can match a real company.

The "dirt" that the Power Query ETL has to clean is planted on purpose (see DEFECTS).

Usage:  python gerar_planilha_ficticia.py            -> writes IMPOSTOS_FICTICIO.xlsx
Requires: openpyxl  (pip install openpyxl)
"""
import random
import datetime as dt
from openpyxl import Workbook
from openpyxl.worksheet.table import Table, TableStyleInfo
from openpyxl.styles import Font, PatternFill

SEED = 7
N_PROPERTIES = 300
OUT = "IMPOSTOS_FICTICIO.xlsx"
rnd = random.Random(SEED)

DEFECTS = """
 1  Header typo 'VR IMPGUNADO' in the 2017-2020 appeal columns
 2  Header typo 'PROPRIÉTARIO REAL' and trailing space in 'SITUAÇÃO '
 3  The sheet grows sideways: a new block of columns per year (VR ... <year>, DATA ... <year>)
 4  Cities written in several ways: abbreviations (RP, POA, CWB, FLN, SSA), missing accents,
    lower case and trailing spaces
 5  SITUAÇÃO with mixed case / extra spaces, 'ALUGADO PARA TERCEIROS ' with a trailing space
    and one row with '-----'
 6  '-' used instead of an empty cell in date columns; 'N/A', '-' and '-----' in COF columns
 7  Money stored as text in a few cells ('R$ 1.234,56', '823.45') and one broken value ('995,,20')
 8  Two fully blank rows in the middle of the table and one at the end
 9  A TOTAL row at the bottom (no cadastral index and no registry number)
10  ÍNDICE CADASTRAL in many formats, some stored as numbers, and one property with '-'
11  MATRÍCULA(S) sometimes holds several registry numbers in one cell ('12.345 e 67.890')
12  Non-breaking space in some CNPJ cells
13  Occupancy-fee sheet: inconsistent COF headers ('COF -2023' vs 'COF-2025') and a TOTAIS row
"""

# ---------------------------------------------------------------- helpers
def fake_cnpj():
    """Random CNPJ in the right format but with deliberately invalid check digits."""
    base = [rnd.randint(0, 9) for _ in range(8)] + [0, 0, 0, 1]
    def dv(nums, weights):
        s = sum(n * w for n, w in zip(nums, weights)) % 11
        return 0 if s < 2 else 11 - s
    d1 = dv(base, [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2])
    d2 = dv(base + [d1], [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2])
    d1, d2 = (d1 + 1) % 10, (d2 + 3) % 10          # break the check digits on purpose
    s = "".join(map(str, base + [d1, d2]))
    return f"{s[:2]}.{s[2:5]}.{s[5:8]}/{s[8:12]}-{s[12:]}"

def money(x):
    return round(x, 2)

# Cities: (canonical name, UF, lat, lon, list of "dirty" spellings used in the sheet)
CITIES = [
    ("RIBEIRÃO PRETO", "SP", -21.18, -47.81, ["Ribeirão Preto", "RP", "RIBEIRAO PRETO"]),
    ("CAMPINAS", "SP", -22.91, -47.06, ["Campinas", "campinas "]),
    ("SOROCABA", "SP", -23.50, -47.46, ["Sorocaba"]),
    ("CURITIBA", "PR", -25.43, -49.27, ["Curitiba", "CWB"]),
    ("LONDRINA", "PR", -23.31, -51.16, ["Londrina"]),
    ("JOINVILLE", "SC", -26.30, -48.85, ["Joinville"]),
    ("FLORIANÓPOLIS", "SC", -27.59, -48.55, ["Florianópolis", "FLN", "FLORIANOPOLIS"]),
    ("PORTO ALEGRE", "RS", -30.03, -51.23, ["Porto Alegre", "POA"]),
    ("CAXIAS DO SUL", "RS", -29.17, -51.18, ["Caxias do Sul", "Caxias do Sul "]),
    ("SALVADOR", "BA", -12.97, -38.50, ["Salvador", "SSA"]),
    ("FORTALEZA", "CE", -3.73, -38.52, ["Fortaleza"]),
    ("UBERLÂNDIA", "MG", -18.91, -48.27, ["Uberlândia", "UBERLANDIA"]),
    ("VITÓRIA", "ES", -20.32, -40.34, ["Vitória"]),
    ("CAMPO GRANDE", "MS", -20.47, -54.62, ["Campo Grande"]),
]
CITY_WEIGHTS = [30, 22, 10, 26, 8, 9, 14, 18, 7, 12, 9, 11, 6, 5]

STREETS = ["Rua das Acácias", "Avenida dos Ipês", "Rua do Comércio", "Rodovia Estadual",
           "Rua Projetada", "Avenida Central", "Rua das Palmeiras", "Rua Sete",
           "Alameda dos Cedros", "Rua do Porto", "Avenida Industrial", "Rua Quinze"]
OWNERS = [f"EMPRESA FICTÍCIA {c} LTDA" for c in "ABCDEFGH"]
OWNER_CNPJ = {o: fake_cnpj() for o in OWNERS}
PAYERS = [f"PAGADORA FICTÍCIA {i:02d}" for i in range(1, 7)]
OBS_TEXTS = [
    "Guia paga em cota única com desconto.",
    "Débitos de 2017 a 2020 em discussão administrativa (processo fictício). Guias serão recalculadas.",
    "Pagamento realizado pelo locatário.",
    "Guia parcelada em 3 vezes.",
    "Cadastro em revisão na prefeitura.",
    "Imóvel desmembrado; matrícula antiga encerrada.",
]

def fake_index(i):
    fmt = rnd.choice(["16d", "16d", "16d", "dotted", "dash", "short"])
    if fmt == "16d":
        return f"{rnd.randint(0, 10**16 - 1):016d}"
    if fmt == "dotted":
        return f"{rnd.randint(1,9)}.{rnd.randint(0,9999):04d}.{rnd.randint(0,999):03d}.{rnd.randint(0,99):02d}.{rnd.randint(0,9999):04d}.{rnd.randint(0,9999):04d}.{rnd.randint(0,9)}"
    if fmt == "dash":
        return f"{rnd.randint(0,10**11-1):011d}-{rnd.randint(0,9)}"
    return rnd.randint(10**9, 10**11)          # stored as a number (leading zeros lost)

def fake_matricula():
    r = rnd.random()
    if r < 0.88:
        return rnd.randint(1000, 99999)
    a, b = rnd.randint(10000, 99999), rnd.randint(10000, 99999)
    return rnd.choice([f"{a//1000}.{a%1000:03d} e {b//1000}.{b%1000:03d}",
                       f"{a//1000}.{a%1000:03d} (antiga {b%10000})"])

# ---------------------------------------------------------------- IPTU sheet
YEARS_APPEAL_ONLY = [2017, 2018, 2019, 2020]
YEARS_FULL = [2021, 2022, 2023, 2024, 2025, 2026]

header = ["MATRÍCULA(S)", "SITUAÇÃO ", "ENDEREÇO DO IMÓVEL", "CIDADE", "UF", "ÍNDICE CADASTRAL",
          "PROPRIÉTARIO REAL", "CNPJ PROPRIETÁRIO REAL", "CNPJ CADASTRO PREFEITURA",
          "ESTABELECIMENTO PAGADOR", "EMPRESA PAGADORA"]
header += [f"VR IMPGUNADO {y}" for y in YEARS_APPEAL_ONLY]          # defect 1
for y in YEARS_FULL:
    header += [f"VR INTEGRAL {y}", f"VR PAGO {y}", f"VR IMPUGNADO {y}"]
    if y >= 2025:
        header.append(f"COF {y}")
header += ["DATA DE EMISSÃO 2026", "DATA DE VENCIMENTO 2026", "DATA DE PAGAMENTO 2026",
           "OBSERVAÇÕES"]
COL = {h: i for i, h in enumerate(header)}

used_idx = set()
rows, points = [], []
situ_choices = ["REGULAR"] * 86 + ["IMPUGNADO"] * 6 + ["IRREGULAR"] * 4 + ["ALUGADO PARA TERCEIROS "] * 2
city_due = {}      # one emission/due-date pair per city (municipalities issue in blocks)
for c in CITIES:
    em = dt.date(2026, rnd.randint(1, 10), rnd.randint(1, 28))
    city_due[c[0]] = (em, em + dt.timedelta(days=rnd.randint(9, 25)))

for i in range(N_PROPERTIES):
    city = rnd.choices(CITIES, weights=CITY_WEIGHTS)[0]
    name, uf, lat, lon, spellings = city
    situ = rnd.choice(situ_choices)
    if rnd.random() < 0.06:
        situ = rnd.choice([" regular", "Regular ", "impugnado "])      # defect 5
    while True:
        idx = fake_index(i)
        if str(idx) not in used_idx:
            used_idx.add(str(idx)); break
    owner = rnd.choice(OWNERS)
    r = [None] * len(header)
    r[COL["MATRÍCULA(S)"]] = fake_matricula()
    r[COL["SITUAÇÃO "]] = situ
    r[COL["ENDEREÇO DO IMÓVEL"]] = f"{rnd.choice(STREETS)}, {rnd.randint(10, 3999)}"
    r[COL["CIDADE"]] = rnd.choice(spellings)
    r[COL["UF"]] = uf
    r[COL["ÍNDICE CADASTRAL"]] = idx
    r[COL["PROPRIÉTARIO REAL"]] = owner
    r[COL["CNPJ PROPRIETÁRIO REAL"]] = OWNER_CNPJ[owner]
    r[COL["CNPJ CADASTRO PREFEITURA"]] = fake_cnpj() if rnd.random() > 0.02 else "\xa0"  # defect 12
    r[COL["ESTABELECIMENTO PAGADOR"]] = rnd.randint(100, 999)
    r[COL["EMPRESA PAGADORA"]] = rnd.choice(PAYERS)

    base = rnd.lognormvariate(8.6, 1.1)                 # yearly assessed value, 2021
    appealed = situ.strip().upper() == "IMPUGNADO"
    for y in YEARS_APPEAL_ONLY:
        r[COL[f"VR IMPGUNADO {y}"]] = money(base * rnd.uniform(0.7, 1.1)) if appealed else 0
    for k, y in enumerate(YEARS_FULL):
        integral = base * (1.055 ** k) * rnd.uniform(0.97, 1.03)
        disc = rnd.choice([0, 0, 0.03, 0.05, 0.07, 0.10])
        pago = 0 if appealed and rnd.random() < 0.5 else integral * (1 - disc)
        r[COL[f"VR INTEGRAL {y}"]] = money(integral)
        r[COL[f"VR PAGO {y}"]] = money(pago)
        r[COL[f"VR IMPUGNADO {y}"]] = money(integral * rnd.uniform(0.8, 1.2)) if appealed else 0
        if y >= 2025:
            r[COL[f"COF {y}"]] = (f"COF-{rnd.randint(10**9, 10**10-1):010d}" if y == 2025
                                  else rnd.randint(100000, 999999))
    em, ve = city_due[name]
    r[COL["DATA DE EMISSÃO 2026"]] = em
    r[COL["DATA DE VENCIMENTO 2026"]] = ve
    r[COL["DATA DE PAGAMENTO 2026"]] = ve        # the team pays on the due date
    if rnd.random() < 0.25:
        r[COL["OBSERVAÇÕES"]] = rnd.choice(OBS_TEXTS)
    rows.append(r)
    points.append((f"P{i+1:03d}", f"{name} - IMÓVEL {i+1:03d}",
                   round(lat + rnd.uniform(-0.08, 0.08), 6), round(lon + rnd.uniform(-0.08, 0.08), 6)))

# --- plant the remaining defects
# guides still open: due at the end of the current cycle, no payment yet
for r in rnd.sample(rows, 3):
    r[COL["DATA DE EMISSÃO 2026"]] = dt.date(2026, 12, 1)
    r[COL["DATA DE VENCIMENTO 2026"]] = dt.date(2026, 12, 30)
    r[COL["DATA DE PAGAMENTO 2026"]] = None
for r in rnd.sample(rows, 12):                                         # defect 6
    for c in ("DATA DE EMISSÃO 2026", "DATA DE VENCIMENTO 2026", "DATA DE PAGAMENTO 2026"):
        r[COL[c]] = "-"
for r in rnd.sample(rows, 30):
    r[COL["COF 2025"]] = rnd.choice(["N/A", "N/A", "-", "-----"])
for r in rnd.sample(rows, 8):
    r[COL["COF 2026"]] = "-----"
money_text = rnd.sample(rows, 3)                                       # defect 7
money_text[0][COL["VR PAGO 2021"]] = "617.38"
money_text[1][COL["VR PAGO 2023"]] = "R$ 1.234,56"
money_text[2][COL["VR PAGO 2023"]] = "748,,90"
rows[rnd.randrange(len(rows))][COL["SITUAÇÃO "]] = "-----"              # defect 5
rows[rnd.randrange(len(rows))][COL["ÍNDICE CADASTRAL"]] = "-"           # defect 10
rows[rnd.randrange(len(rows))][COL["OBSERVAÇÕES"]] = "-----"

# TOTAL row (defect 9): sums in money columns, markers in text columns, no index / registry
total = [None] * len(header)
for h, c in COL.items():
    if h.startswith("VR "):
        total[c] = money(sum(r[c] for r in rows if isinstance(r[c], (int, float))))
total[COL["COF 2025"]] = "-----"; total[COL["COF 2026"]] = "------"; total[COL["OBSERVAÇÕES"]] = "-----"

blank = [None] * len(header)
body = rows[:120] + [blank] + rows[120:210] + [blank] + rows[210:] + [total, blank]   # defect 8

wb = Workbook()
ws = wb.active
ws.title = "BASE_OFICIAL_IPTU"
ws.append(header)
for r in body:
    ws.append(r)
# A few random amounts happened to equal amounts found in the real source (pure chance,
# like two strangers sharing a birthday). They are moved by R$ 0,01 so that no number
# in this file matches the real one. The TOTAL row is adjusted to keep summing correctly.
NUDGE = ["Z68", "S189", "Y289"]
total_row = 2 + body.index(total)
for coord in NUDGE:
    ws[coord].value = round(ws[coord].value + 0.01, 2)
    col = ws[coord].column_letter
    ws[f"{col}{total_row}"].value = round(ws[f"{col}{total_row}"].value + 0.01, 2)

for row in ws.iter_rows(min_row=2):
    for c in row:
        if isinstance(c.value, dt.date):
            c.number_format = "DD/MM/YYYY"
ws.add_table(Table(displayName="IPTU_2026", ref=f"A1:{ws.cell(1, len(header)).column_letter}{ws.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleLight9", showRowStripes=True)))

# ---------------------------------------------------------------- occupancy fee (federal land)
wo = wb.create_sheet("TAXA DE OCUPAÇÃO - REESTRUTURAD")
oh = ["ENDEREÇO", "MUNICÍPIO", "UF", "MATRÍCULAS", "PROPRIETÁRIA", "LOCATÁRIA", "ESTABELECIMENTO",
      "CENTRO DE CUSTO", "NÚMERO RIP", "VR PAGO 2023", "COF -2023", "VR PAGO 2024", "COF -2024",
      "VR PAGO 2025", "COF-2025", "VR PAGO 2026", "COF-2026"]                    # defect 13
wo.append(oh)
coastal = [("Salvador", "BA", -12.97, -38.50), ("Florianópolis", "SC", -27.59, -48.55),
           ("Vitória", "ES", -20.32, -40.34), ("Fortaleza", "CE", -3.73, -38.52)]
occ_points, sums = [], [0, 0, 0, 0]
for i in range(10):
    mun, uf, lat, lon = coastal[i % len(coastal)]
    v = rnd.lognormvariate(8.2, 1.2)
    vals = [money(v * (1.06 ** k) * rnd.uniform(0.9, 1.1)) for k in range(4)]
    sums = [a + b for a, b in zip(sums, vals)]
    rip = f"{rnd.randint(10**12, 10**13 - 1)}"
    wo.append([f"{rnd.choice(STREETS)}, Lote {rnd.randint(1, 40)}", mun, uf,
               rnd.randint(1000, 99999) if i != 3 else None, rnd.choice(OWNERS).title(),
               rnd.choice(PAYERS).title(), rnd.randint(100, 999),
               f"{rnd.randint(10,99)}.00.00.{rnd.randint(1000,9999)}", rip,
               vals[0], f"{rnd.randint(100,999)}.{rnd.randint(100,999)}",
               vals[1], f"{rnd.randint(10**9,10**10-1):010d}",
               vals[2], f"{rnd.randint(10**9,10**10-1):010d}",
               vals[3], rnd.randint(100000, 999999)])
    occ_points.append((f"POL{i+1:02d}", f"ÁREA FICTÍCIA {i+1:02d}", "TERRENO DE MARINHA",
                       round(lat + rnd.uniform(-0.05, 0.05), 6), round(lon + rnd.uniform(-0.05, 0.05), 6),
                       f"poligono_{i+1:02d}.kml", "SIM", "SIM"))
wo.append(["TOTAIS:", None, None, None, None, None, None, None, None,
           money(sums[0]), "-----", money(sums[1]), "-----", money(sums[2]), "-----", money(sums[3]), "-----"])
wo.append([None] * len(oh)); wo.append([None] * len(oh))

# ---------------------------------------------------------------- youth apprentice discount
wj = wb.create_sheet("DESCONTO (JOVEM APRENDIZ)")
jh = ["ENDEREÇO", "ÍNDICE CADASTRAL", "CNPJ", "MÊS", "CONTRATADOS 2025", "1/4 SAL.MÍNIMO 2024",
      "VALOR 2025", "CONTRATADOS 2026", "1/4 SAL.MÍNIMO 2025", "VALOR 2026"]
wj.append(jh)
# 1/4 of the Brazilian minimum wage of the previous year (public values: R$ 1.412 in 2024, R$ 1.518 in 2025)
SAL24, SAL25 = 353, 379.5
months = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto",
          "Setembro", "Outubro", "Novembro", "Dezembro"]
hc25 = [6, 6, 6, 6, 6, 6, 6, 6, 4, 3, 3, 3]
hc26 = [0, 4, 4, 4, 4, 4, 4, 4, 4, 3, 3, 3]
tot25 = tot26 = 0
for k, m in enumerate(months):
    first = k == 0
    v25, v26 = hc25[k] * SAL24, hc26[k] * SAL25
    tot25 += v25; tot26 += v26
    wj.append([f"{rnd.choice(STREETS)}, s/n" if first else None,
               f"{rnd.randint(10**12, 10**13-1)}" if first else None,
               fake_cnpj() if first else None,
               m, hc25[k], SAL24, v25, hc26[k], SAL25, v26])
wj.append([None, None, None, "Total de Desconto", None, None, tot25, None, None, tot26])
wj.add_table(Table(displayName="JOVENS", ref=f"A1:J{wj.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleLight9", showRowStripes=True)))

# ---------------------------------------------------------------- map points
wp = wb.create_sheet("PONTOS_IPTU")
wp.append(["ID_PONTO", "DENOMINACAO", "LATITUDE", "LONGITUDE"])
for p in rnd.sample(points, 48):
    wp.append(list(p))
wp.add_table(Table(displayName="TabelaPontosMapa", ref=f"A1:D{wp.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleLight9", showRowStripes=True)))
wq = wb.create_sheet("PONTOS_OCUPACAO")
wq.append(["id_poligono", "nome", "categoria", "latitude", "longitude", "arquivo_origem",
           "geometria_corrigida", "ponto_interno_validado"])
for p in occ_points:
    wq.append(list(p))
wq.add_table(Table(displayName="PontosMapaTaxaOcupacao", ref=f"A1:H{wq.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleLight9", showRowStripes=True)))

# ---------------------------------------------------------------- read-me sheet
wr = wb.create_sheet("LEIA-ME", 0)
wr.append(["FICTITIOUS DATA — every name, document, value, date and point in this file is invented."])
wr.append(["Same structure as the real source; the defects below are planted on purpose for the ETL."])
wr.append([])
for line in DEFECTS.strip("\n").splitlines():
    wr.append([line])
wr["A1"].font = Font(bold=True, color="FFFFFF")
wr["A1"].fill = PatternFill("solid", fgColor="009640")
wr.column_dimensions["A"].width = 110

for sheet in (ws, wo, wj):
    for col in sheet.columns:
        sheet.column_dimensions[col[0].column_letter].width = 18

wb.save(OUT)
print(f"{OUT}: {N_PROPERTIES} properties, {len(header)} IPTU columns")
