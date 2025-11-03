import 'package:uniswap_v4_simple/uniswap_v4_simple.dart';
import 'package:test/test.dart';
import 'package:dotenv/dotenv.dart';

void main() {
  test('swap ETH for USDC', () async {
    final env = DotEnv()..load();

    final rpcUrl = env['RPC_URL'] ?? 'http://localhost:8545';
    final service = UniswapV4Service(rpcUrl: rpcUrl, privateKey: env['PRIVATE_KEY']!);

    final amountIn = BigInt.from(1000000000000000); // 0.001 ETH
    final amountOutMin = BigInt.from(1); // Minimum 0.000001 USDC (for testing)

    final txHash = await service.swapExactETHForUSDC(
      amountIn: amountIn,
      amountOutMin: amountOutMin,
      skipSimulation: true, // Skip simulation, send transaction to see actual revert
    );

    print('\n✅ Transaction sent: $txHash\n');

    expect(txHash, isNotEmpty);
    expect(txHash.startsWith('0x'), isTrue);
    expect(txHash.length, equals(66));
  });
}
