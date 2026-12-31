/// Helper parsing JSON aman terhadap nilai numerik yang dibungkus String.
///
/// Backend (Laravel) sering mengembalikan kolom numerik seperti latitude /
/// longitude (decimal) sebagai String JSON (mis. "-7.05407820"), sehingga cast
/// langsung `as num` / `as double` memunculkan
/// "type 'String' is not a subtype of type 'num?' in type cast".
/// Helper ini menerima baik num maupun String dan mengembalikan null bila gagal.
double? parseDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int? parseInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}
