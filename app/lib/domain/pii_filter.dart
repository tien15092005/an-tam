/// Lines that identify a person are removed on the phone, before the text leaves it (plan §8).
/// The AI service runs the same check again (ai-service/app/parsing/privacy.py).
String _foldVi(String input) {
  const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final lower = input.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

const _piiHeaderCore =
    r'ho va ten benh nhan|ho ten benh nhan|ho ten|ho va ten|ten benh nhan|benh nhan|nguoi benh|'
    r'khach hang|ten khach|nguoi mua|dia chi thuong tru|dia chi|'
    r'so dien thoai|dien thoai|so dt|sdt|dt|'
    r'so the bhyt|ma so bhyt|ma the bhyt|ma bhyt|so the|ma the|bhyt|'
    r'cmnd|cccd|can cuoc cong dan|can cuoc|ma so|ma benh nhan|ma bn|bn|'
    r'nam sinh|ngay sinh|tuoi|gioi tinh|can nang|'
    r'chan doan benh|chan doan|ma icd|icd|email|so ho so|ma ho so|'
    r'bac si ke don|bac si kham benh|bac si dieu tri|bac si kham|bac si|bs';

final _personalLabelStart = RegExp(
  r'^\W*(ho va ten benh nhan|ho ten benh nhan|ho ten|ho va ten|ten benh nhan|benh nhan|nguoi benh|'
  r'khach hang|ten khach|nguoi mua|dia chi thuong tru|dia chi|'
  r'so dien thoai|dien thoai|so dt|sdt|dt(?=\s*[:.\-\d]|$)|'
  r'so the bhyt|ma so bhyt|ma the bhyt|ma bhyt|so the|ma the|bhyt|'
  r'cmnd|cccd|can cuoc cong dan|can cuoc|ma so|ma benh nhan|ma bn|bn(?=\s*[:.]|$)|'
  r'nam sinh|ngay sinh|tuoi|gioi tinh|can nang|'
  r'chan doan benh|chan doan|ma icd|icd|email|so ho so|ma ho so|'
  r'bac si ke don|bac si kham benh|bac si dieu tri|bac si kham|bac si|bs(?=\s*[.:]|$))\b',
);

final _personalLabelMid = RegExp(
  r'(?:^|[\s|,;/(\[-])('
  r'bn\s*[:.]|'
  r'ma\s+bhyt\b|bhyt\b|'
  r'so\s+dt\b|sdt\b|'
  r'icd(?:\s*-?\s*10)?\b|'
  r'bs\s*[.:]|bac\s+si\b|'
  r'ho\s+va\s+ten\b|ho\s+ten\b|ten\s+benh\s+nhan\b|dia\s+chi\b|'
  r'so\s+dien\s+thoai\b|dien\s+thoai\b|'
  r'cmnd\b|cccd\b|can\s+cuoc\b|ma\s+bn\b|ma\s+benh\s+nhan\b|'
  r'chan\s+doan\b|so\s+ho\s+so\b|ma\s+ho\s+so\b'
  r')',
);

final _valueLessPiiHeader = RegExp('^\\W*($_piiHeaderCore)\\W*\$');

final _phone = RegExp(r'(?<!\d)(?:\+?84|0)(?:[\s.-]?\d){8,10}(?!\d)');
final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
final _longId = RegExp(r'(?<!\d)\d{9,}(?!\d)');
// Guard so an empty PII header on a form never accidentally drops the first medicine line underneath it.
final _drugSignal = RegExp(
  r'\d+(?:[.,]\d+)?\s*(?:mg|mcg|ug|µg|ml|ui|iu|%)(?![a-z])'
  r'|\d+\s*(?:vien nen bao phim|vien nen|vien nang|vien sui|vien|goi|ong|chai|tuyp|giot|nang|hop)\b',
);

bool isPersonalLine(String line) {
  final folded = _foldVi(line);
  return _personalLabelStart.hasMatch(folded) ||
      _personalLabelMid.hasMatch(folded) ||
      _phone.hasMatch(line) ||
      _email.hasMatch(line) ||
      _longId.hasMatch(line);
}

bool _looksLikeMedicineLine(String folded) => _drugSignal.hasMatch(folded);

/// The text with personal lines dropped (including a value line immediately following a value-less
/// PII header such as "Họ và tên:\nNGUYỄN VĂN AN"), and how many lines were dropped.
({String text, int removed}) removePersonalLines(String text) {
  final lines = text.split(RegExp(r'\r?\n'));
  final kept = <String>[];
  var skipNext = false;
  var removed = 0;
  for (final line in lines) {
    final folded = _foldVi(line);
    if (isPersonalLine(line)) {
      skipNext = _valueLessPiiHeader.hasMatch(folded);
      removed++;
      continue;
    }
    if (skipNext) {
      if (folded.isEmpty) {
        kept.add(line);
        continue;
      }
      skipNext = false;
      if (!_looksLikeMedicineLine(folded)) {
        removed++;
        continue;
      }
    }
    kept.add(line);
  }
  return (text: kept.join('\n'), removed: removed);
}
