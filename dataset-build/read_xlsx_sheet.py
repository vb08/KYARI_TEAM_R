"""
Purpose: print one sheet of an .xlsx as CSV rows (stdlib only; reads shared AND inline strings, per LESSONS 2026-11-25).
Inputs:  <xlsx path> <sheet name>;  Outputs: CSV on stdout.  Checked: row count printed to stderr.
"""
import sys, zipfile, re, csv, xml.etree.ElementTree as ET
NS = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
RNS = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"
z = zipfile.ZipFile(sys.argv[1]); want = sys.argv[2]
wb = ET.fromstring(z.read("xl/workbook.xml"))
rid = next(s.get(RNS) for s in wb.find("m:sheets", NS) if s.get("name") == want)
rels = ET.fromstring(z.read("xl/_rels/workbook.xml.rels"))
target = next(r.get("Target") for r in rels if r.get("Id") == rid).lstrip("/")
target = target if target.startswith("xl/") else "xl/" + target
shared = []
if "xl/sharedStrings.xml" in z.namelist():
    for si in ET.fromstring(z.read("xl/sharedStrings.xml")).findall("m:si", NS):
        shared.append("".join(t.text or "" for t in si.iter("{%s}t" % NS["m"])))
def col(ref): return sum((ord(c) - 64) * 26 ** i for i, c in enumerate(reversed(re.match(r"[A-Z]+", ref).group())))
out = csv.writer(sys.stdout); n = 0
for row in ET.fromstring(z.read(target)).iter("{%s}row" % NS["m"]):
    cells = {}
    for c in row.findall("m:c", NS):
        t = c.get("t"); v = c.find("m:v", NS)
        if t == "s": val = shared[int(v.text)]
        elif t == "inlineStr": val = "".join(x.text or "" for x in c.iter("{%s}t" % NS["m"]))
        else: val = v.text if v is not None else ""
        cells[col(c.get("r"))] = val
    if cells: out.writerow([cells.get(i, "") for i in range(1, max(cells) + 1)]); n += 1
print(f"{n} rows", file=sys.stderr)
