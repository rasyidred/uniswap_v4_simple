import 'package:web3dart/web3dart.dart';

void main() {
  final addr = EthereumAddress.fromHex('0x0000000000000000000000000000000000000000');
  print('Type: ${addr.runtimeType}');
  print('String: ${addr.toString()}');

  // Try different properties
  try {
    print('Has hex: ${addr.toString().contains('0x')}');
  } catch (e) {
    print('Error: $e');
  }
}
