"""Plan §8 required prescription cases, plus packaging, invoices and the no-guessing rule."""
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.parsing import parse
from app.parsing.prescription import parse_prescription
from app.parsing.privacy import remove_personal_lines


def full_name(item: dict) -> str:
    return f"{item['name']} {item['strength']}" if item["strength"] else item["name"]


REQUIRED = [
    ("1. Amlodipin 5mg  30 viên\nNgày uống 1 lần, mỗi lần 1 viên, sáng sau ăn",
     "Amlodipin 5mg", "1 viên", ["07:30"], 30, "Uống sau ăn"),
    ("2) Metformin 500mg x 60 viên\nSáng 1 viên, Tối 1 viên, uống trong bữa ăn",
     "Metformin 500mg", "1 viên", ["07:30", "20:00"], 30, "Uống trong bữa ăn"),
    ("3. Paracetamol 500mg  SL: 10 viên  Ngày 2 lần, mỗi lần 1 viên. Dùng 5 ngày",
     "Paracetamol 500mg", "1 viên", ["07:30", "19:30"], 5, None),
    ("4. Vitamin B1 B6 B12 hộp 30 viên - Ngày uống 1 lần",
     "Vitamin B1 B6 B12", None, ["07:30"], 30, None),
    ("5. Omeprazol 20mg 14 viên. Uống 1 viên/lần, 2 lần/ngày trước ăn 30 phút",
     "Omeprazol 20mg", "1 viên", ["07:30", "19:30"], 7, "Uống trước ăn"),
    ("6. Losartan 50mg\nSáng: 1/2 viên",
     "Losartan 50mg", "1/2 viên", ["07:30"], None, None),
]


@pytest.mark.parametrize("text,name,dosage,times,days,note", REQUIRED)
def test_required_prescription_cases(text, name, dosage, times, days, note):
    [item] = parse_prescription(text)
    assert full_name(item) == name
    assert item["dosage"] == dosage
    assert item["times"] == times
    assert item["days"] == days
    assert item["note"] == note


def test_the_whole_list_at_once_with_header_and_advice():
    text = "ĐƠN THUỐC\nHọ tên: Nguyễn Văn A   Tuổi: 70\nChẩn đoán: Tăng huyết áp\n" + \
        "\n".join(r[0] for r in REQUIRED) + "\nLời dặn:\n1. Ăn nhạt, tập thể dục nhẹ\n2. Tái khám sau 1 tháng"
    items = parse_prescription(text)
    assert [full_name(i) for i in items] == [r[1] for r in REQUIRED]


def test_without_diacritics_parses_the_same():
    [item] = parse_prescription("2) Metformin 500mg x 60 vien\nSang 1 vien, Toi 1 vien, uong trong bua an")
    assert (full_name(item), item["dosage"], item["times"], item["days"], item["note"]) == \
        ("Metformin 500mg", "1 viên", ["07:30", "20:00"], 30, "Uống trong bữa ăn")


@pytest.mark.parametrize("text", ["", "Họ tên: Trần Thị B\nChẩn đoán: viêm họng\nLời dặn: uống nhiều nước",
                                  "Cảm ơn quý khách", "Tái khám ngày 20/11"])
def test_text_without_medicines_gives_nothing(text):
    assert parse_prescription(text) == []


def test_never_invents_times_or_dosage_the_paper_does_not_give():
    [item] = parse_prescription("1. Atorvastatin 10mg 30 viên")
    assert item["times"] == [] and item["dosage"] is None and item["days"] is None
    assert set(item["uncertain"]) == {"times", "dosage", "days"}
    assert item["confidence"] < 0.5


def test_packaging_gives_name_and_strength_but_never_how_to_take_it():
    text = "THUỐC BÁN THEO ĐƠN\nHộp 3 vỉ x 10 viên nén bao phim\nAmlodipin 5mg\nSĐK: VD-12345-10\nHSD: 12/2027"
    [item] = parse("PACKAGE", text)
    assert full_name(item) == "Amlodipin 5mg"
    assert item["quantity"] == 30
    assert item["times"] == [] and item["dosage"] is None and item["days"] is None


def test_invoice_lists_medicines_and_drops_the_buyer_and_prices():
    text = ("NHÀ THUỐC AN KHANG\nHÓA ĐƠN BÁN LẺ\nKhách hàng: Lê Văn C\nSĐT: 0912 345 678\n"
            "1. Metformin 500mg  2 hộp  120.000\n2. Vitamin C 500mg 1 lọ 45.000\nTổng tiền: 165.000đ")
    items = parse("INVOICE", text)
    assert [(full_name(i), i["quantity"]) for i in items] == [("Metformin 500mg", 2), ("Vitamin C 500mg", 1)]
    assert all(i["times"] == [] for i in items)


