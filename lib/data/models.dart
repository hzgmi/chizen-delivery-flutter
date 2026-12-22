import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/format.dart';

// ───────────────────────── helpers ─────────────────────────

String asString(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  return v.toString();
}

double asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? 0;
  return 0;
}

int asInt(dynamic v) => asDouble(v).round();

bool asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    return s == 'true' || s == '1' || s == 'yes';
  }
  return false;
}

double firstNonZero(List<dynamic> values) {
  for (final v in values) {
    final d = asDouble(v);
    if (d != 0) return d;
  }
  return 0;
}

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  return const <String, dynamic>{};
}

List<dynamic> asList(dynamic v) => v is List ? v : const <dynamic>[];

DateTime? asDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v);
  if (v is Map) {
    final sec = v['seconds'] ?? v['_seconds'];
    if (sec is num) {
      final nanos = v['nanoseconds'] ?? v['_nanoseconds'];
      final extraMs = nanos is num ? (nanos / 1000000).round() : 0;
      return DateTime.fromMillisecondsSinceEpoch(sec.toInt() * 1000 + extraMs);
    }
  }
  return null;
}

DateTime? firstDate(List<dynamic> values) {
  for (final v in values) {
    final d = asDate(v);
    if (d != null) return d;
  }
  return null;
}

// ───────────────────────── stages & departments ─────────────────────────

/// مراحل دورة الطلب المدعومة في تطبيق المندوب.
abstract final class DlvStage {
  static const String awaitingCategories = 'awaiting_categories';
  static const String preparing = 'preparing';
  static const String readyForPickup = 'ready_for_pickup';
  static const String pickedUp = 'picked_up';
  static const String onTheWay = 'on_the_way';
  static const String delivered = 'delivered';
  static const String completed = 'completed';
  static const String returnPending = 'return_pending';
  static const String returned = 'returned';
  static const String cancelled = 'cancelled';
  static const String problem = 'problem';

  /// مراحل تُستخدم في استعلام الطلبات المفتوحة/المسلّمة.
  static const List<String> watched = [
    awaitingCategories,
    preparing,
    readyForPickup,
    pickedUp,
    onTheWay,
    delivered,
    completed,
    returnPending,
    returned,
    problem,
  ];

  /// مراحل قديمة (workflowStatus/status) تُستخدم في الاستعلام الاحتياطي.
  static const List<String> legacyWatched = [
    'awaiting_categories',
    'preparing',
    'ready_for_pickup',
    'ready_to_send',
    'assigned_to_courier',
    'picked_up',
    'on_the_way',
    'sent_to_customer',
    'delivered',
    'completed',
    'return_pending',
    'returned',
  ];

  static String? _explicit(String raw) {
    switch (raw) {
      case awaitingCategories:
      case 'awaiting_verification':
      case 'pending_payment':
      case 'payment_confirmed':
      case 'checking_availability':
      case 'awaiting_customer_decision':
        return awaitingCategories;
      case preparing:
      case 'confirmed':
        return preparing;
      case readyForPickup:
      case 'ready_to_send':
      case 'assigned_to_courier':
        return readyForPickup;
      case pickedUp:
      case 'partially_picked_up':
        return pickedUp;
      case onTheWay:
      case 'sent_to_customer':
        return onTheWay;
      case delivered:
        return delivered;
      case completed:
        return completed;
      case returnPending:
      case 'refund_pending':
        return returnPending;
      case returned:
      case 'refunded':
        return returned;
      case cancelled:
      case 'canceled':
      case 'rejected':
      case 'payment_rejected':
        return cancelled;
      case problem:
        return problem;
      default:
        return null;
    }
  }

  /// يوحّد مرحلة الطلب من `fulfillmentStage` أو الحقول القديمة.
  static String normalize(Map<String, dynamic> data) {
    final raw = asString(data['fulfillmentStage']).trim().toLowerCase();
    final explicit = _explicit(raw);
    if (explicit != null) return explicit;

    final wf = _explicit(asString(data['workflowStatus']).trim().toLowerCase());
    if (wf != null) return wf;

    final st = _explicit(asString(data['status']).trim().toLowerCase());
    if (st != null && st != awaitingCategories && st != preparing) return st;

    if (asDate(data['deliveredAt']) != null) return delivered;
    if (asDate(data['completedAt']) != null) return completed;
    return awaitingCategories;
  }

