/// Phone numbers as people type them.
library;

/// [typed] as `+919876543210`: spaces and dashes go, and an Indian number
/// without its code gets +91. Null when it cannot be a phone number.
String? fullPhoneNumber(String typed) {
  String n = typed.replaceAll(RegExp(r'[\s().-]'), '');
  if (n.startsWith('00')) n = '+${n.substring(2)}';
  if (!n.startsWith('+')) {
    if (RegExp(r'^[6-9]\d{9}$').hasMatch(n)) {
      n = '+91$n';
    } else if (RegExp(r'^0[6-9]\d{9}$').hasMatch(n)) {
      n = '+91${n.substring(1)}';
    } else if (RegExp(r'^91[6-9]\d{9}$').hasMatch(n)) {
      n = '+$n';
    } else {
      return null;
    }
  }
  if (n.startsWith('+91') && !RegExp(r'^\+91[6-9]\d{9}$').hasMatch(n)) return null;
  return RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(n) ? n : null;
}
