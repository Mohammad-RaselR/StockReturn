class BusinessRuleException implements Exception {
  final String messageKey;
  final String? detail;

  const BusinessRuleException(this.messageKey, [this.detail]);

  @override
  String toString() => detail != null ? '$messageKey: $detail' : messageKey;
}