  static String label(String stage) {
    switch (stage) {
      case awaitingCategories:
        return 'بانتظار تأكيد الأقسام';
      case preparing:
        return 'قيد التجهيز';
      case readyForPickup:
        return 'جاهز للاستلام';
      case pickedUp:
        return 'تم الاستلام من المصدر';
      case onTheWay:
        return 'في الطريق إلى العميل';
      case delivered:
        return 'تم التسليم';
      case completed:
        return 'مكتمل';
      case returnPending:
        return 'بانتظار الإرجاع';
      case returned:
        return 'مرتجع';
      case cancelled:
        return 'ملغي';
      case problem:
        return 'مشكلة';
      default:
        return stage.isEmpty ? 'غير محدد' : stage;
    }
  }

  static String icon(String stage) {
    switch (stage) {
      case awaitingCategories:
        return '⏳';
      case preparing:
        return '🧰';
      case readyForPickup:
        return '📥';
      case pickedUp:
        return '📦';
      case onTheWay:
        return '🚚';
      case delivered:
        return '✅';
      case completed:
        return '🏁';
      case returnPending:
        return '↩️';
      case returned:
        return '🔁';
      case cancelled:
        return '🚫';
      case problem:
        return '⚠️';
      default:
        return '📦';
    }
  }

  /// لون/نمط الشارة: green, blue, amber, red, violet, gray
  static String tone(String stage) {
    switch (stage) {
      case awaitingCategories:
        return 'amber';
      case preparing:
        return 'blue';
      case readyForPickup:
        return 'violet';
      case pickedUp:
        return 'blue';
      case onTheWay:
        return 'pink';
      case delivered:
      case completed:
        return 'green';
      case returnPending:
        return 'amber';
      case returned:
        return 'gray';
      case cancelled:
        return 'red';
      case problem:
        return 'red';
      default:
        return 'violet';
    }
  }
}

const Map<String, String> kDeptNames = {
  'electronics': 'إلكترونيات',
  'fashion': 'أزياء',
  'clothing': 'ملابس',
  'shoes_bags': 'أحذية وحقائب',
  'shoes': 'أحذية',
  'beauty': 'جمال وعطور',
  'perfume': 'عطور',
  'cosmetics': 'تجميل',
  'kids_sports': 'أطفال ورياضة',
  'kids': 'أطفال',
  'home': 'منزل وأثاث',
  'supermarket': 'سوبرماركت',
  'other': 'أخرى',
};

String deptName(String key) {
  final k = key.trim();
  if (k.isEmpty) return 'قسم';
  return kDeptNames[k] ?? k;
}

const List<String> kReturnReasons = [
  'العميل غير متواجد',
  'العميل رفض الاستلام',
  'رقم الهاتف غير صحيح',
  'العنوان غير صحيح أو غير مكتمل',
  'تأجيل التسليم بطلب العميل',
  'لم يتم الرد على الاتصالات',
  'سبب آخر',
];

// ───────────────────────── items ─────────────────────────

class DeliveryItem {
  const DeliveryItem({
    required this.name,
    required this.qty,
    required this.price,
    required this.category,
    required this.supplierId,
    required this.supplierName,
    required this.supplierPhone,
    required this.imageUrl,
    required this.variant,
  });

  final String name;
  final int qty;
  final double price;
  final String category;
  final String supplierId;
  final String supplierName;
  final String supplierPhone;
  final String imageUrl;
  final String variant;

  double get subtotal => price * qty;

  factory DeliveryItem.fromRaw(dynamic raw, {String category = ''}) {
    final m = asMap(raw);
    final rawQty = asDouble(m['qty'] ?? m['quantity'] ?? 1);
    final qty = rawQty <= 0 ? 1 : rawQty.round();
    var name = asString(m['name'] ?? m['title'] ?? m['productName']).trim();
    if (name.isEmpty) name = 'منتج';
    var supplierId = asString(m['supplierId']).trim();
    final rawSupplier = asString(m['supplier']).trim();
    var supplierName = asString(m['supplierName']).trim();
    if (supplierId.isEmpty && rawSupplier.isNotEmpty) {
      if (rawSupplier.startsWith('sup_')) {
        supplierId = rawSupplier;
      } else if (supplierName.isEmpty) {
        supplierName = rawSupplier;
      }
    }
    final image = asString(m['img'] ?? m['image'] ?? '').trim();
    final variantParts = <String>[];
    for (final key in const ['color', 'size', 'storage', 'ram', 'weight', 'variant']) {
      final v = asString(m[key]).trim();
      if (v.isNotEmpty && !variantParts.contains(v)) variantParts.add(v);
    }
    return DeliveryItem(
      name: name,
      qty: qty,
      price: asDouble(m['price']),
      category: category.isNotEmpty ? category : asString(m['category'] ?? m['cat']).trim(),
      supplierId: supplierId,
      supplierName: supplierName,
      supplierPhone: asString(m['supplierPhone']).trim(),
      imageUrl: image,
      variant: variantParts.join(' · '),
    );
  }
}

