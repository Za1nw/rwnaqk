import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/payment_methods_model.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/repositories/payment_methods_repository.dart';

/// مزود مستودع طرق الدفع والمحافظ ورفع الإيصالات
final paymentMethodsRepositoryProvider =
    Provider<IPaymentMethodsRepository>((ref) {
  final api = ref.watch(apiClientProvider);
  return PaymentMethodsRepositoryImpl(apiClient: api);
});

enum PaymentMethodsLoadStatus {
  initial,
  loading,
  loaded,
  error,
}

@immutable
class PaymentMethodsState {
  const PaymentMethodsState({
    this.status = PaymentMethodsLoadStatus.initial,
    this.payload,
    this.errorMessage,
  });

  final PaymentMethodsLoadStatus status;
  final PaymentMethodsPayload? payload;
  final String? errorMessage;

  bool get isInitial => status == PaymentMethodsLoadStatus.initial;
  bool get isLoading => status == PaymentMethodsLoadStatus.loading;
  bool get isLoaded =>
      status == PaymentMethodsLoadStatus.loaded && payload != null;
  bool get hasError => status == PaymentMethodsLoadStatus.error;

  List<WalletTransferAccount> get walletAccounts =>
      payload?.walletAccounts ?? const [];

  bool get hasActiveWallets => walletAccounts.isNotEmpty;

  bool get isCodAllowed => payload?.isCodAllowed ?? true;

  String? get codDisabledReason => payload?.codDisabledReason;

  bool get isWalletMethodEnabled => payload?.isWalletMethodEnabled ?? false;

  String? get walletDisabledReason => payload?.walletDisabledReason;

  PaymentMethodsState copyWith({
    PaymentMethodsLoadStatus? status,
    PaymentMethodsPayload? Function()? payload,
    String? Function()? errorMessage,
  }) {
    return PaymentMethodsState(
      status: status ?? this.status,
      payload: payload != null ? payload() : this.payload,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

/// متحكم جلب طرق الدفع والمحافظ النشطة مع عزل الجلسة وعدم وجود أي بيانات وهمية
class PaymentMethodsNotifier extends Notifier<PaymentMethodsState> {
  IPaymentMethodsRepository get _repo =>
      ref.read(paymentMethodsRepositoryProvider);

  int _generation = 0;
  CancelToken? _cancelToken;
  bool _disposed = false;

  @override
  PaymentMethodsState build() {
    _disposed = false;

    // عزل الجلسة: تبديل المستخدم أو الخروج يصفر المحافظ وطرق الدفع فوراً
    ref.watch(
      authSessionProvider.select(
        (s) => '${s.isAuthenticated}:${s.isGuest}:${s.customer?.id ?? ''}',
      ),
    );

    ref.onDispose(() {
      _disposed = true;
      _cancelToken?.cancel('PaymentMethodsNotifier disposed');
      _cancelToken = null;
      _generation++;
    });

    return const PaymentMethodsState();
  }

  Future<void> loadPaymentMethods({bool forceRefresh = false}) async {
    final session = ref.read(authSessionProvider);
    if (!session.isAuthenticated || session.isGuest) {
      reset();
      return;
    }

    if (!forceRefresh && (state.isLoaded || state.isLoading)) {
      return;
    }

    final currentGen = ++_generation;
    _cancelToken?.cancel('Superseded payment-methods request: $currentGen');
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      status: PaymentMethodsLoadStatus.loading,
      errorMessage: () => null,
    );

    try {
      final result = await _repo.fetchPaymentMethods(cancelToken: token);
      if (_disposed || token.isCancelled || currentGen != _generation) {
        return;
      }

      state = state.copyWith(
        status: PaymentMethodsLoadStatus.loaded,
        payload: () => result,
        errorMessage: () => null,
      );
    } catch (e) {
      if (_disposed || token.isCancelled || currentGen != _generation) {
        return;
      }

      // في حالة الفشل لا ننشئ محافظ احتياطية وهمية أبداً
      state = state.copyWith(
        status: PaymentMethodsLoadStatus.error,
        payload: () => null,
        errorMessage: () => ApiErrorUtils.toMessage(e),
      );
    }
  }

  void reset() {
    _cancelToken?.cancel('PaymentMethodsNotifier reset');
    _cancelToken = null;
    _generation++;
    state = const PaymentMethodsState();
  }
}

final paymentMethodsProvider =
    NotifierProvider<PaymentMethodsNotifier, PaymentMethodsState>(
  PaymentMethodsNotifier.new,
);
