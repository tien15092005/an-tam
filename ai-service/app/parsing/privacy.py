"""Removes lines that identify a person before anything else looks at the text (plan §8: only filtered
text reaches the server; this is the server-side second check). Also used to keep such lines out of results."""
import re

from .text import norm

# Field labels on prescriptions and pharmacy invoices that carry personal data.
PERSONAL_LABEL = re.compile(
    r"^\W*(?:ho va ten|ho ten|ten benh nhan|benh nhan|nguoi benh|khach hang|ten khach|nguoi mua|"
    r"dia chi|so dien thoai|dien thoai|so dt|sdt|dt|"
    r"so the bhyt|ma the bhyt|ma bhyt|so the|ma the|bhyt|"
    r"cmnd|cccd|can cuoc|ma so|ma benh nhan|ma bn|"
    r"nam sinh|ngay sinh|tuoi|gioi tinh|can nang|"
    r"chan doan|ma icd(?:-?10)?|icd(?:-?10)?|"
    r"bac si ke don|bac si dieu tri|bac si|"
    r"email|so ho so|ma ho so)\b"
    r"|^\W*(?:bn|bs)(?:\s*[:.\-]|$)"
)
# Common Vietnamese PII labels that may also appear mid-line or abbreviated.
INLINE_PERSONAL_LABEL = re.compile(
    r"\b(?:bn\s*:|(?:so\s+the\s+|ma\s+the\s+|ma\s+)?bhyt\b|so\s+dt\b|sdt\b|"
    r"icd(?:-?10)?\b|bs\s*[.:]|bac\s+si\b|"
    r"(?:ho\s+va\s+ten|ho\s+ten|ten\s+benh\s+nhan|benh\s+nhan|dia\s+chi|so\s+dien\s+thoai|"
    r"chan\s+doan|ma\s+benh\s+nhan|ma\s+bn|cccd|cmnd|so\s+ho\s+so|ma\s+ho\s+so)\s*:)"
)
# A line containing ONLY a PII label and punctuation (value sits on the next line, e.g. "Họ và tên:\nNGUYỄN VĂN AN").
VALUELESS_PII_HEADER = re.compile(
    r"^\W*(?:ho va ten(?: benh nhan)?|ho ten(?: benh nhan)?|ten benh nhan|benh nhan|nguoi benh|"
    r"khach hang|ten khach|nguoi mua|"
    r"dia chi(?: thuong tru| lien he)?|so dien thoai(?: lien he)?|dien thoai|so dt|sdt|dt|"
    r"so the bhyt|ma the bhyt|ma bhyt|so the|ma the|bhyt|"
    r"cmnd|cccd|can cuoc|ma so|ma benh nhan|ma bn|bn|"
    r"nam sinh|ngay sinh|tuoi|gioi tinh|can nang|"
    r"chan doan|ma icd(?:-?10)?|icd(?:-?10)?|"
    r"bac si(?: ke don| dieu tri| kham)?|bs|"
    r"email|so ho so|ma ho so)\W*$"
)
PHONE = re.compile(r"(?<!\d)(?:\+?84|0)(?:[\s.-]?\d){8,10}(?!\d)")
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+")
LONG_ID = re.compile(r"(?<!\d)\d{9,}(?!\d)")
# Guard so an empty PII header on a form never accidentally drops the first medicine line underneath it.
_DRUG_SIGNAL = re.compile(
    r"\d+(?:[.,]\d+)?\s*(?:mg|mcg|ug|µg|ml|ui|iu|%)(?![a-z])"
    r"|\d+\s*(?:vien nen bao phim|vien nen|vien nang|vien sui|vien|goi|ong|chai|tuyp|giot|nang|hop)\b"
)


def is_personal(line: str) -> bool:
    n = norm(line)
    return bool(
        PERSONAL_LABEL.match(n)
        or INLINE_PERSONAL_LABEL.search(n)
        or PHONE.search(line)
        or EMAIL.search(line)
        or LONG_ID.search(line)
    )


def is_valueless_personal_header(line: str) -> bool:
    return bool(VALUELESS_PII_HEADER.match(norm(line)))


def _looks_like_medicine_line(line: str) -> bool:
    return bool(_DRUG_SIGNAL.search(norm(line)))


def remove_personal_lines(text: str) -> str:
    kept: list[str] = []
    skip_next = False
    for ln in (text or "").splitlines():
        if is_personal(ln):
            skip_next = is_valueless_personal_header(ln)
            continue
        if skip_next:
            if not ln.strip():
                continue
            skip_next = False
            if not _looks_like_medicine_line(ln):
                continue
        kept.append(ln)
    return "\n".join(kept)
