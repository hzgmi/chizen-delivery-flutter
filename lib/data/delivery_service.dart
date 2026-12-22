import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/format.dart';
import 'firebase_bootstrap.dart';
import 'models.dart';

// ───────────────────────── errors ─────────────────────────

String friendlyError(Object e) {
  var s = e.toString();
  if (s.contains('permission-denied') || s.contains('PERMISSION_DENIED')) {
    return 'ليس لديك صلاحية لتنفيذ هذه العملية (صلاحيات مندوب التوصيل).';
  }
  if (s.contains('unavailable') ||
      s.contains('network') ||
      s.contains('SocketException') ||
      s.contains('TimeoutException') ||
      s.contains('ClientException')) {
    return 'تعذر الاتصال — تحقق من الإنترنت وحاول مجدداً.';
  }
  const prefixes = [
    'Exception: ',
    'StateError: ',
    'FirebaseException: ',
    'FirebaseAuthException: ',
    'FirebaseError: ',
  ];
  for (final p in prefixes) {
    if (s.startsWith(p)) {
      s = s.substring(p.length);
      break;
    }
  }
  if (s.contains('] ')) {
    final idx = s.indexOf('] ');
    final tail = s.substring(idx + 2).trim();
    if (tail.isNotEmpty) return tail;
  }
  return s;
}

String mapAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return 'البريد الإلكتروني غير صحيح';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'البريد الإلكتروني أو كلمة السر غير صحيحة';
    case 'user-disabled':
      return 'تم تعطيل هذا الحساب';
    case 'too-many-requests':
      return 'محاولات كثيرة — حاول بعد قليل';
    case 'network-request-failed':
      return 'تعذر الاتصال بالإنترنت';
    case 'missing-password':
      return 'كلمة السر مطلوبة';
    default:
      return 'تعذر تسجيل الدخول — تحقق من البيانات';
  }
}

// ───────────────────────── results & bundle ─────────────────────────

class DeliveryActionResult {
  const DeliveryActionResult({
    this.error,
    this.message,
    this.otp,
    this.receiptId,
  });

  factory DeliveryActionResult.ok({
    String? message,
    String? otp,
    String? receiptId,
  }) =>
      DeliveryActionResult(message: message, otp: otp, receiptId: receiptId);

  factory DeliveryActionResult.fail(String error) =>
      DeliveryActionResult(error: error);

  final String? error;
  final String? message;
  final String? otp;
  final String? receiptId;

  bool get isOk => error == null;
}

class DeliveryDataBundle {
  const DeliveryDataBundle({
    required this.orders,
    required this.receipts,
    required this.commissions,
    required this.notifications,
    required this.settings,
    required this.commissionRates,
  });

  final List<DeliveryOrder> orders;
  final List<ReceiptRecord> receipts;
  final List<CommissionRecord> commissions;
  final List<NoticeRecord> notifications;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> commissionRates;
}

// ───────────────────────── service ─────────────────────────

class DeliveryService {
  DeliveryService(this.db, this.auth);

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  static const Duration pollInterval = Duration(seconds: 12);
  static const List<String> _openStageList = [
    'awaiting_categories',
    'preparing',
    'ready_for_pickup',
    'picked_up',
    'on_the_way',
    'delivered',
  ];

  final Random _rng = Random.secure();
  Map<String, Map<String, dynamic>> _supplierIndex =
      const <String, Map<String, dynamic>>{};

  String get currentUid => auth.currentUser?.uid ?? '';

  // ───────────────────────── auth ─────────────────────────

