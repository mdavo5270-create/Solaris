import '../../../../core/database/database_constants.dart';
import '../catalog/stock_definition.dart';
import '../contracts/stocks_api.dart';
import '../contracts/stocks_repository.dart';
import '../rules/execution/fill_calculator.dart';

class OrderService {
  OrderService(this.repository);

  final StocksRepository repository;
  final FillCalculator _fillCalculator = const FillCalculator();

  Future<OrderResult> buy(StockDefinition stock, int quantity) async {
    if (quantity <= 0) return OrderResult.invalidQuantity;
    final mid = await repository.getPriceMinor(stock.ticker);
    final fill = _fillCalculator.buy(
      stock: stock,
      midMinor: mid,
      quantity: quantity,
    );
    final cash = await repository.getCashMinor(DatabaseConstants.accountStocks);
    if (fill.totalMinor > cash) return OrderResult.insufficientFunds;
    final debited =
        await repository.debitAccount(DatabaseConstants.accountStocks, fill.totalMinor);
    if (!debited) return OrderResult.insufficientFunds;
    final previous = await repository.getPosition(stock.ticker);
    final previousQuantity = previous?.quantity ?? 0;
    final previousAverage = previous?.averageCostMinor ?? 0;
    final totalQuantity = previousQuantity + quantity;
    final average = totalQuantity == 0
        ? 0
        : ((previousAverage * previousQuantity) + (fill.unitMinor * quantity)) ~/ totalQuantity;
    await repository.savePosition(StockPosition(
      stock: stock,
      quantity: totalQuantity,
      averageCostMinor: average,
    ));
    await repository.appendLedger(
      ticker: stock.ticker,
      quantity: quantity,
      priceMinor: fill.unitMinor,
      feesMinor: fill.feesMinor,
      side: OrderSide.buy,
    );
    return OrderResult.filled;
  }

  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
  ) async {
    if (amountMinor <= 0) return OrderResult.invalidQuantity;
    final mid = await repository.getPriceMinor(stock.ticker);
    var quantity = amountMinor ~/ (mid + 100);
    while (quantity > 0) {
      final fill = _fillCalculator.buy(
        stock: stock,
        midMinor: mid,
        quantity: quantity,
      );
      if (fill.totalMinor <= amountMinor) {
        return buy(stock, quantity);
      }
      quantity--;
    }
    return OrderResult.insufficientFunds;
  }

  Future<OrderResult> sell(StockDefinition stock, int quantity) async {
    if (quantity <= 0) return OrderResult.invalidQuantity;
    final position = await repository.getPosition(stock.ticker);
    if (position == null || position.quantity < quantity) {
      return OrderResult.insufficientShares;
    }
    final mid = await repository.getPriceMinor(stock.ticker);
    final fill = _fillCalculator.sell(
      stock: stock,
      midMinor: mid,
      quantity: quantity,
    );
    final credit =
        fill.grossMinor > fill.feesMinor ? fill.grossMinor - fill.feesMinor : 0;
    await repository.creditAccount(DatabaseConstants.accountStocks, credit);
    final remaining = position.quantity - quantity;
    await repository.savePosition(StockPosition(
      stock: stock,
      quantity: remaining,
      averageCostMinor: remaining == 0 ? 0 : position.averageCostMinor,
    ));
    await repository.appendLedger(
      ticker: stock.ticker,
      quantity: quantity,
      priceMinor: fill.unitMinor,
      feesMinor: fill.feesMinor,
      side: OrderSide.sell,
    );
    return OrderResult.filled;
  }

  Future<OrderResult> sellAll(StockDefinition stock) async {
    final position = await repository.getPosition(stock.ticker);
    if (position == null || position.quantity <= 0) {
      return OrderResult.insufficientShares;
    }
    return sell(stock, position.quantity);
  }
}
