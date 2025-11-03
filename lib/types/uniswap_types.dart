import 'package:web3dart/web3dart.dart';

class Currency {
  final EthereumAddress address;
  final int decimals;
  final String symbol;

  const Currency({required this.address, required this.decimals, required this.symbol});

  static final eth = Currency(
    address: EthereumAddress.fromHex('0x0000000000000000000000000000000000000000'),
    decimals: 18,
    symbol: 'ETH',
  );

  static final usdc = Currency(
    address: EthereumAddress.fromHex('0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48'),
    decimals: 6,
    symbol: 'USDC',
  );
}

class PoolKey {
  final Currency currency0;
  final Currency currency1;
  final int fee;
  final int tickSpacing;
  final EthereumAddress hooks;

  const PoolKey({
    required this.currency0,
    required this.currency1,
    required this.fee,
    required this.tickSpacing,
    required this.hooks,
  });

  List<dynamic> toAbiList() {
    return [
      currency0.address,
      currency1.address,
      BigInt.from(fee),
      BigInt.from(tickSpacing),
      hooks,
    ];
  }
}

class SwapParams {
  final bool zeroForOne;
  final BigInt amountSpecified;
  final BigInt sqrtPriceLimitX96;

  const SwapParams({
    required this.zeroForOne,
    required this.amountSpecified,
    required this.sqrtPriceLimitX96,
  });

  List<dynamic> toAbiList() {
    return [zeroForOne, amountSpecified, sqrtPriceLimitX96];
  }
}

class PermitSingle {
  final EthereumAddress token;
  final BigInt amount;
  final BigInt expiration;
  final BigInt nonce;

  const PermitSingle({
    required this.token,
    required this.amount,
    required this.expiration,
    required this.nonce,
  });

  List<dynamic> toAbiList() {
    return [token, amount, expiration, nonce];
  }
}

class UniversalRouterCommands {
  static const int v4Swap = 0x10;
  static const int v4InitializePool = 0x13;
  static const int v4PositionManagerCall = 0x14;
  static const int permit2Permit = 0x0a;
  static const int sweep = 0x09;
}

class V4Actions {
  // Liquidity actions
  static const int increaseLiquidity = 0x00;
  static const int decreaseLiquidity = 0x01;
  static const int mintPosition = 0x02;
  static const int burnPosition = 0x03;

  // Swap actions
  static const int swapExactInSingle = 0x06;
  static const int swapExactIn = 0x07;
  static const int swapExactOutSingle = 0x08;
  static const int swapExactOut = 0x09;

  // Settlement and taking actions
  static const int donate = 0x0a;
  static const int settle = 0x0b;
  static const int settleAll = 0x0c;
  static const int settlePair = 0x0d;
  static const int take = 0x0e;
  static const int takeAll = 0x0f;
  static const int takePortion = 0x10;
  static const int takePair = 0x11;
  static const int closeCurrency = 0x12;
  static const int clearOrTake = 0x13;
  static const int sweep = 0x14;
}