class DeliveryCategory {
  const DeliveryCategory({
    required this.key,
    required this.status,
    required this.confirmed,
    required this.itemCount,
    required this.subtotal,
    required this.note,
  });

  final String key;
  final String status;
  final bool confirmed;
  final int itemCount;
  final double subtotal;
  final String note;

  String get label => deptName(key);
}

class SupplierSource {
  const SupplierSource({
    required this.name,
    required this.phone,
    required this.address,
    required this.supplierId,
  });

  final String name;
  final String phone;
  final String address;
  final String supplierId;

  String get key => supplierId.isNotEmpty ? supplierId : name;
}

// ───────────────────────── order ─────────────────────────

class DeliveryOrder {
  DeliveryOrder(this.id, Map<String, dynamic> raw, this._supplierIndex)
      : data = raw {
    stage = DlvStage.normalize(data);

    customerName = _firstNonEmpty([
      data['name'],
      data['customerName'],
      data['customer'],
    ], 'عميل');
    customerPhone = _firstNonEmpty([
      data['phone'],
      data['customerPhone'],
      data['mobile'],
    ], '');
    customerId = _firstNonEmpty([
      data['customerId'],
      data['userId'],
    ], '');
    deliveryAddress = _firstNonEmpty([
      data['deliveryAddress'],
      data['address'],
      data['pickup'],
      data['location'],
    ], 'غير محدد');
    notes = _firstNonEmpty([
      data['deliveryNotes'],
      data['notes'],
      data['customerNote'],
      data['note'],
    ], '');

    total = asDouble(data['total']);
    subtotal = firstNonZero([data['subtotal'], total]);
    shipping = asDouble(data['shipping']);
    discount = asDouble(data['discount']);
    currency = _firstNonEmpty([data['currency']], 'YER');

    // الأقسام
    final catMap = asMap(data['categories']);
    final catStatus = asMap(data['categoryStatus']);
    final keys = <String>[];
    for (final k in catMap.keys) {
      if (k.trim().isNotEmpty) keys.add(k);
    }
    for (final k in catStatus.keys) {
      if (k.trim().isNotEmpty && !keys.contains(k)) keys.add(k);
    }
    final cats = <DeliveryCategory>[];
    for (final key in keys) {
      final cm = asMap(catMap[key]);
      final rawStatus = asString(catStatus[key]).trim().toLowerCase();
      final status = rawStatus.isNotEmpty
          ? rawStatus
          : asString(cm['status']).trim().toLowerCase();
      final confirmed = status == 'confirmed' || status == 'ready' || status == 'approved';
      final catItems = asList(cm['items']);
      final sub = asDouble(cm['subtotal']);
      cats.add(DeliveryCategory(
        key: key,
        status: status.isEmpty ? 'pending' : status,
        confirmed: confirmed,
        itemCount: catItems.length,
        subtotal: sub,
        note: asString(cm['note']).trim(),
      ));
    }
    categories = cats;
    pendingDeptKeys = [
      for (final c in cats)
        if (!c.confirmed) c.key,
    ];
    allDeptsConfirmed = cats.isEmpty
        ? stage != DlvStage.awaitingCategories
        : pendingDeptKeys.isEmpty;

    // المنتجات: بنود الأقسام هي الأدق (تحمل السعر والكمية)، وإلا بنود الطلب
    final parsedItems = <DeliveryItem>[];
    for (final c in cats) {
      final cm = asMap(catMap[c.key]);
      for (final raw in asList(cm['items'])) {
        if (raw is Map) parsedItems.add(DeliveryItem.fromRaw(asMap(raw), category: c.key));
      }
    }
    if (parsedItems.isEmpty) {
      for (final raw in asList(data['items'])) {
        if (raw is Map) parsedItems.add(DeliveryItem.fromRaw(asMap(raw)));
      }
    }
    items = parsedItems;

    // الدفع
    final pay = asMap(data['payment']);
    final pStatus = asString(pay['status']).trim().toLowerCase();
    final topPayStatus = asString(data['paymentStatus']).trim().toLowerCase();
    final methodText = [
      asString(pay['method']),
      asString(pay['bankId']),
      asString(pay['bankName']),
      asString(data['paymentMethod']),
      asString(data['bank']),
    ].join(' ').toLowerCase();
    isPaid = pStatus == 'verified' ||
        pStatus == 'paid' ||
        pStatus == 'confirmed' ||
        topPayStatus == 'paid' ||
        topPayStatus == 'verified';
    isCodMethod = pStatus == 'cod' ||
        topPayStatus == 'cod' ||
        methodText.contains('cod') ||
        methodText.contains('on_delivery') ||
        methodText.contains('عند الاستلام') ||
        methodText.contains('الاستلام');
    amountToCollect = isPaid ? 0 : total;
    codCollected = asBool(data['codCollected']);
    codAmount = asDouble(data['codAmount']);
    paymentMethodLabel = isPaid
        ? (_firstNonEmpty([pay['method'], pay['bankName']], '').isNotEmpty
            ? 'مدفوع مسبقاً · ${_firstNonEmpty([pay['method'], pay['bankName']], '')}'
            : 'مدفوع مسبقاً')
        : (isCodMethod ? 'دفع عند الاستلام (COD)' : 'تحصيل عند الاستلام');

    // المندوب و OTP والسند
    deliveryMgrId = _firstNonEmpty([data['deliveryMgrId']], '');
    deliveryMgrName = _firstNonEmpty([data['deliveryMgrName']], '');
    deliveryMgrPhone = _firstNonEmpty([data['deliveryMgrPhone']], '');
    deliveryOTP = asString(data['deliveryOTP']).trim();
    deliveryOTPVerified = asBool(data['deliveryOTPVerified']);
    deliveryOTPUsed = asBool(data['deliveryOTPUsed']);
    accountantReviewStatus = asString(data['accountantReviewStatus']).trim().toLowerCase();
    receiptId = _firstNonEmpty([data['receiptId']], '');
    returnReason = _firstNonEmpty([data['returnReason']], '');

    // التواريخ
    createdAt = firstDate([data['createdAt'], data['timestamp'], data['date']]);
    updatedAt = firstDate([data['updatedAt']]);
    deliveryAcceptedAt = firstDate([data['deliveryAcceptedAt'], data['acceptedAt']]);
    pickedUpAt = firstDate([data['pickedUpAt'], data['pickedUpAtClient']]);
    onTheWayAt = firstDate([data['onTheWayAt'], data['deliveryStartedAt']]);
    deliveredAt = firstDate([data['deliveredAt'], data['pickupPointDeliveryAt']]);
    completedAt = firstDate([data['completedAt']]);
    receiptSentAt = firstDate([data['receiptSentToAccountantAt']]);
    returnInitiatedAt = firstDate([data['returnInitiatedAt'], data['returnPendingAt']]);
    returnPendingAt = firstDate([data['returnPendingAt'], data['returnInitiatedAt']]);
    codCollectedAt = firstDate([data['codCollectedAt']]);

    // مصادر الاستلام
    suppliers = _parseSuppliers();
    pickupPointName = _resolvePickupPointName();
  }

