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
    // Extrayendo los datos de los JOINs de Supabase de forma segura
    final unitData = json['units'] ?? {};
    final receiptData = json['receipts'] ?? {};

    return PaymentModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      unitId: json['unit_id'] ?? '',
      receiptId: json['receipt_id'] ?? '',
      paymentMethod: json['payment_method'] ?? 'N/A',
      bankName: json['bank_name'] ?? 'N/A',
      referenceNumber: json['reference_number'] ?? 'N/A',
      amount: double.tryParse(json['amount'].toString()) ?? 0.0,
      paymentDate: json['payment_date'] ?? '',
      status: json['status'] ?? 'under_review',
      tower: unitData['tower'] ?? 'Torre',
      unitNumber: unitData['unit_number'] ?? 'N/A',
      ownerName: unitData['owner_name'] ?? 'Sin asignar',
      receiptPeriod: receiptData['period'] ?? 'N/A',
    );
  }
}