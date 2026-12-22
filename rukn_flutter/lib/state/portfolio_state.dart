import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../models/portfolio.dart';
import '../services/invest_service.dart';

class PortfolioSummary {
  const PortfolioSummary(this.totalValue, this.totalCost, this.metalValues, this.assetCount);
  final double totalValue;
  final double totalCost;
  final Map<String, double> metalValues;
  final int assetCount;
  double get gainLoss => totalValue - totalCost;
  double get gainLossPercent => totalCost > 0 ? gainLoss / totalCost * 100 : 0;
}

/// Investment portfolio.
///
/// Signed-in customers: the Medusa portfolio module (`/store/portfolio-assets`)
/// is the source of truth and the device keeps a per-customer cache for instant
/// paint. Guests get a device-only portfolio. Spot prices refresh every 30 s, as on the site.
class PortfolioState extends ChangeNotifier {
  static const _spotKey = 'spot_prices_cache';
  static const pollInterval = Duration(seconds: 30);

  List<PortfolioAsset> _assets = [];
  /// Empty while [locked]: a paid portfolio without a subscription shows nothing — not even the
  /// device cache — on every screen (dashboard, zakat, asset detail).
  List<PortfolioAsset> get assets => locked ? const [] : List.unmodifiable(_assets);

  // --- Paid portfolio («اشتراك المحفظة») ---------------------------------------
  // Management can make the portfolio paid from the dashboard. The server answers 402 on
  // `/store/portfolio-assets` without an active subscription; the app mirrors that here so the
  // paywall covers every portfolio screen. Guests cannot subscribe, so a paid portfolio asks
  // them to sign in. An unreadable answer keeps the last known state (never locks a payer out).
  PortfolioAccess _access = PortfolioAccess.open;
  PortfolioAccess get access => _access;
  SubscriptionConfig? _plans;
  /// The plans on sale; non-null only while the portfolio is paid.
  SubscriptionConfig? get plans => _plans;
  DateTime? _accessCheckedAt;
  static const accessRecheck = Duration(minutes: 1);

  /// True when the portfolio is paid and this user may not use it (guest, or no subscription).
  bool get locked => _plans != null && (_customerId == null || !_access.allowed);
  bool get needsSignIn => _plans != null && _customerId == null;

  /// Re-reads whether the portfolio is paid and whether this customer has access. Cheap enough to
  /// call on every visit to a portfolio screen; [force] skips the one-minute reuse.
  Future<void> checkAccess({bool force = false}) async {
    final last = _accessCheckedAt;
    if (!force && last != null && DateTime.now().difference(last) < accessRecheck) return;
    _accessCheckedAt = DateTime.now();
    final owner = _customerId;
    try {
      final config = await InvestService.subscriptionConfig();
      if (owner != _customerId) return;
      if (!config.paid) {
        _plans = null;
        _access = PortfolioAccess.open;
      } else if (owner == null) {
        _plans = config;
        _access = const PortfolioAccess(required: true, allowed: false);
      } else {
        final access = await InvestService.portfolioAccess();
        if (owner != _customerId) return;
        _plans = config;
        _access = access;
      }
      notifyListeners();
    } catch (_) {
      _accessCheckedAt = null;
    }
  }
  SpotPrices? _spot;
  SpotPrices? get spot => _spot;
  bool _loadingPrices = true;
  bool get loadingPrices => _loadingPrices;
  bool get isOffline => _spot?.isStale ?? false;
  bool _syncing = false;
  bool get syncing => _syncing;
  String? _customerId;
  Timer? _timer;

  String _storageKey(String? customerId) => 'portfolio:${customerId ?? 'guest'}';

  void start() {
    if (_timer != null) return;
    refreshPrices();
    _timer = Timer.periodic(pollInterval, (_) => refreshPrices());
  }

  /// Switches the portfolio to [customerId] (null = guest) and loads it.
  Future<void> setCustomer(String? customerId) async {
    if (customerId == _customerId && _assets.isNotEmpty) return;
    _customerId = customerId;
    _access = PortfolioAccess.open;
    _accessCheckedAt = null;
    final prefs = await SharedPreferences.getInstance();
    _assets = _decode(prefs.getString(_storageKey(customerId)));
    notifyListeners();
    unawaited(checkAccess(force: true));
    if (customerId == null) return;
    try {
      _assets = await InvestService.listAssets();
      await _cache();
      notifyListeners();
    } on MedusaError catch (e) {
      // 402 = paid portfolio, no subscription: the server is the gate, so lock now.
      if (e.status == 402) await checkAccess(force: true);
    } catch (_) {
      // offline / expired token — cached copy stays
    }
  }