  final String id;
  final Map<String, dynamic> data;
  final Map<String, Map<String, dynamic>> _supplierIndex;

  late final String stage;
  late final String customerName;
  late final String customerPhone;
  late final String customerId;
  late final String deliveryAddress;
  late final String notes;
  late final double total;
  late final double subtotal;
  late final double shipping;
  late final double discount;
  late final String currency;
  late final List<DeliveryItem> items;
  late final List<DeliveryCategory> categories;
  late final List<String> pendingDeptKeys;
  late final bool allDeptsConfirmed;
  late final bool isPaid;
  late final bool isCodMethod;
  late final double amountToCollect;
  late final bool codCollected;
  late final double codAmount;
  late final String paymentMethodLabel;
  late final String deliveryMgrId;
  late final String deliveryMgrName;
  late final String deliveryMgrPhone;
  late final String deliveryOTP;
  late final bool deliveryOTPVerified;
  late final bool deliveryOTPUsed;
  late final String accountantReviewStatus;
  late final String receiptId;
  late final String returnReason;
  late final DateTime? createdAt;
  late final DateTime? updatedAt;
  late final DateTime? deliveryAcceptedAt;
  late final DateTime? pickedUpAt;
  late final DateTime? onTheWayAt;
  late final DateTime? deliveredAt;
  late final DateTime? completedAt;
  late final DateTime? receiptSentAt;
  late final DateTime? returnInitiatedAt;
  late final DateTime? returnPendingAt;
  late final DateTime? codCollectedAt;
  late final List<SupplierSource> suppliers;
  late final String pickupPointName;

