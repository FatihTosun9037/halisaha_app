/// Girdi rakamlarına göre E.164 üretir. Saklanan değer `+[1-9][0-9]{9,14}`
/// biçimindedir; bu ifade `profile_contacts_phone_number_format` ile aynıdır.
String? normalizePhoneNumber(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');

  if (digits.length == 11 && digits.startsWith('0')) {
    return '+90${digits.substring(1)}';
  }
  if (digits.length == 10 && digits.startsWith('5')) {
    return '+90$digits';
  }
  if (digits.length >= 10 && digits.length <= 15 && !digits.startsWith('0')) {
    return '+$digits';
  }

  return null;
}
