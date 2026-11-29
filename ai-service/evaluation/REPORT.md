# Đánh giá bộ đọc giấy tờ thuốc (Giai đoạn 8)

Bộ mẫu: `evaluation/samples.jsonl`, **34 mẫu tự soạn** (14 toa thuốc, 11 bao bì, 9 hóa đơn), không có dữ liệu thật. Mỗi mẫu thuộc nhóm `dev` (dùng khi viết luật) hoặc `test` (chỉ chạy để báo cáo, không sửa luật theo nhóm này).

Chạy lại: `python -X utf8 -m evaluation.evaluate --split all --write` trong thư mục `ai-service`.

Cách tính: thuốc được ghép theo tên (không phân biệt dấu, hoa thường). Với thuốc ghép được, mỗi trường so khớp chính xác; trường mà giấy tờ không ghi thì phải để trống mới tính là đúng. **Tự bịa** đếm số lần đoán liều hoặc giờ uống khi giấy không ghi, phải bằng 0.

## Bản nền (luật, `baseline-rules-v3`)

### Nhóm dev

| Loại | Mẫu | Thuốc đúng tên / cần tìm | Thừa | strength | dosage | times | days | quantity | Tự bịa |
|---|---|---|---|---|---|---|---|---|---|
| INVOICE | 5 | 10/10 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |
| PACKAGE | 6 | 6/6 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |
| PRESCRIPTION | 7 | 10/10 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |

### Nhóm test

| Loại | Mẫu | Thuốc đúng tên / cần tìm | Thừa | strength | dosage | times | days | quantity | Tự bịa |
|---|---|---|---|---|---|---|---|---|---|
| INVOICE | 4 | 8/8 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |
| PACKAGE | 5 | 5/5 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |
| PRESCRIPTION | 7 | 12/12 | 0 | 100% | 100% | 100% | 100% | 100% | 0 |

## Nhận xét

- Toa thuốc: đúng mọi trường trên cả hai nhóm, kể cả bản không dấu, dòng hành chính và phần "Lời dặn" đánh số.
- Không lần nào tự bịa liều hay giờ uống. Thuốc không ghi cách dùng được trả về với liều, giờ, số ngày để trống và nằm trong `uncertain`, màn hình duyệt tô nổi bật để người con tự điền.
- **Sửa ngày 30/11/2026 (`baseline-rules-v2`):** 2 lỗi trước đây ở nhóm test đã được sửa bằng luật chung, kèm 2 mẫu dev mới (`iv09`, `pk11`) cho đúng hai kiểu này:
  - Hóa đơn đánh số mà không có dấu chấm ("1 Amlodipin 5mg 3 vỉ"): bỏ số thứ tự đứng đầu dòng khi theo sau là chữ.
  - Bao bì in tên và hàm lượng trên hai dòng riêng ("Atorvastatin" / "20 mg"): ghép lại thành một. Dòng chỉ có hàm lượng không bao giờ bị coi là tên thuốc.
  - Đã sửa nhãn của mẫu `pk06`: hàm lượng "20 mg" có in trên hộp, nên kết quả đúng phải là `20mg` chứ không để trống.
- **Sửa tiếp `baseline-rules-v3` (bản review sau chỉ ra v2 làm hỏng):**
  - Hàm lượng in cách tên một dòng dạng bào chế hoặc quy cách ("ATORVASTATIN" / "Viên nén bao phim" / "20 mg") giờ gắn đúng vào tên thuốc, không còn gắn nhầm vào dòng dạng bào chế hay quy cách hộp.
  - Hàm lượng nằm dưới "Thành phần:" không bị coi là hàm lượng của thuốc.
  - Hóa đơn ghi số lượng trước tên ("2 hộp Amlodipin 5mg") giữ đúng số lượng.
  - Chữ tiếng Việt dạng tách dấu (NFD) được đọc như dạng thường.
- **Lưu ý trung thực:** các kiểu lỗi trên được phát hiện nhờ nhóm test và các bản review, nên với những kiểu này nhóm test không còn là phép thử "chưa từng thấy". Con số 100% ở trên chỉ nói rằng luật đúng với các mẫu tự soạn. Muốn biết độ chính xác thật thì phải thử với giấy tờ thật.
- Người con luôn sửa được mọi trường trên màn hình duyệt, nên các lỗi này không tạo thuốc sai nếu không được duyệt.

## Thử mô hình

Kế hoạch (mục 8, bước 3) cho phép thử mô hình cục bộ hoặc LLM, nhưng **dịch vụ AI bên ngoài phải được nhóm đồng ý** vì văn bản (dù đã lọc thông tin cá nhân) sẽ rời khỏi máy chủ, và có chi phí. Chưa có quyết định này nên chưa thử. Khi nhóm đồng ý, chỉ cần viết một hàm `parser(document_type, text)` mới và chạy `evaluate(split, parser=...)` để so với bảng trên; chỉ dùng nếu tốt hơn bản nền.
