"""PDF and XLSX renditions of one frozen finance statement (FR-FIN-015), using only the standard library.

Both formats are built from the same rows, so their totals always match. Spreadsheet text is written as
inline strings, never formulas, and text that a spreadsheet could read as a formula gets a leading
apostrophe. Amounts stay exact Decimal values; nothing passes through floating point.

Audit E-A13: every statement section is exported, budget use included. An amount with more than 15
significant digits (Excel's exact limit) is written as text so it is never rounded. PDF lines are wrapped,
never cut. The built-in PDF font only has Western European (Windows-1252) letters, so any other character
is written as its Unicode code, for example <U+0627>, instead of being lost; the XLSX keeps the original text.
"""

import io
import re
import zipfile
from decimal import Decimal
from xml.sax.saxutils import escape

Cell = str | Decimal | int
FORMULA_START = ("=", "+", "-", "@", "\t", "\r")
EXCEL_EXACT_DIGITS = 15
PDF_LINE_WIDTH = 100
PDF_LINES_PER_PAGE = 54
XML_INVALID = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f]")


def statement_rows(statement: dict) -> list[list[Cell]]:
    """The report as rows of cells: header, period, filters, version, totals and every posted line."""

    def amount(value) -> Decimal:
        return Decimal(value)

    rows: list[list[Cell]] = [
        ["LDC finance statement"],
        ["Statement", statement["id"]],
        ["Version", f"issued {statement['issued_at']}"],
        # Round 2 (E-S02): every download repeats the figures frozen when the statement was issued.
        *(
            [["Frozen", f"{statement['snapshot_basis']} {statement['frozen_at']}"]]
            if statement.get("frozen_at")
            else []
        ),
        ["Period", f"{statement['period_kind']} {statement['from_date']} to {statement['through_date']}"],
        [
            "Recognition",
            f"{statement['recognition_start']} to {statement['next_recognition_start']} (Africa/Algiers)",
        ],
        ["Filters", f"scope={statement['scope']}"],
        ["As of", statement["as_of"]],
        [],
        ["Official totals (DZD, approved postings only)"],
        ["Income", amount(statement["income"])],
        ["Expense", amount(statement["expense"])],
        ["Net", amount(statement["net"])],
        ["Postings", statement["postings"]],
        [],
        ["Operational measures (not official cash)"],
        ["Pending postings", statement["pending"]["count"], amount(statement["pending"]["amount"])],
        ["Rejected postings", statement["rejected"]["count"], amount(statement["rejected"]["amount"])],
        ["Approved relief", amount(statement["approved_relief"])],
        ["Verified collections", amount(statement["verified_collections"])],
        [],
        [
            "Posted at",
            "Accounting date",
            "Economic date",
            "Direction",
            "Nature",
            "Amount (DZD)",
            "Description",
        ],
    ]
    for line in statement["lines"]:
        rows.append(
            [
                line["posted_at"],
                line["accounting_date"],
                line["effective_date"],
                line["direction"],
                line["nature"],
                amount(line["amount"]),
                line["description"],
            ]
        )
    rows += [
        [],
        ["Budget use (DZD, recognized by this statement's postings)"],
        ["Category", "Category allocation", "Event allocation", "Posted (DZD)"],
    ]
    for use in statement.get("budget_use", []):
        rows.append(
            [
                use["label"],
                use["category_allocation_id"],
                use["event_allocation_id"] or "",
                amount(use["posted"]),
            ]
        )
    return rows


def exact_in_excel(value: Decimal | int) -> bool:
    """Excel keeps 15 significant digits; a longer number would be silently rounded."""
    return len(str(abs(value)).replace(".", "").lstrip("0")) <= EXCEL_EXACT_DIGITS


def safe_text(value: str) -> str:
    text = XML_INVALID.sub("", str(value))
    return "'" + text if text.startswith(FORMULA_START) else text


def column_name(index: int) -> str:
    name = ""
    index += 1
    while index:
        index, remainder = divmod(index - 1, 26)
        name = chr(65 + remainder) + name
    return name


