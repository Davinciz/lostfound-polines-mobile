import 'package:campus_lostfound_mobile/utils/display_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cases = <(String?, String?, String)>[
    ('Dorama Aster Galaksi', 'Dorama', 'DA'),
    ('Tsaqif Satria', 'Tsaqif', 'TS'),
    ('Dorama [0.00.00.0.00]', 'Dorama', 'D'),
    ('Dorama [IK-2B] Aster', 'Dorama', 'DA'),
    ('Dorama Aster [0.00.00.0.00]', 'Dorama', 'DA'),
    ('Dorama (Mahasiswa) Galaksi', 'Dorama', 'DG'),
    ('[IK-2B] Dorama Aster', 'Dorama', 'DA'),
    ('Dorama [3.34.24]', 'Dorama', 'D'),
    ('Dorama[IK-2B]Aster', 'Dorama', 'DA'),
    ('[0.00.00.0.00]', null, '?'),
    ('   ', null, '?'),
    ('', null, '?'),
    (null, null, '?'),
    ('123 ★ Dorama A12 # 😀 Aster', 'Dorama', 'DA'),
    ('123 ٣٤ #★ 🚀', null, '?'),
    ('“élodie” d’Arcy', 'élodie', 'ÉD'),
    ('e\u0301lodie Anne-Marie', 'e\u0301lodie', 'E\u0301A'),
    ('李 小龍', '李', '李小'),
    ('ßara anita', 'ßara', 'ẞA'),
  ];

  for (final (name, firstName, initials) in cases) {
    test('nama "$name" menghasilkan inisial $initials', () {
      expect(displayFirstName(name), firstName);
      expect(displayInitials(name), initials);
    });
  }
}
