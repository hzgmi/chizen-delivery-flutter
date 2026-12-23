import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../core/diag.dart';
import '../core/format.dart';
import '../data/delivery_service.dart';
import '../data/firebase_bootstrap.dart';
import '../data/models.dart';

enum DeliveryStatus { booting, signedOut, loading, ready, failure }

class DeliveryController extends ChangeNotifier {
  DeliveryService? _service;
  StreamSubscription<User?>? _authSub;
  User? _sessionUser;

  StreamSubscription<List<DeliveryOrder>>? _ordersSub;
  StreamSubscription<List<NoticeRecord>>? _notifsSub;
  StreamSubscription<List<ReceiptRecord>>? _receiptsSub;
  StreamSubscription<List<CommissionRecord>>? _commissionsSub;

  bool _disposed = false;
  int _authSeq = 0;
  String? _activeUid;

  static const Duration _resolveTimeout = Duration(seconds: 15);
  static const Duration _loadTimeout = Duration(seconds: 35);
  static const Duration _signInTimeout = Duration(seconds: 30);
  static const Duration _signOutTimeout = Duration(seconds: 10);

  DeliveryStatus status = DeliveryStatus.booting;
  String? bootstrapError;
  String? authError;
  String? dataError;
  DeliveryProfile? me;
  bool signingIn = false;
  bool refreshing = false;
  DateTime? lastLoadedAt;

  List<DeliveryOrder> orders = <DeliveryOrder>[];
  List<ReceiptRecord> receipts = <ReceiptRecord>[];
  List<CommissionRecord> commissions = <CommissionRecord>[];
  List<NoticeRecord> notifications = <NoticeRecord>[];
  Map<String, dynamic> settings = const <String, dynamic>{};
  Map<String, dynamic> commissionRates = const <String, dynamic>{};

  final Set<String> _busy = <String>{};

  // فلاتر شاشة الطلبات
  String filterTab = 'available';
  String searchQuery = '';
  String filterStage = 'all';
  String filterPayment = 'all';
  String filterDate = 'all';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String get uid => me?.uid ?? '';
  bool get isSuper => me?.isSuper ?? false;
  bool isBusy(String key) => _busy.contains(key);

