/// تبويبات تطبيق المندوب الرئيسية.
enum DeliveryTab { home, orders, earnings, notifications, settings }

/// الانتقال بين تبويبات التطبيق، مع تحديد تبويب فرعي للطلبات عند الحاجة.
typedef DeliveryNavigate = void Function(DeliveryTab tab, [String? orderTab]);