def test_personal_lines_are_removed_before_parsing():
    text = "Họ tên: Nguyễn Văn A\nĐịa chỉ: 12 Lê Lợi\nĐT 0987654321\nBHYT: HC4790123456789\nAmlodipin 5mg 30 viên"
    kept = remove_personal_lines(text)
    assert "Nguyễn" not in kept and "0987" not in kept and "Lê Lợi" not in kept and "BHYT" not in kept
    assert "Amlodipin" in kept


def test_other_documents_use_the_same_no_guess_rules():
    [item] = parse("OTHER", "Losartan 50mg")
    assert full_name(item) == "Losartan 50mg" and item["times"] == []


client = TestClient(app)


def test_parse_endpoint_requires_the_service_token(monkeypatch):
    monkeypatch.setenv("AI_SERVICE_TOKEN", "t")
    body = {"document_type": "PRESCRIPTION", "text": "6. Losartan 50mg\nSáng: 1/2 viên"}
    assert client.post("/v1/documents/parse", json=body).status_code == 401
    r = client.post("/v1/documents/parse", json=body, headers={"X-Service-Token": "t"})
    assert r.status_code == 200
    item = r.json()["items"][0]
    assert item["name"] == "Losartan" and item["strength"] == "50mg" and item["times"] == ["07:30"]
    assert "days" in item["uncertain"]


def test_parse_endpoint_rejects_unknown_types_and_huge_text(monkeypatch):
    monkeypatch.setenv("AI_SERVICE_TOKEN", "t")
    h = {"X-Service-Token": "t"}
    assert client.post("/v1/documents/parse", json={"document_type": "X", "text": "a"}, headers=h).status_code == 422
    assert client.post("/v1/documents/parse", json={"document_type": "OTHER", "text": "a" * 9000}, headers=h).status_code == 422


def test_the_evaluation_set_never_sees_invented_dosage_or_times():
    from evaluation.evaluate import evaluate
    result = evaluate("all")
    assert result["count"] >= 30
    assert sum(c["invented"] for c in result["by_type"].values()) == 0


def test_ocr_reading_a_zero_as_the_letter_o_is_repaired():
    # Seen on the emulator with ML Kit: "Metformin 500mg" read as "Metformin 50Omg".
    [item] = parse("PRESCRIPTION", "2. Metformin 50Omg x 6O viên\nSáng 1 viên, Tối 1 viên")
    assert (item["name"], item["strength"], item["quantity"], item["days"]) == ("Metformin", "500mg", 60, 30)
    [word] = parse("PACKAGE", "Omeprazol 20mg\nHộp 2 vỉ x 7 viên")
    assert word["name"] == "Omeprazol"  # letters in words stay letters


def test_invoice_row_numbers_without_a_dot_are_not_part_of_the_name():
    items = parse("INVOICE", "STT Ten hang SL Thanh tien\n1 Amlodipin 5mg 3 vi 30.000\n12 Losartan 50mg 2 vi 40.000")
    assert [(i["name"], i["strength"], i["quantity"]) for i in items] == [("Amlodipin", "5mg", 3), ("Losartan", "50mg", 2)]


def test_package_name_and_strength_on_two_lines_are_read_together():
    items = parse("PACKAGE", "Atorvastatin\n20 mg\nHộp 3 vỉ x 10 viên nén bao phim")
    assert [(i["name"], i["strength"], i["quantity"]) for i in items] == [("Atorvastatin", "20mg", 30)]
    # A strength line under a noise line (e.g. "Thành phần") is not glued to it.
    items = parse("PACKAGE", "Calci D3\nThành phần:\n500 mg\nHộp 6 vỉ x 10 viên")
    assert items[0]["name"] == "Calci D3"


@pytest.mark.parametrize("text,expected", [
    ("ATORVASTATIN\nViên nén bao phim\n20 mg\nHộp 3 vỉ x 10 viên", ("ATORVASTATIN", "20mg", 30)),
    ("PANADOL\nHộp 15 vỉ x 12 viên\n500 mg", ("PANADOL", "500mg", 180)),
    ("Calci D3\nThành phần:\n500 mg\nHộp 6 vỉ x 10 viên", ("Calci D3", None, 60)),  # an ingredient amount
])
def test_a_form_or_pack_line_between_name_and_strength_does_not_take_the_name(text, expected):
    items = parse("PACKAGE", text)
    assert [(i["name"], i["strength"], i["quantity"]) for i in items] == [expected]