  DeliveryOrder? orderById(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  // ───────────────────────── config ─────────────────────────

  double get commissionRate {
    final cr = asMap(settings['commission_rates']);
    return firstNonZero([
      asDouble(cr['delivery_mgr']),
      asDouble(commissionRates['delivery_mgr']),
      10,
    ]);
  }

  StoreConfig get storeConfig {
    String pick(List<String> keys, String fallback) {
      for (final k in keys) {
        final v = asString(settings[k]).trim();
        if (v.isNotEmpty) return v;
      }
      return fallback;
    }

    final phone = pick(
      const ['contactPhone', 'phone', 'storePhone', 'whatsapp'],
      '',
    );
    return StoreConfig(
      storeName: pick(const ['storeName', 'store_name', 'name'], 'CHIZEN'),
      slogan: pick(const ['slogan', 'tagline', 'description'], 'متجرك الموثوق'),
      contactPhone: phone,
      contactWhatsapp: pick(
        const ['contactWhatsapp', 'whatsapp', 'contactPhone', 'phone'],
        phone,
      ),
      contactEmail: pick(const ['contactEmail', 'email', 'supportEmail'], ''),
      currency: pick(const ['currency'], 'YER'),
      deliveryCommissionRate: commissionRate,
      appCommissionRate: asDouble(commissionRates['delivery_mgr']),
    );
  }

  // ───────────────────────── lifecycle ─────────────────────────

  Future<void> start() async {
    status = DeliveryStatus.booting;
    bootstrapError = null;
    _notify();
    Diag.trace('start: firebase init');
    var ok = FirebaseBootstrap.ready;
    if (!ok) ok = await FirebaseBootstrap.init();
    if (_disposed) return;
    if (!ok) {
      status = DeliveryStatus.failure;
      dataError = FirebaseBootstrap.error ?? 'تعذر تهيئة Firebase';
      bootstrapError = dataError;
      _notify();
      return;
    }
    try {
      _service ??=
          DeliveryService(FirebaseFirestore.instance, FirebaseAuth.instance);
      if (FirebaseBootstrap.noEventChannels) {
        // ويندوز: لا نستمع لقناة auth-state الأصلية (تسبب انهياراً أصلياً).
        // نستعيد الجلسة المحفوظة (Persistence.LOCAL) يدوياً إن وُجدت.
        _restoreCachedSession();
        return;
      }
      _authSub ??= FirebaseAuth.instance.authStateChanges().listen(
            (user) {
              Diag.trace('auth event: ${user?.uid ?? 'null'}');
              unawaited(_onAuthChanged(user));
            },
            onError: (Object e) {
              Diag.trace('auth stream error: $e');
            },
          );
      Diag.trace('start: auth listener attached');
      // أندرويد: القناة الأصلية تسقط أول حدث (الحالة الأولية) فلا يصل حدث
      // الجلسة المحفوظة عند الإقلاع. نتحقق من currentUser مباشرة أيضاً.
      _restoreCachedSession();
    } catch (e) {
      if (_disposed) return;
      status = DeliveryStatus.failure;
      dataError = friendlyError(e);
      bootstrapError = dataError;
      _notify();
    }
  }

  void _restoreCachedSession() {
    User? cached;
    try {
      cached = FirebaseAuth.instance.currentUser;
    } catch (_) {
      cached = null;
    }
    if (cached != null) {
      Diag.trace('start: cached user uid=${cached.uid}');
      unawaited(_onAuthChanged(cached));
      return;
    }
    Diag.trace('start: no cached user -> signedOut');
    status = DeliveryStatus.signedOut;
    _notify();
  }

  void _cancelLive() {
    _ordersSub?.cancel();
    _ordersSub = null;
    _notifsSub?.cancel();
    _notifsSub = null;
    _receiptsSub?.cancel();
    _receiptsSub = null;
    _commissionsSub?.cancel();
    _commissionsSub = null;
  }

  Future<void> _onAuthChanged(User? user) async {
    if (_disposed) return;
    final service = _service;
    if (service == null) return;

    if (signingIn) {
      signingIn = false;
      _notify();
    }

    if (user == null) {
      if (status == DeliveryStatus.signedOut &&
          me == null &&
          _sessionUser == null &&
          _activeUid == null) {
        return;
      }
    } else {
      // تجاهل الأحداث المكررة لنفس الجلسة (حدث auth-state + استدعاء مباشر بعد
      // تسجيل الدخول) حتى لا يُعاد التحميل من الصفر أو تُلغى عملية جارية.
      if (_sessionUser?.uid == user.uid &&
          _activeUid == user.uid &&
          (status == DeliveryStatus.loading ||
              status == DeliveryStatus.ready)) {
        Diag.trace('auth: duplicate event ignored uid=${user.uid}');
        return;
      }
    }

    final seq = ++_authSeq;
    _cancelLive();
    Diag.trace(
      'auth changed: uid=${user?.uid ?? 'null'} prev=${status.name} seq=$seq',
    );
    _sessionUser = user;
    _activeUid = user?.uid;

    if (user == null) {
      _clearData();
      me = null;
      status = DeliveryStatus.signedOut;
      _notify();
      return;
    }

    me = null;
    _clearData();
    status = DeliveryStatus.loading;
    dataError = null;
    authError = null;
    _notify();

    DeliveryResolution resolution;
    try {
      resolution =
          await service.resolveDelivery(user).timeout(_resolveTimeout);
    } on TimeoutException {
      if (seq != _authSeq || _disposed) return;
      Diag.trace('resolveDelivery: TIMEOUT');
      dataError =
          'انتهت مهلة التحقق من حساب المندوب — تحقق من الاتصال بالإنترنت ثم أعد المحاولة.';
      status = DeliveryStatus.failure;
      _notify();
      return;
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      Diag.trace('resolveDelivery: error $e');
      dataError = friendlyError(e);
      status = DeliveryStatus.failure;
      _notify();
      return;
    }
    if (seq != _authSeq || _disposed) return;

    final profile = resolution.profile;
    if (profile == null || !profile.canUseApp) {
      Diag.trace('resolveDelivery: denied role=${resolution.role}');
      authError = resolution.reason.isNotEmpty
          ? resolution.reason
          : 'هذا الحساب ليس حساب مندوب توصيل.';
      _sessionUser = null;
      _activeUid = null;
      try {
        await service.signOut().timeout(_signOutTimeout);
      } catch (_) {}
      if (seq != _authSeq || _disposed) return;
      me = null;
      _clearData();
      status = DeliveryStatus.signedOut;
      _notify();
      return;
    }

    Diag.trace(
      'resolveDelivery: ok uid=${profile.uid} role=${profile.role} super=${profile.isSuper}',
    );
    me = profile;
    try {
      final bundle = await service.loadAll(profile).timeout(_loadTimeout);
      if (seq != _authSeq || _disposed) return;
      _applyBundle(bundle);
      authError = null;
      dataError = null;
      status = DeliveryStatus.ready;
      _notify();
      Diag.trace(
        'loadAll: ok orders=${orders.length} receipts=${receipts.length} '
        'commissions=${commissions.length} seq=$seq',
      );
      _startLive();
    } on TimeoutException {
      if (seq != _authSeq || _disposed) return;
      Diag.trace('loadAll: TIMEOUT');
      dataError =
          'انتهت مهلة تحميل البيانات — تحقق من الاتصال بالإنترنت ثم أعد المحاولة.';
      status = DeliveryStatus.failure;
      _notify();
    } catch (e) {
      if (seq != _authSeq || _disposed) return;
      Diag.trace('loadAll: error $e');
      dataError = friendlyError(e);
      status = DeliveryStatus.failure;
      _notify();
    }
  }

  void _clearData() {
    orders = <DeliveryOrder>[];
    receipts = <ReceiptRecord>[];
    commissions = <CommissionRecord>[];
    notifications = <NoticeRecord>[];
    settings = const <String, dynamic>{};
    commissionRates = const <String, dynamic>{};
    lastLoadedAt = null;
    refreshing = false;
    _busy.clear();
    filterTab = 'available';
    searchQuery = '';
    filterStage = 'all';
    filterPayment = 'all';
    filterDate = 'all';
  }

  void _applyBundle(DeliveryDataBundle bundle) {
    _applyOrders(bundle.orders);
    receipts = bundle.receipts;
    commissions = bundle.commissions;
    notifications = bundle.notifications;
    settings = bundle.settings;
    commissionRates = bundle.commissionRates;
    lastLoadedAt = DateTime.now();
  }

  bool _isRelevant(DeliveryOrder o) {
    if (isSuper) return true;
    if (uid.isNotEmpty && o.deliveryMgrId == uid) return true;
    if (o.deliveryMgrId.isEmpty) {
      return o.stage == DlvStage.awaitingCategories ||
          o.stage == DlvStage.preparing ||
          o.stage == DlvStage.readyForPickup;
    }
    // توافق مع لوحة delivery.html: طلبات قيد التجهيز تظهر حتى لو أُسندت سابقاً.
    return o.stage == DlvStage.preparing;
  }

  void _applyOrders(List<DeliveryOrder> raw) {
    final list = raw.where(_isRelevant).toList();
    list.sort((a, b) {
      final da = (a.updatedAt ?? a.deliveredAt ?? a.createdAt)
              ?.millisecondsSinceEpoch ??
          0;
      final db = (b.updatedAt ?? b.deliveredAt ?? b.createdAt)
              ?.millisecondsSinceEpoch ??
          0;
      return db.compareTo(da);
    });
    orders = list;
  }

  void _startLive() {
    final service = _service;
    final profile = me;
    if (service == null || profile == null) return;
    _cancelLive();
    _ordersSub = service.watchOrders().listen(
      (list) {
        if (_disposed || status != DeliveryStatus.ready) return;
        _applyOrders(list);
        _notify();
      },
      onError: (Object _) {},
    );
    _notifsSub = service.watchNotifications(profile.uid).listen(
      (list) {
        if (_disposed || status != DeliveryStatus.ready) return;
        notifications = list;
        _notify();
      },
      onError: (Object _) {},
    );
    _receiptsSub = service.watchReceipts(profile.uid, profile.isSuper).listen(
      (list) {
        if (_disposed || status != DeliveryStatus.ready) return;
        receipts = list;
        _notify();
      },
      onError: (Object _) {},
    );
    _commissionsSub =
        service.watchCommissions(profile.uid, profile.isSuper).listen(
      (list) {
        if (_disposed || status != DeliveryStatus.ready) return;
        commissions = list;
        _notify();
      },
      onError: (Object _) {},
    );
  }

  Future<void> _reloadQuietly() async {
    final service = _service;
    final profile = me;
    if (service == null || profile == null) return;
    final seq = _authSeq;
    try {
      final bundle = await service.loadAll(profile).timeout(_loadTimeout);
      if (seq != _authSeq || _disposed) return;
      _applyBundle(bundle);
      dataError = null;
    } catch (_) {}
    if (seq == _authSeq && !_disposed) _notify();
  }

  Future<String?> refresh() async {
    final service = _service;
    final profile = me;
    if (service == null || profile == null) return 'غير مصرح';
    if (refreshing) return null;
    refreshing = true;
    _notify();
    final seq = _authSeq;
    String? err;
    try {
      final bundle = await service.loadAll(profile).timeout(_loadTimeout);
      if (seq == _authSeq && !_disposed) {
        _applyBundle(bundle);
        dataError = null;
      }
    } on TimeoutException {
      err = 'انتهت مهلة تحميل البيانات — تحقق من الاتصال بالإنترنت ثم أعد المحاولة.';
    } catch (e) {
      err = friendlyError(e);
    }
    if (_disposed) return err;
    if (seq == _authSeq) {
      refreshing = false;
      _notify();
    }
    return err;
  }

  Future<void> retry() async {
    if (_service == null) {
      await start();
      return;
    }
    var user = _sessionUser;
    if (user == null) {
      try {
        user = FirebaseAuth.instance.currentUser;
      } catch (_) {
        user = null;
      }
    }
    if (user == null) {
      status = DeliveryStatus.signedOut;
      _notify();
      return;
    }
    await _onAuthChanged(user);
  }

  // ───────────────────────── auth actions ─────────────────────────

  Future<String?> signIn(String email, String password) async {
    final service = _service;
    if (service == null) {
      authError = 'الخدمة غير جاهزة بعد — أعد تشغيل التطبيق';
      _notify();
      return authError;
    }
    if (signingIn) return null;
    signingIn = true;
    authError = null;
    _notify();
    Diag.trace('signIn: start');
    User user;
    try {
      user = await service.signIn(email, password).timeout(_signInTimeout);
      Diag.trace('signIn: ok uid=${user.uid}');
    } on TimeoutException {
      signingIn = false;
      authError =
          'انتهت مهلة تسجيل الدخول — تحقق من الاتصال بالإنترنت وحاول مجدداً';
      _notify();
      return authError;
    } on FirebaseAuthException catch (e) {
      signingIn = false;
      authError = mapAuthError(e);
      Diag.trace('signIn: auth error ${e.code}');
      _notify();
      return authError;
    } catch (e) {
      signingIn = false;
      authError = friendlyError(e);
      Diag.trace('signIn: error $e');
      _notify();
      return authError;
    }
    if (_disposed) return null;
    // لا نعتمد على حدث authStateChanges (قد لا يصل على أندرويد)؛ نكمل مباشرة.
    signingIn = false;
    Diag.trace('signIn: continue to load session');
    await _onAuthChanged(user);
    return null;
  }

  Future<void> signOut() async {
    final service = _service;
    if (service == null) return;
    _cancelLive();
    try {
      await service.signOut().timeout(_signOutTimeout);
    } catch (e) {
      authError = friendlyError(e);
    }
    if (_disposed) return;
    await _onAuthChanged(null);
  }

  Future<String?> sendPasswordReset(String email) async {
    final em = email.trim();
    if (em.isEmpty || !em.contains('@')) return 'أدخل بريداً إلكترونياً صحيحاً';
    try {
      final service = _service;
      if (service == null) return 'الخدمة غير جاهزة بعد';
      await service.sendPasswordReset(em);
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          return 'لا يوجد حساب بهذا البريد الإلكتروني';
        case 'invalid-email':
          return 'البريد الإلكتروني غير صحيح';
        case 'too-many-requests':
          return 'محاولات كثيرة — حاول بعد قليل';
        case 'network-request-failed':
          return 'تعذر الاتصال بالإنترنت';
        default:
          return mapAuthError(e);
      }
    } catch (e) {
      return friendlyError(e);
    }
  }

