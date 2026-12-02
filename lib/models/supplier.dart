class Supplier {
  final int? id;
  final String supplierCode;
  final String name;
  final String? companyName;
  final String? representativeName;
  final String? phone;
  final String? altPhone;
  final String? address;
  final String? district;
  final String? upazila;
  final String? marketLocation;
  final String? email;
  final String? notes;
  final String createdAt;
  final String updatedAt;

  const Supplier({
    this.id,
    required this.supplierCode,
    required this.name,
    this.companyName,
    this.representativeName,
    this.phone,
    this.altPhone,
    this.address,
    this.district,
    this.upazila,
    this.marketLocation,
    this.email,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayTitle =>
      (companyName != null && companyName!.trim().isNotEmpty)
      ? '$name (${companyName!})'
      : name;

  String get locationSummary {
    final parts = [
      marketLocation,
      upazila,
      district,
    ].where((e) => e != null && e.trim().isNotEmpty).cast<String>().toList();
    return parts.join(', ');
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'supplier_code': supplierCode,
    'name': name,
    'company_name': companyName,
    'representative_name': representativeName,
    'phone': phone,
    'alt_phone': altPhone,
    'address': address,
    'district': district,
    'upazila': upazila,
    'market_location': marketLocation,
    'email': email,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Supplier.fromMap(Map<String, dynamic> map) => Supplier(
    id: map['id'] as int?,
    supplierCode: map['supplier_code'] as String,
    name: map['name'] as String,
    companyName: map['company_name'] as String?,
    representativeName: map['representative_name'] as String?,
    phone: map['phone'] as String?,
    altPhone: map['alt_phone'] as String?,
    address: map['address'] as String?,
    district: map['district'] as String?,
    upazila: map['upazila'] as String?,
    marketLocation: map['market_location'] as String?,
    email: map['email'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
  );

  Supplier copyWith({
    int? id,
    String? supplierCode,
    String? name,
    String? companyName,
    String? representativeName,
    String? phone,
    String? altPhone,
    String? address,
    String? district,
    String? upazila,
    String? marketLocation,
    String? email,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      supplierCode: supplierCode ?? this.supplierCode,
      name: name ?? this.name,
      companyName: companyName ?? this.companyName,
      representativeName: representativeName ?? this.representativeName,
      phone: phone ?? this.phone,
      altPhone: altPhone ?? this.altPhone,
      address: address ?? this.address,
      district: district ?? this.district,
      upazila: upazila ?? this.upazila,
      marketLocation: marketLocation ?? this.marketLocation,
      email: email ?? this.email,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