def test_invoice_quantity_written_first_is_kept_and_not_part_of_the_name():
    items = parse("INVOICE", "2 hộp Amlodipin 5mg 100.000\n3 vỉ Losartan 50mg 45.000")
    assert [(i["name"], i["strength"], i["quantity"]) for i in items] == [("Amlodipin", "5mg", 2), ("Losartan", "50mg", 3)]


def test_decomposed_vietnamese_text_is_read_like_composed_text():
    import unicodedata
    text = "1. Thuốc bổ Mộc Hoa 500mg 2 hộp 90.000"
    assert parse("INVOICE", unicodedata.normalize("NFD", text)) == parse("INVOICE", text)


# --- Clinical safety & PII regression tests (Mục tiêu 1) ---

@pytest.mark.parametrize("text,expected_times,expected_dosage,expected_days", [
    ("1. Metformin 500mg 60 viên\nSáng: 1 viên, Trưa: 0, Chiều: 0, Tối: 1 viên",
     ["07:30", "20:00"], "1 viên", 30),
    ("1. Metformin 500mg 60 viên\nSáng 1, Trưa 0, Tối 1",
     ["07:30", "20:00"], "1 viên", 30),
    ("1. Atorvastatin 20mg 30 viên\nSáng: 0 viên, Trưa: 0, Chiều: 0, Tối: 1 viên",
     ["20:00"], "1 viên", 30),
    ("1. Amlodipin 5mg 30 vien\nSang: 1, Trua: 0, Chieu: 0, Toi: 0",
     ["07:30"], "1 viên", 30),
    ("1. Metformin 500mg 30 viên\nSáng: 1, Trưa: -, Chiều: -, Tối: 1",
     ["07:30", "20:00"], "1 viên", 15),
])
def test_zero_slot_hospital_tables_never_emit_zero_sessions(text, expected_times, expected_dosage, expected_days):
    [item] = parse_prescription(text)
    assert item["times"] == expected_times
    assert item["dosage"] == expected_dosage
    assert item["days"] == expected_days
    assert item["uncertain"] == []


def test_all_zero_sessions_emit_no_times_and_flag_uncertain():
    [item] = parse_prescription("1. Metformin 500mg 30 viên\nSáng: 0, Trưa: 0, Chiều: 0, Tối: 0")
    assert item["times"] == []
    assert item["dosage"] is None
    assert {"times", "dosage", "days"}.issubset(set(item["uncertain"]))


@pytest.mark.parametrize("text,expected_dosage,expected_times,expected_days", [
    ("Warfarin 2mg / Tối 3/4 viên", "3/4 viên", ["20:00"], None),
    ("1. Warfarin 2mg 30 viên\nTối 3/4 viên", "3/4 viên", ["20:00"], 40),
    ("1. Digoxin 0.25mg 10 viên\nSáng 1/3 viên", "1/3 viên", ["07:30"], 30),
    ("1. Prednisolon 5mg 20 viên\nSáng 2/3 viên", "2/3 viên", ["07:30"], 30),
    ("1. Prednisolon 5mg 30 viên\nSáng 3/2 viên", "3/2 viên", ["07:30"], 20),
    ("1. Losartan 50mg 30 viên\nSáng ¾ viên", "3/4 viên", ["07:30"], 40),
    ("1. Warfarin 2mg 30 viên\nNgày 1 lần, mỗi lần 3/4 viên", "3/4 viên", ["07:30"], 40),
    ("1. Warfarin 2mg 30 viên\nUống 3/4 viên/lần, 1 lần/ngày", "3/4 viên", ["07:30"], 40),
])
def test_general_fractions_parse_exact_dosage_and_days(text, expected_dosage, expected_times, expected_days):
    [item] = parse_prescription(text)
    assert item["dosage"] == expected_dosage
    assert item["times"] == expected_times
    assert item["days"] == expected_days


@pytest.mark.parametrize("text,expected_days", [
    ("1. Paracetamol 500mg 20 viên\nUống khi sốt, dùng tới 4 ngày", 4),
    ("1. Paracetamol 500mg 20 vien\nUong khi sot, dung toi 4 ngay", 4),
    ("1. Amlodipin 5mg 30 viên\nĐổi sang loại mới", None),
    ("1. Amlodipin 5mg 30 vien\nDoi sang loai moi", None),
    ("1. Amlodipin 5mg 30 viên\nChuyển sang thuốc khác nếu ho khan", None),
    ("1. Paracetamol 500mg 20 viên\nUống khi sốt, tối đa 4 viên/ngày", None),
    ("1. Paracetamol 500mg 20 viên\nUống khi sốt, tối đa 4 lần/ngày", None),
    ("1. Dầu tỏi 500mg 30 viên\nUống khi cần", None),
    ("1. Amlodipin 5mg 30 viên\nTránh ánh sáng", None),
    ("1. Paracetamol 500mg 20 viên\nChiêu với nước ấm khi sốt", None),
])
def test_homonym_collisions_and_prn_never_invent_times_or_dosage(text, expected_days):
    [item] = parse_prescription(text)
    assert item["times"] == []
    assert item["dosage"] is None
    assert item["days"] == expected_days
    assert "times" in item["uncertain"]
    assert "dosage" in item["uncertain"]