  // ───────────────────────── orders views & filters ─────────────────────────

  DateTime? _sortDate(DeliveryOrder o) =>
      o.updatedAt ?? o.deliveredAt ?? o.createdAt;

  int _compareDesc(DateTime? a, DateTime? b) =>
      (b?.millisecondsSinceEpoch ?? 0).compareTo(a?.millisecondsSinceEpoch ?? 0);

  List<DeliveryOrder> get availableOrders {
    final list = orders
        .where((o) =>
            o.deliveryMgrId.isEmpty &&
            (o.stage == DlvStage.awaitingCategories ||
                o.stage == DlvStage.preparing ||
                o.stage == DlvStage.readyForPickup))
        .toList();
    int rank(DeliveryOrder o) {
      if (o.stage == DlvStage.readyForPickup) return 0;
      if (o.stage == DlvStage.preparing) return 1;
      return 2;
    }

    list.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      if (c != 0) return c;
      return _compareDesc(_sortDate(a), _sortDate(b));
    });
    return list;
  }

  List<DeliveryOrder> get readyToAcceptOrders =>
      orders.where((o) => o.canAccept).toList();

  List<DeliveryOrder> get myActiveOrders {
    final list = orders
        .where((o) =>
            o.isMine(uid) &&
            (o.stage == DlvStage.readyForPickup ||
                o.stage == DlvStage.preparing ||
                o.stage == DlvStage.pickedUp))
        .toList();
    int rank(DeliveryOrder o) {
      if (o.stage == DlvStage.readyForPickup) return 0;
      if (o.stage == DlvStage.preparing) return 1;
      return 2;
    }

    list.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      if (c != 0) return c;
      return _compareDesc(_sortDate(a), _sortDate(b));
    });
    return list;
  }

  List<DeliveryOrder> get transitOrders {
    final list =
        orders.where((o) => o.isMine(uid) && o.stage == DlvStage.onTheWay).toList();
    list.sort((a, b) => _compareDesc(a.onTheWayAt, b.onTheWayAt));
    return list;
  }

  /// للمدير العام: كل التسليمات؛ للمندوب: تسليماته فقط.
  List<DeliveryOrder> get deliveredOrders {
    final list = orders
        .where((o) => o.isDelivered && (isSuper || o.isMine(uid)))
        .toList();
    list.sort((a, b) => _compareDesc(a.effectiveDeliveredAt, b.effectiveDeliveredAt));
    return list;
  }

  List<DeliveryOrder> get returnPendingOrders {
    final list = orders
        .where((o) => o.isReturnPending && (isSuper || o.isMine(uid)))
        .toList();
    list.sort((a, b) => _compareDesc(a.returnInitiatedAt, b.returnInitiatedAt));
    return list;
  }

  List<DeliveryOrder> _ordersForTab(String tab) {
    switch (tab) {
      case 'available':
        return availableOrders;
      case 'mine':
        return myActiveOrders;
      case 'transit':
        return transitOrders;
      case 'done':
        return deliveredOrders;
      case 'all':
      default:
        final list = orders.toList();
        list.sort((a, b) => _compareDesc(_sortDate(a), _sortDate(b)));
        return list;
    }
  }

  int countForTab(String tab) {
    switch (tab) {
      case 'available':
        return orders
            .where((o) =>
                o.deliveryMgrId.isEmpty &&
                (o.stage == DlvStage.awaitingCategories ||
                    o.stage == DlvStage.preparing ||
                    o.stage == DlvStage.readyForPickup))
            .length;
      case 'mine':
        return orders
            .where((o) =>
                o.isMine(uid) &&
                (o.stage == DlvStage.readyForPickup ||
                    o.stage == DlvStage.preparing ||
                    o.stage == DlvStage.pickedUp))
            .length;
      case 'transit':
        return orders
            .where((o) => o.isMine(uid) && o.stage == DlvStage.onTheWay)
            .length;
      case 'done':
        return orders
            .where((o) => o.isDelivered && (isSuper || o.isMine(uid)))
            .length;
      case 'all':
      default:
        return orders.length;
    }
  }

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      filterStage != 'all' ||
      filterPayment != 'all' ||
      filterDate != 'all';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _matchesFilters(DeliveryOrder o) {
    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      final hay = '${o.searchText} ${o.shortId.toLowerCase()}';
      if (!hay.contains(q)) return false;
    }
    if (filterStage != 'all') {
      switch (filterStage) {
        case 'awaiting':
          if (o.stage != DlvStage.awaitingCategories) return false;
          break;
        case 'preparing':
          if (o.stage != DlvStage.preparing) return false;
          break;
        case 'ready':
          if (o.stage != DlvStage.readyForPickup) return false;
          break;
        case 'picked_up':
          if (o.stage != DlvStage.pickedUp) return false;
          break;
        case 'on_the_way':
          if (o.stage != DlvStage.onTheWay) return false;
          break;
        case 'delivered':
          if (o.stage != DlvStage.delivered && o.stage != DlvStage.completed) {
            return false;
          }
          break;
        case 'return':
          if (o.stage != DlvStage.returnPending && o.stage != DlvStage.returned) {
            return false;
          }
          break;
      }
    }
    if (filterPayment == 'paid' && !o.isPaid) return false;
    if (filterPayment == 'cod' && o.isPaid) return false;
    if (filterDate != 'all') {
      final raw = o.isDelivered ? o.effectiveDeliveredAt : o.createdAt;
      final d = raw?.toLocal();
      if (d == null) return false;
      final now = DateTime.now();
      if (filterDate == 'today' && !_sameDay(d, now)) return false;
      if (filterDate == 'week' && d.isBefore(startOfWeek(now))) return false;
      if (filterDate == 'month' &&
          d.isBefore(DateTime(now.year, now.month, 1))) {
        return false;
      }
    }
    return true;
  }

  List<DeliveryOrder> get visibleOrders =>
      _ordersForTab(filterTab).where(_matchesFilters).toList();

  int get activeFiltersCount {
    var n = 0;
    if (searchQuery.trim().isNotEmpty) n++;
    if (filterStage != 'all') n++;
    if (filterPayment != 'all') n++;
    if (filterDate != 'all') n++;
    return n;
  }

  void setTab(String tab) {
    filterTab = tab;
    _notify();
  }

  void setSearchQuery(String value) {
    searchQuery = value;
    _notify();
  }

  void setStageFilter(String value) {
    filterStage = value;
    _notify();
  }

  void setPaymentFilter(String value) {
    filterPayment = value;
    _notify();
  }

  void setDateFilter(String value) {
    filterDate = value;
    _notify();
  }

  void clearFilters() {
    searchQuery = '';
    filterStage = 'all';
    filterPayment = 'all';
    filterDate = 'all';
    _notify();
  }

  // ───────────────────────── commissions & stats ─────────────────────────

  double get actualCommissionTotal => commissions
      .where((c) => !c.isCancelled)
      .fold(0.0, (a, c) => a + c.amount);

  double get paidCommissionTotal => commissions
      .where((c) => c.isPaid)
      .fold(0.0, (a, c) => a + c.amount);

  double get unpaidCommissionTotal => commissions
      .where((c) => !c.isCancelled && !c.isPaid)
      .fold(0.0, (a, c) => a + c.amount);

  double get monthCommissionTotal {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    return commissions.where((c) {
      if (c.isCancelled) return false;
      final d = c.earnedAt ?? c.createdAt;
      return d != null && !d.toLocal().isBefore(monthStart);
    }).fold(0.0, (a, c) => a + c.amount);
  }

  /// تسليمات لم تُنشأ لها عمولة فعلية بعد (بانتظار تأكيد المحاسب للسند).
  List<DeliveryOrder> get expectedCommissionOrders {
    final ids = commissions
        .where((c) => !c.isCancelled && c.orderId.trim().isNotEmpty)
        .map((c) => c.orderId.trim())
        .toSet();
    return deliveredOrders.where((o) => !ids.contains(o.id)).toList();
  }

  double get expectedCommissionTotal =>
      expectedCommissionOrders.length * commissionRate;

  int get unreadNotifications =>
      notifications.where((n) => !n.read).length;

  DeliveryStats get stats {
    final now = DateTime.now();
    final today = startOfDay(now);
    final weekStart = startOfWeek(now);
    final monthStart = DateTime(now.year, now.month, 1);

    final done = deliveredOrders;
    var deliveredToday = 0;
    var deliveredWeek = 0;
    var codToday = 0.0;
    for (final o in done) {
      final d = o.effectiveDeliveredAt?.toLocal();
      if (d == null) continue;
      if (_sameDay(d, today)) {
        deliveredToday++;
        if (o.codCollected) {
          final collectedAt = (o.codCollectedAt ?? o.effectiveDeliveredAt)?.toLocal();
          if (collectedAt == null || _sameDay(collectedAt, today)) {
            codToday += o.codAmount > 0 ? o.codAmount : o.total;
          }
        }
      }
      if (!d.isBefore(weekStart)) deliveredWeek++;
    }

    var codOutstanding = 0.0;
    for (final o in orders) {
      if (o.isPaid) continue;
      final mine = isSuper
          ? o.deliveryMgrId.isNotEmpty
          : o.isMine(uid);
      if (!mine) continue;
      if (o.stage == DlvStage.readyForPickup ||
          o.stage == DlvStage.pickedUp ||
          o.stage == DlvStage.onTheWay) {
        codOutstanding += o.total > 0 ? o.total : o.amountToCollect;
      }
    }

    final commissionMonth = commissions.where((c) {
      if (c.isCancelled) return false;
      final d = (c.earnedAt ?? c.createdAt)?.toLocal();
      return d != null && !d.isBefore(monthStart);
    }).fold(0.0, (a, c) => a + c.amount);

    return DeliveryStats(
      availableCount: countForTab('available'),
      readyToAcceptCount: readyToAcceptOrders.length,
      waitingDeptsCount: orders
          .where((o) =>
              o.deliveryMgrId.isEmpty &&
              (o.stage == DlvStage.awaitingCategories ||
                  o.stage == DlvStage.preparing ||
                  o.stage == DlvStage.readyForPickup) &&
              !o.allDeptsConfirmed)
          .length,
      myActiveCount: countForTab('mine'),
      transitCount: countForTab('transit'),
      deliveredToday: deliveredToday,
      deliveredWeek: deliveredWeek,
      deliveredTotal: done.length,
      returnPendingCount: returnPendingOrders.length,
      codToday: codToday,
      codOutstanding: codOutstanding,
      receiptsPendingCount: receipts.where((r) => r.isPending).length,
      expectedCommissionToday: deliveredToday * commissionRate,
      earnedCommissionTotal: actualCommissionTotal,
      monthCommissionTotal: commissionMonth,
      unpaidCommissionTotal: unpaidCommissionTotal,
    );
  }

  // ───────────────────────── actions ─────────────────────────

  Future<DeliveryActionResult> _runAction(
    String key,
    Future<DeliveryActionResult> Function(DeliveryProfile actor) fn,
  ) async {
    final actor = me;
    if (_service == null || actor == null) {
      return DeliveryActionResult.fail('غير مصرح');
    }
    if (_busy.contains(key)) {
      return DeliveryActionResult.fail('العملية قيد التنفيذ');
    }
    _busy.add(key);
    _notify();
    try {
      final res = await fn(actor);
      if (res.isOk) await _reloadQuietly();
      return res;
    } catch (e) {
      return DeliveryActionResult.fail(friendlyError(e));
    } finally {
      _busy.remove(key);
      _notify();
    }
  }

  Future<DeliveryActionResult> acceptOrder(DeliveryOrder order) => _runAction(
        'accept:${order.id}',
        (actor) => _service!.acceptOrder(order.id, actor),
      );

  Future<DeliveryActionResult> pickupOrder(DeliveryOrder order) => _runAction(
        'pickup:${order.id}',
        (actor) => _service!.pickupOrder(order.id, actor),
      );

  Future<DeliveryActionResult> startDelivery(DeliveryOrder order) => _runAction(
        'start:${order.id}',
        (actor) => _service!.startDelivery(order.id, actor),
      );

  Future<DeliveryActionResult> ensureOtp(DeliveryOrder order) => _runAction(
        'otp:${order.id}',
        (actor) => _service!.ensureOtp(order.id, actor),
      );

  Future<DeliveryActionResult> deliverOrder(DeliveryOrder order, String otp) =>
      _runAction(
        'deliver:${order.id}',
        (actor) => _service!.deliverOrder(order.id, otp, actor),
      );

  Future<DeliveryActionResult> returnOrder(DeliveryOrder order, String reason) =>
      _runAction(
        'return:${order.id}',
        (actor) => _service!.returnOrder(order.id, reason, actor),
      );

  Future<DeliveryActionResult> sendToAccountant(DeliveryOrder order) =>
      _runAction(
        'send:${order.id}',
        (actor) => _service!.sendToAccountant(order.id, actor),
      );

  Future<String?> markNotificationRead(String id) async {
    final service = _service;
    if (service == null || me == null) return 'غير مصرح';
    final err = await service.markNotificationRead(id);
    if (err == null) {
      notifications = [
        for (final n in notifications)
          if (n.id == id)
            NoticeRecord(n.id, <String, dynamic>{...n.data, 'read': true})
          else
            n,
      ];
      _notify();
    }
    return err;
  }

  Future<String?> markAllNotificationsRead() async {
    final service = _service;
    if (service == null || me == null) return 'غير مصرح';
    final unread =
        notifications.where((n) => !n.read).map((n) => n.id).toList();
    if (unread.isEmpty) return null;
    final err = await service.markAllNotificationsRead(unread);
    if (err == null) {
      notifications = [
        for (final n in notifications)
          NoticeRecord(n.id, <String, dynamic>{...n.data, 'read': true}),
      ];
      _notify();
    }
    return err;
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _cancelLive();
    super.dispose();
  }
}

class DeliveryScope extends InheritedNotifier<DeliveryController> {
  const DeliveryScope({
    super.key,
    required DeliveryController controller,
    required super.child,
  }) : super(notifier: controller);

  static DeliveryController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<DeliveryScope>();
    assert(scope != null, 'DeliveryScope not found in context');
    return scope!.notifier!;
  }

  static DeliveryController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<DeliveryScope>();
    assert(scope != null, 'DeliveryScope not found in context');
    return scope!.notifier!;
  }
}
