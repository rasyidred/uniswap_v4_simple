import 'dart:convert';
import 'package:crypto/crypto.dart';

void main() {
  // Common Uniswap V4 / Universal Router errors
  final errors = [
    'InvalidCaller()',
    'ContractLocked()',
    'ExecutionFailed()',
    'InvalidCommandType(uint256)',
    'InvalidPath()',
    'TransactionDeadlinePassed()',
    'LengthMismatch()',
  ];

  print('Error selector for 0x6a12f104:');
  for (final error in errors) {
    final hash = sha256.convert(utf8.encode(error));
    final selector = '0x${hash.toString().substring(0, 8)}';
    print('  $error -> $selector');
    if (selector == '0x6a12f104') {
      print('  ^^^ MATCH!');
    }
  }
}