def render_xlsx(statement: dict) -> bytes:
    sheet_rows = []
    for row_number, row in enumerate(statement_rows(statement), start=1):
        cells = []
        for column, value in enumerate(row):
            ref = f"{column_name(column)}{row_number}"
            if isinstance(value, Decimal | int) and not isinstance(value, bool) and exact_in_excel(value):
                cells.append(f'<c r="{ref}"><v>{value}</v></c>')
            else:
                cells.append(
                    f'<c r="{ref}" t="inlineStr"><is><t xml:space="preserve">{escape(safe_text(value))}</t></is></c>'
                )
        sheet_rows.append(f'<row r="{row_number}">{"".join(cells)}</row>')
    files = {
        "[Content_Types].xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/worksheets/sheet1.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            "</Types>"
        ),
        "_rels/.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
            'Target="xl/workbook.xml"/></Relationships>'
        ),
        "xl/workbook.xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            '<sheets><sheet name="Statement" sheetId="1" r:id="rId1"/></sheets></workbook>'
        ),
        "xl/_rels/workbook.xml.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
            'Target="worksheets/sheet1.xml"/></Relationships>'
        ),
        "xl/worksheets/sheet1.xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            f"<sheetData>{''.join(sheet_rows)}</sheetData></worksheet>"
        ),
    }
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, content in files.items():
            archive.writestr(name, content)
    return buffer.getvalue()


def pdf_display(value: Cell) -> str:
    """Text the built-in font can show: other characters become their visible <U+XXXX> code."""
    shown = []
    for char in str(value):
        try:
            char.encode("cp1252")
            shown.append(" " if ord(char) < 32 else char)
        except UnicodeEncodeError:
            shown.append(f"<U+{ord(char):04X}>")
    return "".join(shown)


def pdf_string(text: str) -> bytes:
    raw = text.encode("cp1252")
    return raw.replace(b"\\", b"\\\\").replace(b"(", b"\\(").replace(b")", b"\\)")


def wrap(text: str, width: int = PDF_LINE_WIDTH) -> list[str]:
    """Split a long line into pieces of at most width characters, preferring cell borders, then spaces.

    Nothing but the breaking space is dropped.
    """
    pieces = []
    while len(text) > width:
        border = text.rfind(" | ", width // 3, width - 1)
        if border != -1:
            pieces.append(text[: border + 2])
            text = text[border + 3 :]
            continue
        cut = text.rfind(" ", width // 2, width + 1)
        if cut == -1:
            pieces.append(text[:width])
            text = text[width:]
        else:
            pieces.append(text[:cut])
            text = text[cut + 1 :]
    return pieces + [text]


def render_pdf(statement: dict) -> bytes:
    """A plain A4 text report: one line per row, cells separated by ' | ', 54 lines per page."""
    rows = statement_rows(statement)
    lines = [piece for row in rows for piece in wrap(pdf_display(" | ".join(str(cell) for cell in row)))]
    size = PDF_LINES_PER_PAGE
    pages = [lines[start : start + size] for start in range(0, len(lines), size)] or [[]]
    objects: list[bytes] = []

    def add(body: bytes) -> int:
        objects.append(body)
        return len(objects)

    catalog = add(b"")
    pages_ref = add(b"")
    font = add(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
    kids = []
    for page_lines in pages:
        commands = [b"BT", b"/F1 9 Tf", b"11 TL", b"40 800 Td"]
        for text in page_lines:
            commands.append(b"(" + pdf_string(text) + b") Tj T*")
        commands.append(b"ET")
        stream = b"\n".join(commands)
        content = add(b"<< /Length %d >>\nstream\n" % len(stream) + stream + b"\nendstream")
        kids.append(
            add(
                b"<< /Type /Page /Parent %d 0 R /MediaBox [0 0 595 842] "
                b"/Resources << /Font << /F1 %d 0 R >> >> /Contents %d 0 R >>" % (pages_ref, font, content)
            )
        )
    objects[catalog - 1] = b"<< /Type /Catalog /Pages %d 0 R >>" % pages_ref
    objects[pages_ref - 1] = b"<< /Type /Pages /Kids [%s] /Count %d >>" % (
        b" ".join(b"%d 0 R" % kid for kid in kids),
        len(kids),
    )
    output = io.BytesIO()
    output.write(b"%PDF-1.4\n")
    offsets = []
    for number, body in enumerate(objects, start=1):
        offsets.append(output.tell())
        output.write(b"%d 0 obj\n" % number + body + b"\nendobj\n")
    xref = output.tell()
    output.write(b"xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1))
    for offset in offsets:
        output.write(b"%010d 00000 n \n" % offset)
    output.write(
        b"trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objects) + 1, catalog, xref)
    )
    return output.getvalue()