  Future<User> signIn(String email, String password) async {
    final cred = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('تعذر قراءة بيانات الحساب بعد تسجيل الدخول');
    }
    return user;
  }

  Future<void> signOut() async {
    await auth.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<T?> _safe<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (_) {
      return null;
    }
  }

  Future<void> _ignore(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (_) {}
  }

  /// فحص صلاحية الدخول لتطبيق المندوب:
  /// - مندوب: users.role == delivery_mgr أو admins.role == delivery_mgr
  /// - المدير العام: super_admin / superadmin (للمتابعة والإشراف).
  Future<DeliveryResolution> resolveDelivery(User user) async {
    final adminSnap = await _safe(() => db.collection('admins').doc(user.uid).get());
    final userSnap = await _safe(() => db.collection('users').doc(user.uid).get());
    if (adminSnap == null && userSnap == null) {
      return const DeliveryResolution(
        reason: 'تعذر التحقق من الصلاحيات — تحقق من الاتصال بالإنترنت',
      );
    }
    final adminData = adminSnap != null && adminSnap.exists
        ? (adminSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final userData = userSnap != null && userSnap.exists
        ? (userSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};

    final adminRole = asString(adminData['role']).trim();
    final userRole = asString(userData['role']).trim();
    final isDelivery = adminRole == 'delivery_mgr' || userRole == 'delivery_mgr';
    final isSuper = adminRole == 'super_admin' ||
        adminRole == 'superadmin' ||
        userRole == 'super_admin' ||
        userRole == 'superadmin';
    final roleLabel = adminRole.isNotEmpty ? adminRole : userRole;

    if (!isDelivery && !isSuper) {
      final reason = roleLabel.isEmpty
          ? 'هذا الحساب ليس حساب مندوب توصيل.'
          : 'هذا الحساب ($roleLabel) ليس حساب مندوب توصيل. التطبيق مخصص للمندوب (delivery_mgr) أو المدير العام فقط.';
      return DeliveryResolution(role: roleLabel, reason: reason);
    }

    var name = asString(userData['name']).trim();
    if (name.isEmpty) name = asString(userData['displayName']).trim();
    if (name.isEmpty) name = asString(adminData['name']).trim();
    if (name.isEmpty) name = (user.displayName ?? '').trim();
    final email = (user.email ?? asString(userData['email'])).trim();
    if (name.isEmpty) name = email.isNotEmpty ? email : 'مندوب التوصيل';
    var phone = asString(userData['phone']).trim();
    if (phone.isEmpty) phone = asString(adminData['phone']).trim();

    return DeliveryResolution(
      role: roleLabel.isNotEmpty
          ? roleLabel
          : (isDelivery ? 'delivery_mgr' : 'super_admin'),
      profile: DeliveryProfile(
        uid: user.uid,
        email: email,
        name: name,
        role: roleLabel.isNotEmpty
            ? roleLabel
            : (isDelivery ? 'delivery_mgr' : 'super_admin'),
        phone: phone,
        isDeliveryMgr: isDelivery,
        isSuper: isSuper,
      ),
    );
  }

  // ───────────────────────── suppliers index ─────────────────────────

  Map<String, Map<String, dynamic>> _suppliersIndexFrom(
    DocumentSnapshot<Map<String, dynamic>>? snap,
  ) {
    final idx = <String, Map<String, dynamic>>{};
    if (snap == null || !snap.exists) return idx;
    final raw = snap.data() ?? const <String, dynamic>{};
    for (final item in asList(raw['list'])) {
      if (item is! Map) continue;
      final m = asMap(item);
      for (final key in [
        asString(m['id']).trim(),
        asString(m['supplierId']).trim(),
        asString(m['key']).trim(),
      ]) {
        if (key.isNotEmpty) idx[key] = m;
      }
    }
    return idx;
  }

  DeliveryOrder _buildOrder(String id, Map<String, dynamic>? data) =>
      DeliveryOrder(id, data ?? const <String, dynamic>{}, _supplierIndex);

  // ───────────────────────── snapshots / loading ─────────────────────────

  Future<QuerySnapshot<Map<String, dynamic>>?> _ordersSnapshot() {
    return _safe(() => db.collection('orders').limit(300).get());
  }

  Future<QuerySnapshot<Map<String, dynamic>>?> _notificationsSnapshot(String uid) {
    return _safe(
      () => db
          .collection('notifications')
          .where('userId', isEqualTo: uid)
          .limit(200)
          .get(),
    );
  }

  Future<QuerySnapshot<Map<String, dynamic>>?> _receiptsSnapshot(String uid, bool isSuper) {
    if (isSuper) {
      return _safe(() => db.collection('receipts').limit(200).get());
    }
    return _safe(
      () => db
          .collection('receipts')
          .where('deliveryMgrId', isEqualTo: uid)
          .limit(200)
          .get(),
    );
  }

  static void _sortNotifications(List<NoticeRecord> list) {
    list.sort((a, b) {
      final da = a.createdAt?.millisecondsSinceEpoch ?? 0;
      final db = b.createdAt?.millisecondsSinceEpoch ?? 0;
      return db.compareTo(da);
    });
  }

  static void _sortReceipts(List<ReceiptRecord> list) {
    list.sort((a, b) {
      final da = a.sentAt?.millisecondsSinceEpoch ?? 0;
      final db = b.sentAt?.millisecondsSinceEpoch ?? 0;
      return db.compareTo(da);
    });
  }

  static void _sortCommissions(List<CommissionRecord> list) {
    list.sort((a, b) {
      final da = a.sortAt?.millisecondsSinceEpoch ?? 0;
      final db = b.sortAt?.millisecondsSinceEpoch ?? 0;
      return db.compareTo(da);
    });
  }

  Future<List<NoticeRecord>> fetchNotificationsOnce(String uid) async {
    final snap = await _notificationsSnapshot(uid);
    if (snap == null) throw Exception('تعذر تحميل الإشعارات');
    final list = snap.docs.map((d) => NoticeRecord(d.id, d.data())).toList();
    _sortNotifications(list);
    return list;
  }

  Future<List<ReceiptRecord>> fetchReceiptsOnce(String uid, bool isSuper) async {
    final snap = await _receiptsSnapshot(uid, isSuper);
    if (snap == null) throw Exception('تعذر تحميل السندات');
    final list = snap.docs.map((d) => ReceiptRecord(d.id, d.data())).toList();
    _sortReceipts(list);
    return list;
  }

  /// يجمع عمولات المندوب من الحقلين `employeeId` و`userId` (كلاهما مستخدم في
  /// بيانات الإنتاج) مع إزالة التكرار حسب معرّف الوثيقة.
  Future<List<CommissionRecord>> fetchCommissionsOnce(String uid, bool isSuper) async {
    if (isSuper) {
      final snap = await _safe(() => db.collection('commissions').limit(500).get());
      if (snap == null) throw Exception('تعذر تحميل العمولات');
      final list = snap.docs.map((d) => CommissionRecord(d.id, d.data())).toList();
      _sortCommissions(list);
      return list;
    }

    final queries = <Query<Map<String, dynamic>>>[
      db.collection('commissions').where('employeeId', isEqualTo: uid).limit(500),
      db.collection('commissions').where('userId', isEqualTo: uid).limit(200),
    ];
    final merged = <String, CommissionRecord>{};
    var succeeded = 0;
    for (final q in queries) {
      try {
        final snap = await q.get();
        succeeded++;
        for (final d in snap.docs) {
          merged[d.id] = CommissionRecord(d.id, d.data());
        }
      } catch (_) {
        // قد يمنع أحد الاستعلامين بقواعد الأمان حسب الحقول المتاحة؛ نكمل بالآخر.
      }
    }
    if (succeeded == 0) throw Exception('تعذر تحميل العمولات');
    final list = merged.values.toList();
    _sortCommissions(list);
    return list;
  }

  Future<List<DeliveryOrder>> fetchOrdersOnce() async {
    final snap = await _ordersSnapshot();
    if (snap == null) throw Exception('تعذر تحميل الطلبات');
    return snap.docs.map((d) => _buildOrder(d.id, d.data())).toList();
  }

  Future<DeliveryDataBundle> loadAll(DeliveryProfile profile) async {
    final suppliersSnap = await _safe(
      () => db.collection('config').doc('suppliers').get(),
    );
    _supplierIndex = _suppliersIndexFrom(suppliersSnap);

    final ordersF = _ordersSnapshot();
    final notificationsF = _notificationsSnapshot(profile.uid);
    final receiptsF = _receiptsSnapshot(profile.uid, profile.isSuper);
    final commissionsF = fetchCommissionsOnce(profile.uid, profile.isSuper).then<
        List<CommissionRecord>>(
      (list) => list,
      onError: (Object _) => <CommissionRecord>[],
    );
    final settingsF = _safe(() => db.collection('config').doc('settings').get());
    final ratesF = _safe(
      () => db.collection('config').doc('commission_rates').get(),
    );

    final ordersSnap = await ordersF;
    final notificationsSnap = await notificationsF;
    final receiptsSnap = await receiptsF;
    final settingsSnap = await settingsF;
    final ratesSnap = await ratesF;

    if (ordersSnap == null) {
      throw Exception('تعذر تحميل الطلبات — تحقق من الاتصال والصلاحيات');
    }

    final orders = ordersSnap.docs
        .map((d) => _buildOrder(d.id, d.data()))
        .toList();
    final notifications = notificationsSnap == null
        ? <NoticeRecord>[]
        : notificationsSnap.docs
            .map((d) => NoticeRecord(d.id, d.data()))
            .toList();
    _sortNotifications(notifications);
    final receipts = receiptsSnap == null
        ? <ReceiptRecord>[]
        : receiptsSnap.docs.map((d) => ReceiptRecord(d.id, d.data())).toList();
    _sortReceipts(receipts);
    final commissions = await commissionsF;
    _sortCommissions(commissions);

    final settings = settingsSnap != null && settingsSnap.exists
        ? (settingsSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};
    final rates = ratesSnap != null && ratesSnap.exists
        ? (ratesSnap.data() ?? const <String, dynamic>{})
        : const <String, dynamic>{};

    return DeliveryDataBundle(
      orders: orders,
      receipts: receipts,
      commissions: commissions,
      notifications: notifications,
      settings: settings,
      commissionRates: rates,
    );
  }

  // ───────────────────────── live watchers ─────────────────────────

  Stream<List<T>> _poll<T>(Future<List<T>> Function() once) async* {
    try {
      yield await once();
    } catch (_) {
      // أول قراءة قد تفشل مؤقتاً — نكمل الاستقصاء بدل إسقاط الشاشة.
    }
    await for (final _ in Stream<void>.periodic(pollInterval)) {
      try {
        yield await once();
      } catch (_) {
        // تجاهل أخطاء القراءة المؤقتة أثناء الاستقصاء.
      }
    }
  }

  Stream<List<DeliveryOrder>> watchOrders() {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<DeliveryOrder>(fetchOrdersOnce);
    }
    return db
        .collection('orders')
        .limit(300)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => _buildOrder(d.id, d.data())).toList());
  }

  Stream<List<NoticeRecord>> watchNotifications(String uid) {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<NoticeRecord>(() => fetchNotificationsOnce(uid));
    }
    return db
        .collection('notifications')
        .where('userId', isEqualTo: uid)
        .limit(200)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => NoticeRecord(d.id, d.data())).toList();
      _sortNotifications(list);
      return list;
    });
  }

  Stream<List<ReceiptRecord>> watchReceipts(String uid, bool isSuper) {
    if (FirebaseBootstrap.noEventChannels) {
      return _poll<ReceiptRecord>(() => fetchReceiptsOnce(uid, isSuper));
    }
    return _receiptsQuery(uid, isSuper).snapshots().map((snap) {
      final list = snap.docs.map((d) => ReceiptRecord(d.id, d.data())).toList();
      _sortReceipts(list);
      return list;
    });
  }

  Stream<List<CommissionRecord>> watchCommissions(String uid, bool isSuper) {
    // العمولات قليلة التغيّر؛ الاستقصاء الدوري يضمن دمج employeeId وuserId معاً
    // على جميع المنصات دون تعقيد دمج عدة اشتراكات حيّة.
    return _poll<CommissionRecord>(() => fetchCommissionsOnce(uid, isSuper));
  }

  Query<Map<String, dynamic>> _receiptsQuery(String uid, bool isSuper) {
    if (isSuper) {
      return db.collection('receipts').limit(200);
    }
    return db
        .collection('receipts')
        .where('deliveryMgrId', isEqualTo: uid)
        .limit(200);
  }

  // ───────────────────────── internal helpers ─────────────────────────

  Future<DeliveryOrder?> _latestOrder(String id) async {
    final snap = await db.collection('orders').doc(id).get();
    if (!snap.exists) return null;
    return _buildOrder(id, snap.data());
  }

  List<Map<String, dynamic>> _rawItems(DeliveryOrder order) => order.items
      .map((it) => <String, dynamic>{
            'name': it.name,
            'qty': it.qty,
            'price': it.price,
            'category': it.category,
            if (it.supplierId.isNotEmpty) 'supplierId': it.supplierId,
            if (it.supplierName.isNotEmpty) 'supplierName': it.supplierName,
            if (it.supplierPhone.isNotEmpty) 'supplierPhone': it.supplierPhone,
            if (it.variant.isNotEmpty) 'variant': it.variant,
            if (it.imageUrl.isNotEmpty) 'img': it.imageUrl,
          })
      .toList();

  Future<void> _logActivity({
    required String action,
    required String orderId,
    required DeliveryProfile actor,
    String details = '',
  }) async {
    try {
      await db.collection('activity_log').add(<String, dynamic>{
        'action': action,
        'orderId': orderId,
        'orderNumber': shortOrderId(orderId),
        'actorId': actor.uid,
        'actorName': actor.name,
        'actorRole': actor.role,
        'role': actor.role,
        'details': details,
        'source': 'delivery_app',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> _notifyCustomer({
    required String customerId,
    required String title,
    required String body,
    required String event,
    required String icon,
    String? orderId,
  }) async {
    final cid = customerId.trim();
    if (cid.isEmpty) return;
    final deepLink = orderId != null && orderId.trim().isNotEmpty
        ? 'orders/${orderId.trim()}'
        : 'orders';
    try {
      await db.collection('notifications').add(<String, dynamic>{
        'userId': cid,
        'title': title,
        'body': body,
        'type': 'order',
        'event': event,
        'icon': icon,
        'deepLink': deepLink,
        'important': true,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
    try {
      await db.collection('push_queue').add(<String, dynamic>{
        'userId': cid,
        'title': title,
        'body': body,
        'type': 'order',
        'event': event,
        'important': true,
        'data': <String, dynamic>{
          'deepLink': deepLink,
          'event': event,
          'type': 'order',
        },
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<String> _generateUniqueOtp() async {
    var code = (100000 + _rng.nextInt(900000)).toString();
    for (var i = 0; i < 10; i++) {
      code = (100000 + _rng.nextInt(900000)).toString();
      try {
        final snap =
            await db.collection('pickup_verifications').doc(code).get();
        if (!snap.exists) return code;
      } catch (_) {
        return code;
      }
    }
    return code;
  }

  Future<void> _savePickupVerification(
    DeliveryOrder order,
    String otp,
    DeliveryProfile actor,
  ) async {
    final isPaid = order.isPaid;
    final amount = isPaid ? 0.0 : order.total;
    try {
      await db.collection('pickup_verifications').doc(otp).set(<String, dynamic>{
        'orderId': order.id,
        'orderNumber': order.shortId,
        'customerId': order.customerId,
        'customerName': order.customerName,
        'customerPhone': order.customerPhone,
        'total': order.total,
        'items': _rawItems(order),
        'pickupPointName': order.pickupPointName,
        'paymentStatus': isPaid ? 'paid' : 'cod',
        'amountToCollect': amount,
        'deliveryMgrId': actor.uid,
        'deliveryMgrName': actor.name,
        'deliveryMgrPhone': actor.phone,
        'createdAt': FieldValue.serverTimestamp(),
        'used': false,
      });
    } catch (_) {
      // لا نُفشل بدء التوصيل إن تعذر حفظ وثيقة نقطة الاستلام؛ الطلب نفسه
      // يحمل OTP ويمكن إعادة المحاولة لاحقاً.
    }
  }

  Future<void> _markPickupVerification(
    String otp,
    String action,
  ) async {
    final code = otp.trim();
    if (code.isEmpty) return;
    try {
      await db.collection('pickup_verifications').doc(code).update(<String, dynamic>{
        'used': true,
        'action': action,
        'usedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  // ───────────────────────── actions ─────────────────────────

  Future<DeliveryActionResult> acceptOrder(
    String orderId,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId == actor.uid) {
        return DeliveryActionResult.ok(message: 'المهمة مسندة إليك بالفعل');
      }
      if (current.deliveryMgrId.isNotEmpty) {
        return DeliveryActionResult.fail('تم قبول الطلب من مندوب آخر');
      }
      if (current.stage != DlvStage.awaitingCategories &&
          current.stage != DlvStage.preparing &&
          current.stage != DlvStage.readyForPickup) {
        return DeliveryActionResult.fail(
          'لا يمكن قبول المهمة في مرحلتها الحالية (${current.stageLabel})',
        );
      }
      if (!current.allDeptsConfirmed) {
        return DeliveryActionResult.fail(
          'لم تؤكد كل الأقسام بعد — لا يمكن قبول المهمة',
        );
      }
      await db.collection('orders').doc(orderId).update(<String, dynamic>{
        'deliveryMgrId': actor.uid,
        'deliveryMgrName': actor.name,
        'deliveryMgrPhone': actor.phone,
        'deliveryAcceptedAt': FieldValue.serverTimestamp(),
        'fulfillmentStage': DlvStage.readyForPickup,
        'workflowStatus': DlvStage.readyForPickup,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _logActivity(
        action: 'delivery_accepted',
        orderId: orderId,
        actor: actor,
        details: 'قبول المهمة للتوصيل',
      );
      return DeliveryActionResult.ok(message: 'تم قبول المهمة');
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  Future<DeliveryActionResult> pickupOrder(
    String orderId,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذه المهمة غير مسندة إليك');
      }
      if (current.stage == DlvStage.pickedUp) {
        return DeliveryActionResult.ok(message: 'تم استلام الطلب مسبقاً');
      }
      if (current.stage != DlvStage.readyForPickup &&
          current.stage != DlvStage.preparing) {
        return DeliveryActionResult.fail(
          'لا يمكن تأكيد الاستلام في المرحلة الحالية (${current.stageLabel})',
        );
      }
      await db.collection('orders').doc(orderId).update(<String, dynamic>{
        'fulfillmentStage': DlvStage.pickedUp,
        'workflowStatus': DlvStage.pickedUp,
        'pickedUpAt': FieldValue.serverTimestamp(),
        'pickedUpBy': actor.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _notifyCustomer(
        customerId: current.customerId,
        title: '📦 تم استلام طلبك من المصدر',
        body: 'طلبك #${current.shortId} جاهز للتوصيل',
        event: 'order_picked_up',
        icon: '📦',
        orderId: orderId,
      );
      await _logActivity(
        action: 'delivery_picked_up',
        orderId: orderId,
        actor: actor,
        details: 'استلام الطلب من المصدر',
      );
      return DeliveryActionResult.ok(message: 'تم تأكيد الاستلام');
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  Future<DeliveryActionResult> startDelivery(
    String orderId,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذه المهمة غير مسندة إليك');
      }
      if (current.stage != DlvStage.pickedUp) {
        if (current.stage == DlvStage.onTheWay &&
            current.deliveryOTP.isNotEmpty) {
          return DeliveryActionResult.ok(
            otp: current.deliveryOTP,
            message: 'التوصيل بدأ مسبقاً',
          );
        }
        return DeliveryActionResult.fail(
          'يجب تأكيد الاستلام من المصدر أولاً (${current.stageLabel})',
        );
      }
      final otp = await _generateUniqueOtp();
      await db.collection('orders').doc(orderId).update(<String, dynamic>{
        'fulfillmentStage': DlvStage.onTheWay,
        'workflowStatus': 'sent_to_customer',
        'onTheWayAt': FieldValue.serverTimestamp(),
        'deliveryStartedBy': actor.uid,
        'deliveryOTP': otp,
        'deliveryOTPAt': FieldValue.serverTimestamp(),
        'deliveryOTPCreatedAt': FieldValue.serverTimestamp(),
        'deliveryOTPVerified': false,
        'deliveryOTPUsed': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _savePickupVerification(current, otp, actor);
      await _notifyCustomer(
        customerId: current.customerId,
        title: '🚚 طلبك في الطريق إليك',
        body: 'رمز التسليم: $otp — أعطِه للمندوب عند استلام طلبك',
        event: 'on_the_way',
        icon: '🚚',
        orderId: orderId,
      );
      await _logActivity(
        action: 'delivery_started',
        orderId: orderId,
        actor: actor,
        details: 'بدء التوصيل وتوليد رمز التسليم',
      );
      return DeliveryActionResult.ok(
        otp: otp,
        message: 'بدأ التوصيل — أُرسل رمز التسليم للعميل',
      );
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  /// يعيد استخدام OTP الموجود، أو يولّد رمزاً جديداً للطلب الذي في الطريق
  /// ولم يكن يحمل رمزاً (بيانات قديمة).
  Future<DeliveryActionResult> ensureOtp(
    String orderId,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذه المهمة غير مسندة إليك');
      }
      if (current.stage != DlvStage.onTheWay) {
        return DeliveryActionResult.fail(
          'توليد الرمز متاح فقط للطلبات في الطريق (${current.stageLabel})',
        );
      }
      if (current.deliveryOTP.isNotEmpty) {
        return DeliveryActionResult.ok(
          otp: current.deliveryOTP,
          message: 'رمز التسليم موجود مسبقاً',
        );
      }
      final otp = await _generateUniqueOtp();
      await db.collection('orders').doc(orderId).update(<String, dynamic>{
        'deliveryOTP': otp,
        'deliveryOTPAt': FieldValue.serverTimestamp(),
        'deliveryOTPCreatedAt': FieldValue.serverTimestamp(),
        'deliveryOTPVerified': false,
        'deliveryOTPUsed': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _savePickupVerification(current, otp, actor);
      await _notifyCustomer(
        customerId: current.customerId,
        title: '🚚 رمز تسليم طلبك',
        body: 'رمز التسليم: $otp — أعطِه للمندوب عند استلام طلبك',
        event: 'on_the_way',
        icon: '🔐',
        orderId: orderId,
      );
      await _logActivity(
        action: 'delivery_otp_generated',
        orderId: orderId,
        actor: actor,
        details: 'توليد رمز تسليم جديد',
      );
      return DeliveryActionResult.ok(
        otp: otp,
        message: 'تم توليد رمز التسليم',
      );
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  Future<DeliveryActionResult> deliverOrder(
    String orderId,
    String enteredOtp,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذه المهمة غير مسندة إليك');
      }
      if (current.stage == DlvStage.delivered ||
          current.stage == DlvStage.completed) {
        return DeliveryActionResult.fail('تم تسليم هذا الطلب مسبقاً');
      }
      if (current.stage != DlvStage.onTheWay) {
        return DeliveryActionResult.fail(
          'لا يمكن تأكيد التسليم في المرحلة الحالية (${current.stageLabel})',
        );
      }
      final expected = current.deliveryOTP.trim();
      final entered = enteredOtp.trim();
      if (expected.isEmpty) {
        return DeliveryActionResult.fail(
          'لا يوجد رمز تسليم لهذا الطلب — ولّد الرمز أولاً ثم اطلبه من العميل',
        );
      }
      if (entered.isEmpty) {
        return DeliveryActionResult.fail('أدخل رمز التسليم المكوّن من 6 أرقام');
      }
      if (entered != expected) {
        return DeliveryActionResult.fail('رمز التسليم غير صحيح — لم يتم التسليم');
      }

      final isCod = !current.isPaid;
      final amount = isCod
          ? (current.total > 0 ? current.total : current.amountToCollect)
          : 0.0;
      final update = <String, dynamic>{
        'fulfillmentStage': DlvStage.delivered,
        'workflowStatus': DlvStage.delivered,
        'deliveredAt': FieldValue.serverTimestamp(),
        'deliveredBy': actor.uid,
        'deliveryOTPVerified': true,
        'deliveryOTPUsed': true,
        'pickupPointDeliveryAt': FieldValue.serverTimestamp(),
        'receivedByCustomer': true,
        '__pvOTP': expected,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (isCod) {
        update['codCollected'] = true;
        update['codAmount'] = amount;
        update['codCollectedAt'] = FieldValue.serverTimestamp();
      }
      await db.collection('orders').doc(orderId).update(update);
      await _markPickupVerification(expected, 'delivered');
      await _notifyCustomer(
        customerId: current.customerId,
        title: '✅ تم تسليم طلبك بنجاح',
        body: 'شكراً لثقتك في CHIZEN — نتمنى لك تجربة ممتعة',
        event: 'order_delivered',
        icon: '✅',
        orderId: orderId,
      );
      await _logActivity(
        action: 'delivery_delivered',
        orderId: orderId,
        actor: actor,
        details: isCod
            ? 'تم التسليم وتحصيل COD: ${formatPlain(amount)} ر.ي'
            : 'تم التسليم للعميل',
      );
      return DeliveryActionResult.ok(
        message: isCod
            ? 'تم التسليم وتحصيل ${formatMoney(amount)}'
            : 'تم التسليم بنجاح',
      );
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  Future<DeliveryActionResult> returnOrder(
    String orderId,
    String reason,
    DeliveryProfile actor,
  ) async {
    try {
      final why = reason.trim();
      if (why.isEmpty) {
        return DeliveryActionResult.fail('حدد سبب تعذر التسليم');
      }
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذه المهمة غير مسندة إليك');
      }
      if (current.stage != DlvStage.onTheWay &&
          current.stage != DlvStage.pickedUp) {
        return DeliveryActionResult.fail(
          'لا يمكن تسجيل الإرجاع في المرحلة الحالية (${current.stageLabel})',
        );
      }
      await db.collection('orders').doc(orderId).update(<String, dynamic>{
        'fulfillmentStage': DlvStage.returnPending,
        'workflowStatus': DlvStage.returnPending,
        'returnReason': why,
        'returnInitiatedAt': FieldValue.serverTimestamp(),
        'returnPendingAt': FieldValue.serverTimestamp(),
        'returnFromPickupPoint': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (current.deliveryOTP.isNotEmpty) {
        await _markPickupVerification(current.deliveryOTP, 'returned');
      }
      await _notifyCustomer(
        customerId: current.customerId,
        title: '↩️ تعذر تسليم طلبك',
        body: 'تم تسجيل تعذر التسليم: $why. سنتواصل معك قريباً.',
        event: 'order_return_pending',
        icon: '↩️',
        orderId: orderId,
      );
      await _logActivity(
        action: 'delivery_return_pending',
        orderId: orderId,
        actor: actor,
        details: 'تعذر التسليم — السبب: $why',
      );
      return DeliveryActionResult.ok(message: 'تم تسجيل الإرجاع وإشعار العميل');
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  Future<DeliveryActionResult> sendToAccountant(
    String orderId,
    DeliveryProfile actor,
  ) async {
    try {
      final current = await _latestOrder(orderId);
      if (current == null) return DeliveryActionResult.fail('الطلب غير موجود');
      if (current.deliveryMgrId != actor.uid) {
        return DeliveryActionResult.fail('هذا الطلب غير مسند إليك');
      }
      if (!current.isDelivered) {
        return DeliveryActionResult.fail('لا يمكن إرسال السند قبل تأكيد التسليم');
      }
      if (current.receiptSent) {
        return DeliveryActionResult.fail('تم إرسال السند للمحاسب مسبقاً');
      }

      final receiptRef = db.collection('receipts').doc();
      final batch = db.batch();
      final isPaid = current.isPaid;
      batch.set(receiptRef, <String, dynamic>{
        'orderId': orderId,
        'orderNumber': current.shortId,
        'customerName': current.customerName,
        'customerPhone': current.customerPhone,
        'items': _rawItems(current),
        'total': current.total,
        'subtotal': current.subtotal,
        'shipping': current.shipping,
        'discount': current.discount,
        'currency': current.currency,
        'deliveryAddress': current.deliveryAddress,
        'paymentMethod': isPaid ? 'paid' : 'cod',
        'paymentStatus': isPaid ? 'paid' : 'cod',
        'amountToCollect': isPaid ? 0.0 : current.amountToCollect,
        'codCollected': current.codCollected,
        'codAmount': current.codAmount,
        'deliveryMgrId': actor.uid,
        'deliveryMgrName': actor.name,
        'deliveryMgrPhone': actor.phone,
        'deliveredAt': current.deliveredAt != null
            ? Timestamp.fromDate(current.deliveredAt!)
            : FieldValue.serverTimestamp(),
        'sentAt': FieldValue.serverTimestamp(),
        'status': 'pending_review',
        'source': 'delivery_app',
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(db.collection('orders').doc(orderId), <String, dynamic>{
        'accountantReviewStatus': 'pending',
        'receiptSentToAccountantAt': FieldValue.serverTimestamp(),
        'receiptId': receiptRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      // إشعار المحاسبين (داخل التطبيق + قناة الإشعارات الفورية)
      try {
        final accs = await db
            .collection('users')
            .where('role', isEqualTo: 'accountant')
            .get();
        final title = '📄 سند جديد للمراجعة';
        final body = 'طلب #${current.shortId} — ${formatMoney(current.total)}';
        final deepLink = 'receipts/${receiptRef.id}';
        for (final a in accs.docs) {
          final uid = a.id;
          await _ignore(() async {
            await db.collection('notifications').add(<String, dynamic>{
              'userId': uid,
              'title': title,
              'body': body,
              'type': 'receipt',
              'event': 'receipt_received',
              'icon': '📄',
              'deepLink': deepLink,
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
          });
          await _ignore(() async {
            await db.collection('push_queue').add(<String, dynamic>{
              'userId': uid,
              'title': title,
              'body': body,
              'type': 'receipt',
              'event': 'receipt_received',
              'important': true,
              'data': <String, dynamic>{
                'deepLink': deepLink,
                'event': 'receipt_received',
                'type': 'receipt',
              },
              'status': 'pending',
              'createdAt': FieldValue.serverTimestamp(),
            });
          });
        }
      } catch (_) {}

      await _logActivity(
        action: 'receipt_sent_accountant',
        orderId: orderId,
        actor: actor,
        details: 'إرسال السند للمحاسب — ${formatMoney(current.total)}',
      );
      return DeliveryActionResult.ok(
        receiptId: receiptRef.id,
        message: 'تم إرسال السند للمحاسب',
      );
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    }
  }

  // ───────────────────────── notifications ─────────────────────────

  Future<String?> markNotificationRead(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      await db.collection('notifications').doc(id).update(<String, dynamic>{
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<String?> markAllNotificationsRead(List<String> ids) async {
    final clean = ids.where((e) => e.trim().isNotEmpty).toList();
    if (clean.isEmpty) return null;
    try {
      const chunk = 400;
      for (var i = 0; i < clean.length; i += chunk) {
        final batch = db.batch();
        for (final id in clean.skip(i).take(chunk)) {
          batch.update(db.collection('notifications').doc(id), <String, dynamic>{
            'read': true,
            'readAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
      return null;
    } catch (e) {
      return friendlyError(e);
    }
  }
}
