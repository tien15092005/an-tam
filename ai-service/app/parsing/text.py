"""Text helpers shared by the document parsers. Matching works on accent-free lower case, so text typed
without diacritics ("Sang 1 vien") parses the same as "Sáng 1 viên"."""
from fractions import Fraction
import re
import unicodedata

STRENGTH = r"\d+(?:[.,]\d+)?\s*(?:mg|mcg|µg|g|ml|ui|iu|%)(?![a-z])"
NUM = r"(\d+/[1-9]\d*(?!/\d)|[½¼¾⅓⅔]|\d+(?:[.,]\d+)?(?!/\d))"
FORMS = r"(?:vien nen bao phim|vien nen|vien nang|vien sui|vien|goi|ong|chai|lo|tuyp|giot|nang|hop|vi|ml)"
ITEM_START = re.compile(r"^\s*(\d{1,2})\s*[.)/:-]\s*(?=\S)")

UNICODE_FRACTIONS: dict[str, Fraction] = {
    "½": Fraction(1, 2),
    "¼": Fraction(1, 4),
    "¾": Fraction(3, 4),
    "⅓": Fraction(1, 3),
    "⅔": Fraction(2, 3),
}


def strip_accents(s: str) -> str:
    s = unicodedata.normalize("NFD", s)
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    return s.replace("đ", "d").replace("Đ", "D")


def norm(s: str) -> str:
    return strip_accents(s).lower()


def to_number(x: str) -> Fraction | float:
    x = x.strip().replace(",", ".")
    if x in UNICODE_FRACTIONS:
        return UNICODE_FRACTIONS[x]
    if "/" in x:
        num, den = x.split("/", 1)
        return Fraction(int(num), int(den))
    if "." in x:
        return float(x)
    return Fraction(int(x), 1)


def fmt_number(n: Fraction | float | int) -> str:
    if isinstance(n, Fraction):
        if n.denominator == 1:
            return str(n.numerator)
        return f"{n.numerator}/{n.denominator}"
    common = {0.5: "1/2", 0.25: "1/4", 0.75: "3/4"}
    if n in common:
        return common[n]
    return str(int(n)) if n == int(n) else str(n)


def lines_of(text: str) -> list[str]:
    return [ln.strip() for ln in (text or "").replace("\r", "").split("\n") if ln.strip()]


def clean_name(s: str) -> str:
    s = re.sub(r"[\s:;,\-–]+$", "", s)
    s = re.sub(r"^[\s:;,\-–.]+", "", s)
    return re.sub(r"\s+", " ", s).strip()


def split_name_strength(name_with_strength: str) -> tuple[str, str | None]:
    """'Amlodipin 5mg' -> ('Amlodipin', '5mg'). The strength keeps the document's own spelling, spaces removed."""
    m = re.search(STRENGTH, norm(name_with_strength))
    if not m:
        return clean_name(name_with_strength), None
    name = clean_name(name_with_strength[: m.start()])
    strength = re.sub(r"\s+", "", name_with_strength[m.start(): m.end()])
    return name, strength


def fix_ocr_digits(text: str) -> str:
    """Undo the usual OCR mix-ups inside numbers: '50Omg' -> '500mg', '1O viên' -> '10 viên', '2l5mg' -> '215mg'.
    Only touches a letter wedged between digits, or between a digit and a unit, so words stay as they are."""
    text = re.sub(r"(?<=\d)[Oo](?=\d|\s*(?:mg|mcg|g|ml|vi[eê]n|vien)\b)", "0", text)
    text = re.sub(r"(?<=\d)[Oo](?=[Oo]*\s*(?:mg|mcg|g|ml)\b)", "0", text)
    return re.sub(r"(?<=\d)[lI](?=\d)", "1", text)
