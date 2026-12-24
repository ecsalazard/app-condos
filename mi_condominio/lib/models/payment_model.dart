class PaymentModel {
  final String id;
  final String buildingId;
  final String unitId;
  final String receiptId;
  final String paymentMethod;
  final String bankName;
  final String referenceNumber;
  final double amount;
  final String paymentDate;
  final String status;

  // Datos relacionados (joins de Supabase)
  final String tower;
  final String unitNumber;
  final String ownerName;
  final String receiptPeriod;

  PaymentModel({
    required this.id,
    required this.buildingId,
    required this.unitId,
    required this.receiptId,
    required this.paymentMethod,
    required this.bankName,
    required this.referenceNumber,
    required this.amount,
    required this.paymentDate,
    required this.status,
    required this.tower,
    required this.unitNumber,
    required this.ownerName,
    required this.receiptPeriod,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    final rawUnits = json['units'];
    final Map<String, dynamic> unitData =
        rawUnits is Map ? Map<String, dynamic>.from(rawUnits) : <String, dynamic>{};

    final rawReceipts = json['receipts'];
    final Map<String, dynamic> receiptData = rawReceipts is Map
        ? Map<String, dynamic>.from(rawReceipts)
        : <String, dynamic>{};

    final rawAmount = json['amount'];
    final double parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

    return PaymentModel(
      id: json['id']?.toString() ?? '',
      buildingId: json['building_id']?.toString() ?? '',
      unitId: json['unit_id']?.toString() ?? '',
      receiptId: json['receipt_id']?.toString() ?? '',
      paymentMethod: json['payment_method']?.toString() ?? 'N/A',
      bankName: json['bank_name']?.toString() ?? 'N/A',
      referenceNumber: json['reference_number']?.toString() ?? 'N/A',
      amount: parsedAmount,
      paymentDate: json['payment_date']?.toString() ?? '',
      status: json['status']?.toString() ?? 'under_review',
      tower: unitData['tower']?.toString() ?? 'Torre',
      unitNumber: unitData['unit_number']?.toString() ?? 'N/A',
      ownerName: unitData['owner_name']?.toString() ?? 'Sin asignar',
      receiptPeriod: receiptData['period']?.toString() ?? 'N/A',
    );
  }
}