@pytest.mark.parametrize("text,expected_times,expected_days", [
    ("1. Metformin 500mg 30 viên\nSáng 1 viên, Tối 1/2 viên", ["07:30", "20:00"], 20),
    ("Metformin 500mg 30 viên / Sáng 1 viên, Tối 1/2 viên", ["07:30", "20:00"], 20),
    ("1. Metformin 500mg 30 viên\nSáng: 1 viên, Trưa: 0, Chiều: 0, Tối: 1/2 viên", ["07:30", "20:00"], 20),
    ("1. Metformin 500mg 30 viên\nSáng 2 viên, Trưa 1 viên, Tối 1 viên", ["07:30", "11:30", "20:00"], 8),
    ("1. Metformin 500mg\nSáng 1 viên, Tối 1/2 viên", ["07:30", "20:00"], None),
])
def test_asymmetric_session_dosages_force_caregiver_review(text, expected_times, expected_days):
    [item] = parse_prescription(text)
    assert item["dosage"] is None
    assert item["times"] == expected_times
    assert item["days"] == expected_days
    assert "dosage" in item["uncertain"]
    assert item["confidence"] < 0.85


def test_multiline_pii_headers_drop_following_value_lines():
    text = (
        "ĐƠN THUỐC\n"
        "Họ và tên:\n"
        "NGUYỄN VĂN AN\n"
        "Địa chỉ:\n"
        "12 Lê Lợi, Q1\n"
        "Bệnh nhân:\n"
        "TRẦN THỊ BÌNH\n"
        "1. Amlodipin 5mg 30 viên\n"
        "Sáng 1 viên"
    )
    kept = remove_personal_lines(text)
    for leaked in ("Họ và tên", "NGUYỄN VĂN AN", "Địa chỉ", "12 Lê Lợi", "Bệnh nhân", "TRẦN THỊ BÌNH"):
        assert leaked not in kept
    assert "Amlodipin 5mg 30 viên" in kept
    [item] = parse("PRESCRIPTION", text)
    assert full_name(item) == "Amlodipin 5mg"
    assert item["times"] == ["07:30"] and item["dosage"] == "1 viên"


def test_multiline_pii_edge_cases_and_inline_vn_labels():
    text = (
        "Họ và tên:\n"
        "Địa chỉ:\n"
        "12 Lô B, Q1\n"
        "Khoa Nội - BN: Lê Văn D\n"
        "Thẻ khám | Mã BHYT: DN4790123456\n"
        "Số thẻ BHYT: HC401\n"
        "Liên hệ Số ĐT: 0912345678\n"
        "Khách lẻ - SĐT: 0987654321\n"
        "Bệnh chính ICD: I10 Tăng huyết áp\n"
        "Chẩn đoán (ICD-10): E11.9\n"
        "Người kê đơn: BS. Trần Văn E\n"
        "Ký tên: Bác sĩ Phạm Thị F\n"
        "Địa chỉ:\n"
        "1. Losartan 50mg 30 viên\n"
        "Sáng 1 viên"
    )
    kept = remove_personal_lines(text)
    for leaked in ("Lô B", "Lê Văn D", "BHYT", "0912", "0987", "ICD", "Trần Văn E", "Phạm Thị F"):
        assert leaked not in kept
    # An empty PII header directly above a real drug line must NOT drop the drug line.
    assert "Losartan 50mg 30 viên" in kept


def test_evaluation_set_meets_accuracy_floor():
    from evaluation.evaluate import FIELDS, evaluate
    result = evaluate("all")
    assert result["count"] >= 30
    for doc_type, counts in result["by_type"].items():
        assert counts["invented"] == 0, f"{doc_type} invented dosage or times"
        assert counts["predicted"] == counts["matched"], f"{doc_type} predicted extra items"
        assert counts["matched"] / counts["expected"] >= 0.95, f"{doc_type} recall below 95%"
        for field in FIELDS:
            assert counts[field] / counts["matched"] >= 0.95, f"{doc_type}.{field} accuracy below 95%"
