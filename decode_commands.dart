void main() {
  final commandChain = '0x0b00100604';

  // Remove 0x prefix
  final hex = commandChain.substring(2);

  // Each command is 1 byte (2 hex chars)
  print('Decoding command chain: $commandChain\n');

  for (int i = 0; i < hex.length; i += 2) {
    final byteHex = hex.substring(i, i + 2);
    final byteValue = int.parse(byteHex, radix: 16);

    final command = _decodeCommand(byteValue);
    print('0x$byteHex ($byteValue) - $command');
  }
}

String _decodeCommand(int cmd) {
  const commands = {
    0x00: 'V3_SWAP_EXACT_IN',
    0x01: 'V3_SWAP_EXACT_OUT',
    0x04: 'PERMIT2_PERMIT',
    0x05: 'PERMIT2_TRANSFER_FROM',
    0x06: 'SWEEP',
    0x07: 'TRANSFER',
    0x08: 'PAY_PORTION',
    0x09: 'V2_SWAP_EXACT_IN',
    0x0a: 'V2_SWAP_EXACT_OUT',
    0x0b: 'PERMIT2_PERMIT_BATCH',
    0x0c: 'BALANCE_CHECK_ERC20',
    0x10: 'V4_SWAP',
  };

  return commands[cmd] ?? 'UNKNOWN';
}
