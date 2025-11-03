import 'package:web3dart/web3dart.dart';

void main() {
  print('Checking web3dart exports...');

  // Try to use classes
  try {
    final client = Web3Client('http://localhost:8545', null as dynamic);
    print('Web3Client: OK');
  } catch (e) {
    print('Web3Client: ${e.runtimeType}');
  }

  try {
    final addr = EthereumAddress.fromHex('0x0000000000000000000000000000000000000000');
    print('EthereumAddress: OK - $addr');
  } catch (e) {
    print('EthereumAddress: ERROR - $e');
  }

  try {
    final amt = EtherAmount.inWei(BigInt.from(1000));
    print('EtherAmount: OK - $amt');
  } catch (e) {
    print('EtherAmount: ERROR - $e');
  }
}
