/// The interface writes its numbers in Arabic digits.
String ar(Object value) => '$value'.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)),
);
