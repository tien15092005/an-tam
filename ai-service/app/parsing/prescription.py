"""Baseline parser for Vietnamese prescriptions, grown from the prototype's prescription.py.

Safety rules (plan §8):
  * Never invent what the paper does not say. Dosage and times are filled only when written; otherwise
    they stay empty and are listed in ``uncertain`` so the review screen highlights them.
  * Times come from named sessions ("sáng", "tối") or "N lần/ngày" using the plan's fixed suggestions.
  * Everything is a suggestion: the caregiver reviews and edits every field before anything is created.
"""
from fractions import Fraction
import re
import unicodedata

from .privacy import is_personal, remove_personal_lines
from .text import FORMS, ITEM_START, NUM, STRENGTH, clean_name, fmt_number, lines_of, norm, split_name_strength, to_number

SESSION_TIMES = {"sang": "07:30", "trua": "11:30", "chieu": "16:30", "toi": "20:00"}
ACCENTED_SESSIONS = {"sang": "sáng", "trua": "trưa", "chieu": "chiều", "toi": "tối"}
TIMES_PER_DAY = {
    1: ["07:30"],
    2: ["07:30", "19:30"],
    3: ["07:30", "11:30", "19:30"],
    4: ["07:00", "11:00", "15:00", "20:00"],
}

# Header / administrative lines: never a medicine.
SKIP_LINE = re.compile(
    r"^\W*(don thuoc|toa thuoc|ho ten|ho va ten|tuoi|gioi tinh|dia chi|chan doan|ma (so|benh)|so the|bac si|"
    r"ngay kham|benh vien|phong kham|khoa\b|so dien thoai|sdt|nam sinh|can nang|ky ten|ngay \d{1,2}\s*[/.-]\s*\d|stt|ten thuoc)"
)
# After these, the rest is advice ("1. Ăn nhạt"), not medicines.
END_OF_LIST = re.compile(r"^\W*(loi dan|ghi chu|tai kham|luu y|dan do)")
UNITS = {"vien": "viên", "goi": "gói", "ong": "ống", "nang": "viên", "vien nang": "viên", "vien nen": "viên",
         "vien nen bao phim": "viên", "vien sui": "viên", "giot": "giọt", "ml": "ml"}

# Words before an unaccented session token that indicate a non-session homonym ("đổi sang", "dùng tới").
_UNACCENTED_BAD_BEFORE = {
    "sang": re.compile(r"\b(?:doi|chuyen|qua|di|ve|quay|buoc|nhay|tiep|mang|dem|dua|gui|lan|cat|tach)\s+$"),
    "toi": re.compile(r"\b(?:dung|keo|cho|di|den|len|xuong|sap|gan|tuan|thang|ngay|lan|dot|hen|kham)\s+$"),
    "chieu": re.compile(r"\b(?:chup|theo|mot|hai|ba|ca|nhieu|cac)\s+$"),
}
# Words after an unaccented session token that indicate a non-session phrase ("sang loại mới", "tới 4 ngày").
_UNACCENTED_BAD_AFTER = re.compile(
    r"^\s+(?:ngay|tuan|thang|nam|loai|thuoc|thu|khi|luc|bua|kham|het|do|day|kia|nay|mai|qua|roi|lai|ben|khac|moi|gio|phut)\b"
    r"|^\s*:?\s*\d+(?:[.,]\d+)?\s*(?:ngay|tuan|thang|nam|gio|phut|mg|mcg|ug|ui|iu|%|d|vnd|dong)\b"
)
_SESSION_AMOUNT = re.compile(
    rf"^\s*:?\s*(?:(?:uong|dung)\s+)?{NUM}(?!\s*(?:ngay|tuan|thang|nam|gio|phut|lan|mg|mcg|ug|ui|iu|%|d|vnd|dong)\b)"
)
_EMPTY_SLOT_DASH = re.compile(r"^\s*:\s*[-–—](?=\s|,|;|$)")


def _is_disqualified_session(key: str, before: str, after: str, accented: bool) -> bool:
    if key == "toi" and (
        re.match(r"^\s*(?:da|thieu)\b", after)
        or re.match(r"^\s+\d+(?:[.,]\d+)?\s*(?:ngay|tuan|thang|nam)\b", after)
    ):
        return True
    if key == "sang" and re.search(r"\banh\s+$", before):
        return True
    if key == "chieu" and re.match(r"^\s*(?:cao|dai|rong|ngang)\b", after):
        return True
    if accented:
        return False
    bad_before = _UNACCENTED_BAD_BEFORE.get(key)
    if bad_before and bad_before.search(before):
        return True
    if _UNACCENTED_BAD_AFTER.match(after):
        return True
    return False