  static String _firstNonEmpty(List<dynamic> values, String fallback) {
    for (final v in values) {
      final s = asString(v).trim();
      if (s.isNotEmpty) return s;
    }
    return fallback;
  }

  List<SupplierSource> _parseSuppliers() {
    final list = <SupplierSource>[];
    void add(SupplierSource s) {
      if (s.name.trim().isEmpty) return;
      final idx = list.indexWhere((e) => e.key == s.key);
      if (idx < 0) {
        list.add(s);
      } else {
        final old = list[idx];
        list[idx] = SupplierSource(
          name: old.name.isNotEmpty ? old.name : s.name,
          phone: old.phone.isNotEmpty ? old.phone : s.phone,
          address: old.address.isNotEmpty ? old.address : s.address,
          supplierId: old.supplierId.isNotEmpty ? old.supplierId : s.supplierId,
        );
      }
    }

    final sourceLocation = asMap(data['sourceLocation']);
    if (sourceLocation.isNotEmpty) {
      add(SupplierSource(
        name: _firstNonEmpty([sourceLocation['name']], ''),
        phone: _firstNonEmpty([sourceLocation['phone']], ''),
        address: _firstNonEmpty([sourceLocation['address']], ''),
        supplierId: _firstNonEmpty([sourceLocation['id'], sourceLocation['supplierId']], ''),
      ));
    }
    final pickupRaw = data['pickupPoint'];
    if (pickupRaw is Map) {
      final pm = asMap(pickupRaw);
      add(SupplierSource(
        name: _firstNonEmpty([pm['name']], ''),
        phone: _firstNonEmpty([pm['phone']], ''),
        address: _firstNonEmpty([pm['address']], ''),
        supplierId: _firstNonEmpty([pm['id'], pm['supplierId']], ''),
      ));
    } else if (pickupRaw is String && pickupRaw.trim().isNotEmpty) {
      add(SupplierSource(
        name: pickupRaw.trim(),
        phone: '',
        address: _firstNonEmpty([data['pickupPointAddress']], ''),
        supplierId: '',
      ));
    }
    final topName = _firstNonEmpty([data['supplierName']], '');
    if (topName.isNotEmpty) {
      add(SupplierSource(
        name: topName,
        phone: _firstNonEmpty([data['supplierPhone']], ''),
        address: _firstNonEmpty([data['supplierAddress']], ''),
        supplierId: _firstNonEmpty([data['supplierId'], data['supplier']], ''),
      ));
    }

    for (final it in items) {
      final idKey = it.supplierId;
      final idx = _supplierIndex[idKey];
      final name = it.supplierName.isNotEmpty
          ? it.supplierName
          : _firstNonEmpty([idx?['name']], '');
      final phone = it.supplierPhone.isNotEmpty
          ? it.supplierPhone
          : _firstNonEmpty([idx?['phone']], '');
      final address = _firstNonEmpty([idx?['address']], '');
      if (name.isEmpty && phone.isEmpty) continue;
      add(SupplierSource(
        name: name.isNotEmpty ? name : 'مصدر',
        phone: phone,
        address: address,
        supplierId: idKey,
      ));
    }

    if (list.isEmpty) {
      final defaultName = _firstNonEmpty([
        data['pickupPointName'],
        data['warehouseName'],
      ], 'مستودع CHIZEN الرئيسي');
      add(SupplierSource(
        name: defaultName,
        phone: _firstNonEmpty([data['warehousePhone']], ''),
        address: _firstNonEmpty([data['warehouseAddress']], 'صنعاء، اليمن'),
        supplierId: '',
      ));
    }
    return list;
  }