  /// After a plan is paid: unlock, then pull the holdings the server kept while access lapsed.
  Future<void> reloadAfterSubscribe() async {
    await checkAccess(force: true);
    if (_customerId == null || locked) return;
    try {
      _assets = await InvestService.listAssets();
      await _cache();
      notifyListeners();
    } catch (_) {}
  }

  List<PortfolioAsset> _decode(String? raw) {
    if (raw == null) return [];
    try {
      return [for (final a in asList(jsonDecode(raw))) PortfolioAsset.fromJson(asMap(a))];
    } catch (_) {
      return [];
    }
  }

  Future<void> _cache() async {
    try {
      await (await SharedPreferences.getInstance())
          .setString(_storageKey(_customerId), jsonEncode([for (final a in _assets) a.toJson()]));
    } catch (_) {}
  }

  void _persist(List<PortfolioAsset> next) {
    _assets = next;
    notifyListeners();
    _cache();
  }

  Future<void> _sync(Future<void> Function() action) async {
    _syncing = true;
    notifyListeners();
    try {
      await action();
    } on MedusaError catch (e) {
      if (e.status == 402) await checkAccess(force: true);
    } catch (_) {
      // local copy remains; reconciled on the next full load
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<void> addAsset(PortfolioAsset asset) async {
    if (locked) return;
    final now = DateTime.now().toIso8601String();
    final tempId = 'asset-${DateTime.now().millisecondsSinceEpoch}';
    final local = asset.copyWith(id: tempId, createdAt: now, updatedAt: now);
    _persist([..._assets, local]);
    if (_customerId == null) return;
    await _sync(() async {
      final created = await InvestService.createAsset(local);
      if (!_assets.any((a) => a.id == tempId)) {
        await InvestService.deleteAsset(created.id);
        return;
      }
      _persist([for (final a in _assets) a.id == tempId ? created : a]);
    });
  }

  Future<void> updateAsset(PortfolioAsset asset) async {
    final updated = asset.copyWith(updatedAt: DateTime.now().toIso8601String());
    _persist([for (final a in _assets) a.id == asset.id ? updated : a]);
    if (_customerId == null || !asset.isServerRow) return;
    await _sync(() async {
      final saved = await InvestService.updateAsset(updated);
      _persist([for (final a in _assets) a.id == asset.id ? saved : a]);
    });
  }

  Future<void> deleteAsset(String id) async {
    _persist(_assets.where((a) => a.id != id).toList());
    if (_customerId == null || !id.startsWith('passet_')) return;
    await _sync(() => InvestService.deleteAsset(id));
  }

  PortfolioAsset? byId(String id) => _assets.where((a) => a.id == id).firstOrNull;

  Future<void> refreshPrices() async {
    _loadingPrices = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    SpotPrices? cached;
    try {
      final raw = prefs.getString(_spotKey);
      if (raw != null) cached = SpotPrices.fromJson(asMap(jsonDecode(raw)));
    } catch (_) {}
    try {
      final fresh = await InvestService.fetchSpot();
      _spot = SpotPrices({...?cached?.prices, ...fresh}, DateTime.now());
      await prefs.setString(_spotKey, jsonEncode(_spot!.toJson()));
    } catch (_) {
      _spot = cached ?? SpotPrices(InvestService.fallbackSpot, DateTime.fromMillisecondsSinceEpoch(0));
    }
    _loadingPrices = false;
    notifyListeners();
  }

  double valueOf(PortfolioAsset asset) => _spot == null ? 0 : currentValueSar(asset, _spot!);

  PortfolioSummary get summary {
    final values = <String, double>{};
    var total = 0.0;
    var cost = 0.0;
    for (final a in _assets) {
      final v = valueOf(a);
      total += v;
      cost += a.totalCost;
      values[a.metalType] = (values[a.metalType] ?? 0) + v;
    }
    return PortfolioSummary(total, cost, values, _assets.length);
  }

  ZakatResult? get zakat => _spot == null ? null : calculateZakat(_assets, _spot!);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