def _has_schedule_context(before: str, after: str) -> bool:
    """Require an explicit dosage/schedule context before accepting an unaccented session keyword."""
    if _EMPTY_SLOT_DASH.match(after):
        return True
    if re.match(rf"^\s*:\s*{NUM}", after):
        return True
    if re.match(rf"^\s+(?:(?:uong|dung)\s+)?{NUM}\s*{FORMS}\b", after):
        return True
    if re.match(rf"^\s+{NUM}(?=\s*(?:[,;./)\-]|$|\b(?:sang|trua|chieu|toi|sau|truoc|trong|uong|an)\b))", after):
        return True
    if re.match(r"^\s+(?:truoc|sau|trong)\s+(?:khi\s+|bua\s+)?an\b", after):
        return True
    if re.search(r"\b(?:buoi|an)\s+$", before):
        return True
    if re.match(r"^\s*(?:[,/&\-]|va\b)\s*(?:sang|trua|chieu|toi)\b", after):
        return True
    if re.search(r"\b(?:sang|trua|chieu|toi)\s*(?:[,/&\-]|va)\s*$", before):
        return True
    return False


def _match_session(l_whole: str, key: str) -> tuple[bool, Fraction | float | None]:
    """Match accented Vietnamese session keywords first; only fall back to exact unaccented tokens
    (never different-accent homonyms like 'tới' or 'sàng') when clearly in a dosage/schedule context."""
    candidates: list[tuple[re.Match[str], bool]] = []
    accented_word = ACCENTED_SESSIONS[key]
    for m in re.finditer(rf"\b{accented_word}\b", l_whole):
        before = norm(l_whole[: m.start()])
        after = norm(l_whole[m.end():])
        if not _is_disqualified_session(key, before, after, accented=True):
            candidates.append((m, True))

    if not candidates:
        for m in re.finditer(rf"\b{key}\b", l_whole):
            before = norm(l_whole[: m.start()])
            after = norm(l_whole[m.end():])
            if _is_disqualified_session(key, before, after, accented=False):
                continue
            if _has_schedule_context(before, after):
                candidates.append((m, False))

    if not candidates:
        return False, None

    saw_zero = False
    for m, _ in candidates:
        after = norm(l_whole[m.end():])
        if _EMPTY_SLOT_DASH.match(after):
            saw_zero = True
            continue
        am = _SESSION_AMOUNT.match(after)
        if am:
            val = to_number(am.group(1))
            if val <= 0:
                saw_zero = True
            else:
                return True, val
    if saw_zero:
        return True, Fraction(0, 1)
    return True, None


def _has_any_session(text: str) -> bool:
    l_whole = unicodedata.normalize("NFC", text).lower()
    for key in ("sang", "trua", "chieu", "toi"):
        matched, amount = _match_session(l_whole, key)
        if matched and (amount is None or amount > 0):
            return True
    return False


def _to_fraction(v: Fraction | float | int) -> Fraction:
    return v if isinstance(v, Fraction) else Fraction(str(v))


def _looks_like_drug(text: str) -> bool:
    n = norm(text)
    return bool(
        re.search(STRENGTH, n)
        or re.search(rf"\d+\s*{FORMS}\b", n)
        or re.search(r"\blan\b", n)
        or _has_any_session(text)
    )


def split_blocks(text: str) -> list[list[str]]:
    """One block per medicine: numbered items when the list is numbered, otherwise one per strength line."""
    text = remove_personal_lines(unicodedata.normalize("NFC", text or ""))
    lines = []
    for ln in lines_of(text):
        n = norm(ITEM_START.sub("", ln))
        if END_OF_LIST.match(n):
            break
        if SKIP_LINE.match(n) or is_personal(ln):
            continue
        lines.append(ln)
    numbered = any(ITEM_START.match(ln) and re.search(r"[a-z]{3,}", norm(ln)) for ln in lines)
    blocks: list[list[str]] = []
    cur: list[str] | None = None
    for ln in lines:
        n = norm(ln)
        starts = bool(ITEM_START.match(ln)) if numbered else bool(re.search(STRENGTH, n))
        if starts and re.search(r"[a-z]{3,}", n):
            cur = [ln]
            blocks.append(cur)
        elif cur is not None:
            cur.append(ln)
    return [b for b in blocks if _looks_like_drug(" ".join(b))]


def _name_part(first: str) -> str:
    n_first = norm(first)
    m = re.search(STRENGTH, n_first)
    if m:
        return first[: m.end()]
    cut = re.search(r"\s(x\s*\d|sl\b|so luong|hop|vi\b|lo\b|chai|tuyp|-|\d+\s*" + FORMS + r"\b)", n_first)
    return first[: cut.start()] if cut else first