  String _resolvePickupPointName() {
    final explicit = _firstNonEmpty([data['pickupPointName']], '');
    if (explicit.isNotEmpty) return explicit;
    if (suppliers.isNotEmpty) return suppliers.first.name;
    return 'نقطة الاستلام';
  }

  // ───────────── derived ─────────────

  String get shortId => shortOrderId(id);
  String get orderNumber => shortId;
  int get itemCount => items.fold<int>(0, (a, it) => a + it.qty);
  double get itemsTotal => items.fold<double>(0, (a, it) => a + it.subtotal);
  SupplierSource get primarySupplier =>
      suppliers.isNotEmpty ? suppliers.first : const SupplierSource(name: 'مستودع CHIZEN الرئيسي', phone: '', address: '', supplierId: '');
  String get supplierName => primarySupplier.name;
  String get supplierPhone => suppliers
      .map((s) => s.phone)
      .firstWhere((p) => p.trim().isNotEmpty, orElse: () => '');
  String get supplierAddress => primarySupplier.address;
  String get stageLabel => DlvStage.label(stage);
  String get stageName => stageLabel;

  bool get isAwaitingCategories => stage == DlvStage.awaitingCategories;
  bool get isReadyForPickup => stage == DlvStage.readyForPickup || stage == DlvStage.preparing;
  bool get isPickedUp => stage == DlvStage.pickedUp;
  bool get isOnTheWay => stage == DlvStage.onTheWay;
  bool get isDelivered => stage == DlvStage.delivered || stage == DlvStage.completed;
  bool get isCompleted => stage == DlvStage.completed;
  bool get isReturnPending => stage == DlvStage.returnPending;
  bool get isReturned => stage == DlvStage.returned;
  bool get isClosed => stage == DlvStage.cancelled || stage == DlvStage.returned || stage == DlvStage.returnPending;

  DateTime? get deliveredSortAt => deliveredAt ?? completedAt ?? updatedAt ?? createdAt;

  /// متاح للقبول: غير مسند ومن مراحل ما قبل الاستلام.
  bool get isUnassignedOpen =>
      deliveryMgrId.isEmpty &&
      (stage == DlvStage.awaitingCategories ||
          stage == DlvStage.preparing ||
          stage == DlvStage.readyForPickup);

  /// متاح فعلاً للقبول (كل الأقسام مؤكدة).
  bool get canAccept => isUnassignedOpen && allDeptsConfirmed;

  bool isMine(String uid) => uid.isNotEmpty && deliveryMgrId == uid;
  bool isAssignedToOther(String uid) =>
      deliveryMgrId.isNotEmpty && deliveryMgrId != uid;

  bool get canPickup => stage == DlvStage.readyForPickup || stage == DlvStage.preparing;
  bool get canStartDelivery => stage == DlvStage.pickedUp;
  bool get canDeliver => stage == DlvStage.onTheWay;
  bool get canReturn => stage == DlvStage.onTheWay || stage == DlvStage.pickedUp;
  bool get canSendReceipt => isDelivered && !receiptSent;
  bool get receiptSent =>
      receiptId.isNotEmpty ||
      accountantReviewStatus == 'pending' ||
      accountantReviewStatus == 'confirmed' ||
      accountantReviewStatus == 'disputed';
  bool get receiptConfirmed => accountantReviewStatus == 'confirmed';
  bool get receiptDisputed => accountantReviewStatus == 'disputed';
  bool get receiptPending => accountantReviewStatus == 'pending';

  String get accountantStatusLabel {
    if (receiptConfirmed) return '✅ السند مؤكد';
    if (receiptDisputed) return '⚠️ اعتراض على السند';
    if (receiptPending || receiptId.isNotEmpty) return '⏳ السند قيد المراجعة';
    return '';
  }

  String get paymentBadgeLabel => isPaid ? 'مدفوع' : 'دفع عند الاستلام';
  String get paymentTone => isPaid ? 'green' : 'amber';
  String get stageTone => DlvStage.tone(stage);

  /// تاريخ التسليم المعتمد للإحصائيات.
  DateTime? get effectiveDeliveredAt => deliveredAt ?? completedAt;

