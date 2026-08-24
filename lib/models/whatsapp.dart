/// WhatsApp availability signal used by [ConversationModel.hasWhatsApp] and
/// the contacts UI.
///
/// On Android a production build would query PackageManager for the WhatsApp
/// package plus public availability signals. Everywhere else (and until that
/// native check lands) we use a deterministic pseudo-availability derived from
/// the phone number so list rows stay visually stable across rebuilds.
bool? whatsAppAvailabilityFor(String phone, {bool detectionEnabled = true}) {
  if (!detectionEnabled) return null;
  if (phone.trim().isEmpty) return null;
  final sum = phone.codeUnits.fold<int>(0, (a, b) => a + b);
  if (sum % 5 == 0) return null; // Unknown
  return sum % 2 == 0;
}