def parse_block(block: list[str]) -> dict | None:
    first = ITEM_START.sub("", block[0]).strip()
    whole = " ".join([first] + block[1:])
    l_whole = unicodedata.normalize("NFC", whole).lower()
    n_whole = norm(whole)
    n_first = norm(first)

    name, strength = split_name_strength(_name_part(first))
    if len(name) < 2:
        return None

    # "Sáng 1 viên, Tối 1/2 viên" / "Sáng: 1, Trưa: 0, Chiều: 0, Tối: 1"
    session_doses: dict[str, Fraction | float | None] = {}
    for key in ("sang", "trua", "chieu", "toi"):
        matched, amount = _match_session(l_whole, key)
        if not matched:
            continue
        if amount is not None and amount <= 0:
            # Zero-slot table entry (e.g. "Trưa: 0", "Chiều: 0"): do not schedule a dose.
            continue
        session_doses[key] = amount

    sessions = list(session_doses.keys())
    explicit_session_doses = [v for v in session_doses.values() if v is not None]
    distinct_session_doses = set(explicit_session_doses)
    asymmetric = len(distinct_session_doses) > 1

    per_dose: Fraction | float | None = None
    if not asymmetric and len(distinct_session_doses) == 1:
        per_dose = next(iter(distinct_session_doses))

    pm = re.search(rf"moi lan\s*:?\s*{NUM}\s*{FORMS}?", n_whole) or re.search(rf"{NUM}\s*{FORMS}\s*/\s*lan", n_whole)
    if pm and not asymmetric:
        pm_val = to_number(pm.group(1))
        if pm_val > 0:
            per_dose = pm_val
    tm = (re.search(r"(?:ngay|/ngay)\D{0,12}?(\d)\s*lan", n_whole)
          or re.search(r"(\d)\s*lan\s*/\s*ngay", n_whole)
          or re.search(r"x\s*(\d)\s*lan", n_whole))
    if tm and (re.search(r"\btoi\s+da\s*$", n_whole[: tm.start()]) or "toi da" in tm.group(0)):
        tm = None
    times_per_day = int(tm.group(1)) if tm else None

    uncertain: list[str] = []
    if sessions:
        times = [SESSION_TIMES[s] for s in sessions]
    elif times_per_day in TIMES_PER_DAY:
        times = list(TIMES_PER_DAY[times_per_day])
    else:
        times = []  # not written: do not guess
        uncertain.append("times")

    # Total quantity on the first line: "30 viên", "SL: 10 viên", "x 60 viên", "hộp 30 viên".
    rest = n_first[len(norm(name)) + len(strength or ""):]
    qm = (re.search(r"(?:sl|so luong)\s*:?\s*(\d{1,4})", n_first)
          or re.search(rf"x\s*(\d{{1,4}})\s*{FORMS}\b", n_first)
          or re.search(rf"(?<!moi lan )(?<![\d/])(\d{{1,4}})\s*{FORMS}\b", rest))
    quantity = int(qm.group(1)) if qm else None

    days = None
    dm = (re.search(r"(?:dung|trong|uong|x|×)\s*(?:toi\s+)?(\d{1,3})\s*ngay\b", n_whole)
          or re.search(r"\b(\d{1,3})\s*ngay\b(?!\s*(?:uong|\d|lan))", n_whole))
    if dm:
        days = int(dm.group(1))
    elif quantity and times:
        if asymmetric:
            if len(explicit_session_doses) == len(sessions):
                daily_total = sum((_to_fraction(v) for v in explicit_session_doses), Fraction(0))
                days = max(1, round(Fraction(quantity) / daily_total))
            else:
                uncertain.append("days")
        elif per_dose is not None:
            daily_total = Fraction(len(times)) * _to_fraction(per_dose)
            days = max(1, round(Fraction(quantity) / daily_total))
        else:
            days = max(1, round(quantity / len(times)))
            uncertain.append("days")  # assumed one unit per dose
    else:
        uncertain.append("days")

    form = re.search(rf"\b{FORMS}\b", n_whole[len(n_first):] or n_whole) or re.search(rf"\b{FORMS}\b", n_whole)
    unit = UNITS.get(form.group(0) if form else "vien", "viên")
    dosage = f"{fmt_number(per_dose)} {unit}" if per_dose else None
    if dosage is None:
        uncertain.append("dosage")

    note = None
    if re.search(r"truoc (khi )?an", n_whole):
        note = "Uống trước ăn"
    elif re.search(r"trong (bua )?an", n_whole):
        note = "Uống trong bữa ăn"
    elif re.search(r"sau (khi )?an", n_whole):
        note = "Uống sau ăn"

    return {
        "name": clean_name(name),
        "strength": strength,
        "dosage": dosage,
        "times": times,
        "days": days,
        "quantity": quantity,
        "note": note,
        "confidence": round(max(0.2, 1.0 - 0.2 * len(uncertain)), 2),
        "uncertain": uncertain,
    }


def parse_prescription(text: str) -> list[dict]:
    items = []
    for block in split_blocks(text):
        item = parse_block(block)
        if item:
            items.append(item)
    return items[:20]