  String get searchText {
    final parts = <String>[
      id,
      shortId,
      customerName,
      customerPhone,
      deliveryAddress,
      notes,
      supplierName,
      returnReason,
      for (final s in suppliers) '${s.name} ${s.phone}',
      for (final it in items) '${it.name} ${it.variant}',
    ];
    return parts.join(' ').toLowerCase();
  }
}

// ───────────────────────── profile ─────────────────────────

class DeliveryProfile {
  const DeliveryProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
    required this.phone,
    required this.isDeliveryMgr,
    required this.isSuper,
  });

  final String uid;
  final String email;
  final String name;
  final String role;
  final String phone;
  final bool isDeliveryMgr;
  final bool isSuper;

  bool get canUseApp => isDeliveryMgr || isSuper;

  String get roleLabel {
    if (isSuper) return 'المدير العام';
    if (isDeliveryMgr) return 'مندوب التوصيل';
    return role.isEmpty ? 'مستخدم' : role;
  }
}

class DeliveryResolution {
  const DeliveryResolution({this.profile, this.role = '', this.reason = ''});

  final DeliveryProfile? profile;
  final String role;
  final String reason;

  bool get allowed => profile != null && profile!.canUseApp;
}

// ───────────────────────── commissions ─────────────────────────

class CommissionRecord {
  CommissionRecord(this.id, Map<String, dynamic> raw)
      : data = raw {
    employeeId = asString(data['employeeId'] ?? data['userId']).trim();
    employeeName = asString(data['employeeName']).trim();
    employeeRole = asString(data['employeeRole']).trim();
    orderId = asString(data['orderId']).trim();
    orderNumber = asString(data['orderNumber']).trim();
    if (orderNumber.isEmpty && orderId.isNotEmpty) orderNumber = shortOrderId(orderId);
    final c = asDouble(data['commissionAmount']);
    final a = asDouble(data['amount']);
    amount = c != 0 ? c : a;
    status = asString(data['status']).trim().toLowerCase();
    type = asString(data['type']).trim().toLowerCase();
    currency = asString(data['currency']).trim().isEmpty ? 'YER' : asString(data['currency']).trim();
    createdAt = firstDate([data['createdAt']]);
    earnedAt = firstDate([data['earnedAt'], data['createdAt']]);
    paidAt = firstDate([data['paidAt']]);
  }

  final String id;
  final Map<String, dynamic> data;
  late final String employeeId;
  late final String employeeName;
  late final String employeeRole;
  late final String orderId;
  late final String orderNumber;
  late final double amount;
  late final String status;
  late final String type;
  late final String currency;
  late final DateTime? createdAt;
  late final DateTime? earnedAt;
  late final DateTime? paidAt;

  bool get isCancelled => status == 'cancelled' || status == 'canceled' || status == 'rejected';
  bool get isPaid => status == 'paid';
  bool get isEarned => status == 'earned' || status == 'approved' || status == 'pending' || status == '';
  bool get isPending => status == 'pending';
  bool get isCountable => !isCancelled;
  DateTime? get sortAt => earnedAt ?? createdAt;

  String get statusLabel {
    if (isPaid) return 'تم الصرف';
    if (isCancelled) return 'ملغاة';
    if (isPending) return 'قيد الاعتماد';
    return 'مستحقة';
  }

  String get statusTone {
    if (isPaid) return 'green';
    if (isCancelled) return 'red';
    if (isPending) return 'amber';
    return 'violet';
  }
}

// ───────────────────────── receipts ─────────────────────────

class ReceiptRecord {
  ReceiptRecord(this.id, Map<String, dynamic> raw)
      : data = raw {
    orderId = asString(data['orderId']).trim();
    orderNumber = asString(data['orderNumber']).trim();
    if (orderNumber.isEmpty && orderId.isNotEmpty) orderNumber = shortOrderId(orderId);
    status = asString(data['status']).trim().toLowerCase();
    deliveryMgrId = asString(data['deliveryMgrId']).trim();
    deliveryMgrName = asString(data['deliveryMgrName']).trim();
    total = asDouble(data['total']);
    sentAt = firstDate([data['sentAt'], data['createdAt']]);
    confirmedAt = firstDate([data['confirmedAt']]);
    deliveredAt = firstDate([data['deliveredAt']]);
    disputeReason = asString(data['disputeReason']).trim();
  }

