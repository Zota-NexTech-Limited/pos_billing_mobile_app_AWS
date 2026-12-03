/// Who is signed in – built from POST /auth/login and refreshed from GET /auth/me.
class AuthSessionModel {
  final String token;
  final String userId;
  final String fullName;
  final String email;
  final String phone;
  final String roleName;

  /// Store the session is bound to (login with a Warehouse Code). Empty = back-office session
  /// with no active store – same rule as the web: never auto-pick one.
  final String activeWarehouseId;
  final List<String> warehouseIds;

  // filled from GET /warehouse/:id
  final String warehouseName;
  final String warehouseCode;

  const AuthSessionModel({
    required this.token,
    required this.userId,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.roleName,
    required this.activeWarehouseId,
    required this.warehouseIds,
    this.warehouseName = '',
    this.warehouseCode = '',
  });

  /// `data` of POST /auth/login.
  factory AuthSessionModel.fromLogin(Map<String, dynamic> d) {
    final user = d['user'] is Map
        ? Map<String, dynamic>.from(d['user'])
        : <String, dynamic>{};
    final role = d['role'] is Map
        ? Map<String, dynamic>.from(d['role'])
        : <String, dynamic>{};
    final ids =
        (d['warehouse_ids'] is List ? d['warehouse_ids'] as List : const [])
            .map((e) => e.toString())
            .toList();
    final active = d['active_warehouse_id']?.toString() ?? '';
    return AuthSessionModel(
      token: d['token']?.toString() ?? '',
      userId: user['id']?.toString() ?? '',
      fullName: user['full_name']?.toString() ?? '',
      email: user['email']?.toString() ?? '',
      phone: user['phone']?.toString() ?? '',
      roleName: role['role_name']?.toString() ?? '',
      // only keep the binding when it is one of the user's warehouses (web resolveActiveWarehouseId)
      activeWarehouseId: active.isNotEmpty && ids.contains(active)
          ? active
          : '',
      warehouseIds: ids,
    );
  }

  /// Apply `data` of GET /auth/me (it has no active warehouse – keep the one from login).
  AuthSessionModel withMe(Map<String, dynamic> d) {
    final user = d['user'] is Map
        ? Map<String, dynamic>.from(d['user'])
        : <String, dynamic>{};
    final role = d['role'] is Map
        ? Map<String, dynamic>.from(d['role'])
        : <String, dynamic>{};
    final ids = d['warehouse_ids'] is List
        ? (d['warehouse_ids'] as List).map((e) => e.toString()).toList()
        : warehouseIds;
    return copyWith(
      userId: user['id']?.toString(),
      fullName: user['full_name']?.toString(),
      email: user['email']?.toString(),
      phone: user['phone']?.toString(),
      roleName: role['role_name']?.toString(),
      warehouseIds: ids,
      // the store may have been unassigned since login
      activeWarehouseId: ids.contains(activeWarehouseId)
          ? activeWarehouseId
          : '',
    );
  }

  AuthSessionModel copyWith({
    String? userId,
    String? fullName,
    String? email,
    String? phone,
    String? roleName,
    String? activeWarehouseId,
    List<String>? warehouseIds,
    String? warehouseName,
    String? warehouseCode,
  }) => AuthSessionModel(
    token: token,
    userId: userId ?? this.userId,
    fullName: fullName ?? this.fullName,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    roleName: roleName ?? this.roleName,
    activeWarehouseId: activeWarehouseId ?? this.activeWarehouseId,
    warehouseIds: warehouseIds ?? this.warehouseIds,
    warehouseName: warehouseName ?? this.warehouseName,
    warehouseCode: warehouseCode ?? this.warehouseCode,
  );

  bool get isBackOffice => activeWarehouseId.isEmpty;

  String get displayName => fullName.isNotEmpty ? fullName : email;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Map<String, dynamic> toJson() => {
    'token': token,
    'user_id': userId,
    'full_name': fullName,
    'email': email,
    'phone': phone,
    'role_name': roleName,
    'active_warehouse_id': activeWarehouseId,
    'warehouse_ids': warehouseIds,
    'warehouse_name': warehouseName,
    'warehouse_code': warehouseCode,
  };

  factory AuthSessionModel.fromJson(Map<String, dynamic> j) => AuthSessionModel(
    token: j['token']?.toString() ?? '',
    userId: j['user_id']?.toString() ?? '',
    fullName: j['full_name']?.toString() ?? '',
    email: j['email']?.toString() ?? '',
    phone: j['phone']?.toString() ?? '',
    roleName: j['role_name']?.toString() ?? '',
    activeWarehouseId: j['active_warehouse_id']?.toString() ?? '',
    warehouseIds:
        (j['warehouse_ids'] is List ? j['warehouse_ids'] as List : const [])
            .map((e) => e.toString())
            .toList(),
    warehouseName: j['warehouse_name']?.toString() ?? '',
    warehouseCode: j['warehouse_code']?.toString() ?? '',
  );
}