  final String id;
  final Map<String, dynamic> data;
  late final String orderId;
  late final String orderNumber;
  late final String status;
  late final String deliveryMgrId;
  late final String deliveryMgrName;
  late final double total;
  late final DateTime? sentAt;
  late final DateTime? confirmedAt;
  late final DateTime? deliveredAt;
  late final String disputeReason;

  bool get isConfirmed => status == 'confirmed';
  bool get isPending => status == 'pending_review' || status == 'pending' || status.isEmpty;
  bool get isDisputed => status == 'disputed';
  String get statusLabel {
    if (isConfirmed) return 'مؤكد';
    if (isDisputed) return 'معترض عليه';
    return 'بانتظار مراجعة المحاسب';
  }

  String get statusTone {
    if (isConfirmed) return 'green';
    if (isDisputed) return 'red';
    return 'amber';
  }
}

// ───────────────────────── notifications ─────────────────────────

class NoticeRecord {
  NoticeRecord(this.id, Map<String, dynamic> raw)
      : data = raw {
    title = asString(data['title']).trim();
    if (title.isEmpty) title = 'إشعار';
    body = asString(data['body'] ?? data['message']).trim();
    type = asString(data['type']).trim().toLowerCase();
    event = asString(data['event']).trim().toLowerCase();
    icon = asString(data['icon']).trim();
    if (icon.isEmpty) icon = _iconFor(type, event);
    read = asBool(data['read']);
    createdAt = firstDate([data['createdAt'], data['time'], data['timestamp']]);
    final link = asString(data['deepLink']).trim();
    deepLink = link;
    var oid = asString(data['orderId']).trim();
    if (oid.isEmpty && link.startsWith('orders/')) {
      oid = link.substring('orders/'.length);
    }
    orderId = oid;
  }

  final String id;
  final Map<String, dynamic> data;
  late final String title;
  late final String body;
  late final String type;
  late final String event;
  late final String icon;
  late final bool read;
  late final DateTime? createdAt;
  late final String deepLink;
  late final String orderId;

  static String _iconFor(String type, String event) {
    if (type == 'commission') return '💰';
    if (type == 'receipt') return '📄';
    if (type == 'warning') return '⚠️';
    if (type == 'order') return '📦';
    if (event.contains('deliver')) return '✅';
    return '🔔';
  }

  String get tone {
    if (type == 'commission') return 'green';
    if (type == 'warning') return 'red';
    if (type == 'receipt') return 'blue';
    if (type == 'order') return 'violet';
    return 'violet';
  }
}

// ───────────────────────── config / stats ─────────────────────────

class StoreConfig {
  const StoreConfig({
    this.storeName = 'CHIZEN',
    this.slogan = 'متجرك الموثوق',
    this.contactPhone = '',
    this.contactWhatsapp = '',
    this.contactEmail = '',
    this.currency = 'YER',
    this.deliveryCommissionRate = 0,
    this.appCommissionRate = 0,
  });

  final String storeName;
  final String slogan;
  final String contactPhone;
  final String contactWhatsapp;
  final String contactEmail;
  final String currency;

  /// من config/settings.commission_rates.delivery_mgr
  final double deliveryCommissionRate;

  /// من config/commission_rates.delivery_mgr (قد يكون نسبة مئوية أو قيمة قديمة)
  final double appCommissionRate;
}

class DeliveryStats {
  const DeliveryStats({
    required this.availableCount,
    required this.readyToAcceptCount,
    required this.waitingDeptsCount,
    required this.myActiveCount,
    required this.transitCount,
    required this.deliveredToday,
    required this.deliveredWeek,
    required this.deliveredTotal,
    required this.returnPendingCount,
    required this.codToday,
    required this.codOutstanding,
    required this.receiptsPendingCount,
    required this.expectedCommissionToday,
    required this.earnedCommissionTotal,
    required this.monthCommissionTotal,
    required this.unpaidCommissionTotal,
  });

  final int availableCount;
  final int readyToAcceptCount;
  final int waitingDeptsCount;
  final int myActiveCount;
  final int transitCount;
  final int deliveredToday;
  final int deliveredWeek;
  final int deliveredTotal;
  final int returnPendingCount;
  final double codToday;
  final double codOutstanding;
  final int receiptsPendingCount;
  final double expectedCommissionToday;
  final double earnedCommissionTotal;
  final double monthCommissionTotal;
  final double unpaidCommissionTotal;
}
