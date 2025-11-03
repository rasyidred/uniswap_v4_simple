import 'dart:typed_data';
import 'package:uniswap_v4_simple/utils/constants.dart';
import 'package:web3dart/web3dart.dart';
import 'package:http/http.dart' as http;
import 'package:convert/convert.dart';
import 'dart:io';
import 'types/uniswap_types.dart';

class UniswapV4Service {
  late Web3Client _client;
  late Credentials _credentials;
  final String rpcUrl;

  UniswapV4Service({required this.rpcUrl, String? privateKey}) {
    _client = Web3Client(rpcUrl, http.Client());
    _initializeCredentials(privateKey);
  }

  void _initializeCredentials(String? privateKey) {
    final key = privateKey ?? Platform.environment['PRIVATE_KEY'];
    if (key == null) {
      throw Exception('PRIVATE_KEY not provided and environment variable not set');
    }
    _credentials = EthPrivateKey.fromHex(key);
  }

  Future<String> approveWithPermit2({
    required String token,
    required BigInt amount,
    required BigInt deadline,
    required String signature,
  }) async {
    final permit2Address = EthereumAddress.fromHex(Constants.permit2Address);
    final permit2Contract = DeployedContract(
      ContractAbi.fromJson(_permit2Abi, 'Permit2'),
      permit2Address,
    );

    final function = permit2Contract.function('permit');
    final owner = _credentials.address;

    final permitSingle = PermitSingle(
      token: EthereumAddress.fromHex(token),
      amount: amount,
      expiration: deadline,
      nonce: BigInt.zero,
    );

    final signatureHex = signature.startsWith('0x') ? signature.substring(2) : signature;
    final signatureBytes = Uint8List.fromList(hex.decode(signatureHex));

    final transaction = Transaction.callContract(
      contract: permit2Contract,
      function: function,
      parameters: [owner, permitSingle.toAbiList(), signatureBytes],
      gasPrice: EtherAmount.inWei(BigInt.from(20000000000)),
      maxGas: 100000,
    );

    return await _client.sendTransaction(_credentials, transaction, chainId: 1);
  }

  Future<String> swapExactETHForUSDC({
    required BigInt amountIn,
    required BigInt amountOutMin,
    bool skipSimulation = false,
  }) async {
    final universalRouterAddress = EthereumAddress.fromHex(Constants.universalRouterAddress);
    final universalRouterAbi = ContractAbi.fromJson(_universalRouterAbi, 'UniversalRouter');
    final universalRouter = DeployedContract(universalRouterAbi, universalRouterAddress);

    // V4 actions: SWAP -> SETTLE_ALL -> TAKE_ALL
    // Using SETTLE_ALL and TAKE_ALL for simpler encoding (no parameters needed)
    final actions = Uint8List.fromList([
      V4Actions.swapExactInSingle, // 0x06
      V4Actions.settleAll,          // 0x0c
      V4Actions.takeAll,            // 0x0f
    ]);

    final poolKey = PoolKey(
      currency0: Currency.eth,
      currency1: Currency.usdc,
      fee: 3000,
      tickSpacing: 60,
      hooks: EthereumAddress.fromHex('0x0000000000000000000000000000000000000000'),
    );

    print('\n📊 PoolKey:');
    print('  currency0: ${poolKey.currency0.address}');
    print('  currency1: ${poolKey.currency1.address}');
    print('  fee: ${poolKey.fee}');
    print('  tickSpacing: ${poolKey.tickSpacing}');
    print('  hooks: ${poolKey.hooks}');

    // Build parameters for each action
    final params = <Uint8List>[
      _encodeExactInputSingleParams(
        poolKey: poolKey,
        zeroForOne: true,
        amountIn: amountIn,
        amountOutMinimum: amountOutMin,
        hookData: Uint8List(0),
      ),
      _encodeSettleAllParams(poolKey.currency0.address),
      _encodeTakeAllParams(poolKey.currency1.address, amountOutMin),
    ];

    // Encode (bytes actions, bytes[] params) for V4_SWAP inputs[0]
    final v4SwapData = _encodeActionsAndParams(actions, params);

    // Universal Router execute(bytes commands, bytes[] inputs, uint256 deadline)
    final commands = Uint8List.fromList([0x10]); // V4_SWAP
    final inputs = <Uint8List>[v4SwapData];
    final deadline = BigInt.from(DateTime.now().millisecondsSinceEpoch ~/ 1000 + 300);

    final executeFunction = universalRouter.function('execute');

    final transaction = Transaction.callContract(
      contract: universalRouter,
      function: executeFunction,
      parameters: [commands, inputs, deadline],
      gasPrice: EtherAmount.inWei(BigInt.from(20000000000)),
      maxGas: 500000,
      value: EtherAmount.inWei(amountIn),
    );

    print('\n✅ V4 Swap via Universal Router:');
    print('  Contract: ${universalRouter.address}');
    print('  Pool: ETH/USDC (0.3%)');
    print('  Amount: $amountIn wei (${EtherAmount.inWei(amountIn).getValueInUnit(EtherUnit.ether)} ETH)');
    print('  Min Out: $amountOutMin USDC');
    print('  Command: 0x10 (V4_SWAP)');
    print('  Actions: ${actions.map((a) => '0x${a.toRadixString(16).padLeft(2, '0')}').join(', ')}');
    print('  V4SwapData size: ${v4SwapData.length} bytes');
    print('\n📦 Raw function call:');
    print('  Function: execute(bytes,bytes[],uint256)');
    print('  Param[0] commands: 0x${hex.encode(commands)}');
    print('  Param[1] inputs.length: ${inputs.length}');
    print('  Param[2] deadline: $deadline');
    print('  Full calldata (first 200 bytes): 0x${hex.encode(transaction.data!).substring(0, 400)}\n');

    if (!skipSimulation) {
      try {
        await _simulateAndValidateTransaction(transaction);
        print('  ✓ Simulation successful\n');
      } catch (e) {
        print('  ⚠️  Simulation failed: $e\n');
        rethrow;
      }
    }

    return await _client.sendTransaction(_credentials, transaction, chainId: 1);
  }

  Uint8List _encodeExactInputSingleParams({
    required PoolKey poolKey,
    required bool zeroForOne,
    required BigInt amountIn,
    required BigInt amountOutMinimum,
    required Uint8List hookData,
  }) {
    // Encode: ExactInputSingleParams struct
    // When encoding a struct with dynamic type (bytes), all static fields come first,
    // then offset pointer, then the dynamic data

    final buffer = <int>[];

    // Static fields: PoolKey (5 fields), bool, uint128, uint128
    // PoolKey: currency0, currency1, fee (uint24), tickSpacing (int24), hooks
    // Note: All types in ABI are padded to 32 bytes
    buffer.addAll(_encodeAddress(poolKey.currency0.address));
    buffer.addAll(_encodeAddress(poolKey.currency1.address));
    buffer.addAll(_encodeUint256(BigInt.from(poolKey.fee))); // uint24 -> uint256
    buffer.addAll(_encodeInt256(BigInt.from(poolKey.tickSpacing))); // int24 -> int256
    buffer.addAll(_encodeAddress(poolKey.hooks));

    // zeroForOne (bool)
    buffer.addAll(_encodeUint256(zeroForOne ? BigInt.one : BigInt.zero));

    // amountIn (uint128, encoded as uint256)
    buffer.addAll(_encodeUint256(amountIn));

    // amountOutMinimum (uint128, encoded as uint256)
    buffer.addAll(_encodeUint256(amountOutMinimum));

    // Offset to hookData (bytes) - points to after all fixed fields
    // We have 8 fields * 32 bytes = 256 bytes of fixed data
    // Offset pointer is the 9th field, so data starts at 9*32 = 288
    final hookDataOffset = BigInt.from(256); // Offset from struct start
    buffer.addAll(_encodeUint256(hookDataOffset));

    // Dynamic data: hookData (bytes)
    buffer.addAll(_encodeUint256(BigInt.from(hookData.length))); // Length
    if (hookData.isNotEmpty) {
      buffer.addAll(hookData);
      // Pad to 32-byte boundary
      final padding = (32 - (hookData.length % 32)) % 32;
      buffer.addAll(List<int>.filled(padding, 0));
    }

    return Uint8List.fromList(buffer);
  }

  Uint8List _encodeSettleAllParams(EthereumAddress currency) {
    // SETTLE_ALL only takes currency parameter
    // abi.encode(currency, maxAmount)
    final buffer = <int>[];
    buffer.addAll(_encodeAddress(currency));
    buffer.addAll(_encodeUint256(BigInt.parse('115792089237316195423570985008687907853269984665640564039457584007913129639935'))); // uint128 max
    return Uint8List.fromList(buffer);
  }

  Uint8List _encodeTakeAllParams(EthereumAddress currency, BigInt minAmount) {
    // TAKE_ALL: abi.encode(currency, minAmount)
    final buffer = <int>[];
    buffer.addAll(_encodeAddress(currency));
    buffer.addAll(_encodeUint256(minAmount));
    return Uint8List.fromList(buffer);
  }

  Uint8List _encodeActionsAndParams(Uint8List actions, List<Uint8List> params) {
    // Encode as: (bytes actions, bytes[] params)
    // Format: [offset_to_actions, offset_to_params, actions_data, params_data]

    final buffer = <int>[];

    // Offset to actions (after two 32-byte offset pointers)
    final actionsOffset = BigInt.from(64);
    buffer.addAll(_encodeUint256(actionsOffset));

    // Offset to params array (after actions data)
    final actionsLength = 32 + ((actions.length + 31) ~/ 32) * 32; // length + padded data
    final paramsOffset = BigInt.from(64 + actionsLength);
    buffer.addAll(_encodeUint256(paramsOffset));

    // Encode actions as bytes (length + padded data)
    buffer.addAll(_encodeUint256(BigInt.from(actions.length)));
    buffer.addAll(actions);
    // Pad to 32-byte boundary
    final actionsPadding = (32 - (actions.length % 32)) % 32;
    buffer.addAll(List<int>.filled(actionsPadding, 0));

    // Encode params as bytes[] (array length + offsets + data)
    buffer.addAll(_encodeUint256(BigInt.from(params.length))); // Array length

    // Calculate offsets for each param
    var currentOffset = params.length * 32; // After all offset pointers
    final paramOffsets = <int>[];
    for (final param in params) {
      paramOffsets.add(currentOffset);
      currentOffset += 32 + ((param.length + 31) ~/ 32) * 32; // length + padded data
    }

    // Write offsets
    for (final offset in paramOffsets) {
      buffer.addAll(_encodeUint256(BigInt.from(offset)));
    }

    // Write param data
    for (final param in params) {
      buffer.addAll(_encodeUint256(BigInt.from(param.length)));
      buffer.addAll(param);
      final padding = (32 - (param.length % 32)) % 32;
      buffer.addAll(List<int>.filled(padding, 0));
    }

    return Uint8List.fromList(buffer);
  }

  Uint8List _encodeAddress(EthereumAddress address) {
    final addressStr = address.toString();
    final hexStr = addressStr.startsWith('0x') ? addressStr.substring(2) : addressStr;
    final addressBytes = hex.decode(hexStr);
    final padded = List<int>.filled(32, 0);
    padded.setRange(12, 32, addressBytes);
    return Uint8List.fromList(padded);
  }

  Uint8List _encodeInt256(BigInt value) {
    final isNegative = value.isNegative;
    final absValue = value.abs();
    final hexStr = absValue.toRadixString(16).padLeft(64, '0');
    final bytes = <int>[];

    for (int i = 0; i < hexStr.length; i += 2) {
      bytes.add(int.parse(hexStr.substring(i, i + 2), radix: 16));
    }

    if (isNegative) {
      // Two's complement for negative numbers
      for (int i = 0; i < bytes.length; i++) {
        bytes[i] = ~bytes[i] & 0xFF;
      }
      int carry = 1;
      for (int i = bytes.length - 1; i >= 0 && carry > 0; i--) {
        final sum = bytes[i] + carry;
        bytes[i] = sum & 0xFF;
        carry = sum >> 8;
      }
    }

    return Uint8List.fromList(bytes);
  }

  Future<void> _simulateAndValidateTransaction(Transaction transaction) async {
    try {
      // Use raw RPC call to get detailed error data
      final response = await http.post(
        Uri.parse(rpcUrl),
        headers: {'Content-Type': 'application/json'},
        body: '{"jsonrpc":"2.0","method":"eth_call","params":[{"from":"${_credentials.address}","to":"${transaction.to}","data":"0x${hex.encode(transaction.data ?? Uint8List(0))}","value":"0x${transaction.value?.getInWei.toRadixString(16) ?? '0'}"},"latest"],"id":1}',
      );

      final json = response.body;
      if (json.contains('"error"')) {
        print('  Error response: $json\n');

        // Extract error data from JSON response
        final errorMatch = RegExp(r'"data":"(0x[0-9a-fA-F]+)"').firstMatch(json);
        if (errorMatch != null) {
          final errorData = errorMatch.group(1)!;
          final decodedError = _decodeCustomError(errorData);
          throw Exception('$decodedError (raw: $errorData)');
        }

        // Fallback: extract message
        final msgMatch = RegExp(r'"message":"([^"]+)"').firstMatch(json);
        if (msgMatch != null) {
          throw Exception('${msgMatch.group(1)}');
        }

        throw Exception('$json');
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Simulation failed: $e');
    }
  }

  String _decodeCustomError(String errorData) {
    final selector = errorData.length >= 10 ? errorData.substring(0, 10) : errorData;

    final knownErrors = {
      '0x6a12f104': 'InvalidCaller()',
      '0x5274afe7': 'InsufficientOutputAmount()',
      '0xf4844814': 'InvalidPath()',
      '0x025dbdd4': 'TransactionExpired()',
      '0x48fee69c': 'UnauthorizedRebalance()',
      '0xfb8f41b2': 'PoolNotInitialized()',
      '0xff633a38': 'V4TooLittleReceived() - Slippage protection',
      '0x4ddf4a64': 'V4TooMuchRequested()',
      '0x5cda29d7': 'CurrencyNotSettled() - Must settle currency before taking',
      '0x5212cba1': 'V4InvalidAction() - Action not recognized or invalid',
    };

    return knownErrors[selector] ?? 'Unknown error $selector';
  }

  Uint8List _encodeV4SwapData({
    required PoolKey poolKey,
    required SwapParams swapParams,
    required BigInt amountOutMin,
  }) {
    final actions = Uint8List.fromList([
      V4Actions.swapExactInSingle,
      V4Actions.settleAll,
      V4Actions.takeAll,
    ]);

    // Encode poolKey tuple: (currency0, currency1, fee, tickSpacing, hooks)
    final poolKeyEncoded = _encodeTuple([
      poolKey.currency0.address,
      poolKey.currency1.address,
      BigInt.from(poolKey.fee),
      BigInt.from(poolKey.tickSpacing),
      poolKey.hooks,
    ]);

    // Encode swapParams tuple: (zeroForOne, amountSpecified, sqrtPriceLimitX96)
    final swapParamsEncoded = _encodeTuple([
      swapParams.zeroForOne,
      swapParams.amountSpecified,
      swapParams.sqrtPriceLimitX96,
    ]);

    // Encode amountOutMin
    final amountOutMinEncoded = _encodeUint256(amountOutMin);

    // Combine: poolKey + swapParams + amountOutMin
    final swapData = Uint8List.fromList([
      ...poolKeyEncoded,
      ...swapParamsEncoded,
      ...amountOutMinEncoded,
    ]);

    // Encode actions as bytes (dynamic type needs offset + length + data)
    final actionsEncoded = _encodeBytesWithOffset(actions);

    // Encode swapData as bytes (dynamic type needs offset + length + data)
    final swapDataEncoded = _encodeBytesWithOffset(swapData);

    // Combine with offsets for dynamic types
    // Format: [offset_to_actions, offset_to_swapData, actions_data, swapData_data]
    final offset1 = BigInt.from(64); // Offset to actions (after 2 offset pointers)
    final offset2 = BigInt.from(64 + actionsEncoded.length); // Offset to swapData

    return Uint8List.fromList([
      ..._encodeUint256(offset1),
      ..._encodeUint256(offset2),
      ...actionsEncoded,
      ...swapDataEncoded,
    ]);
  }

  Uint8List _encodeBytesWithOffset(Uint8List value) {
    final length = _encodeUint256(BigInt.from(value.length));
    final paddedValue = _padRight(value, ((value.length + 31) ~/ 32) * 32);
    return Uint8List.fromList([...length, ...paddedValue]);
  }

  Uint8List _padRight(Uint8List data, int length) {
    if (data.length >= length) return data;
    final padded = Uint8List(length);
    padded.setRange(0, data.length, data);
    return padded;
  }

  Uint8List _encodeUint256(BigInt value) {
    final hex = value.toRadixString(16).padLeft(64, '0');
    final bytes = <int>[];
    for (int i = 0; i < hex.length; i += 2) {
      bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return Uint8List.fromList(bytes);
  }

  Uint8List _encodeTuple(List<dynamic> values) {
    final encoded = <int>[];
    for (final value in values) {
      if (value is BigInt) {
        encoded.addAll(_encodeUint256(value));
      } else if (value is int) {
        encoded.addAll(_encodeUint256(BigInt.from(value)));
      } else if (value is EthereumAddress) {
        final addressStr = value.toString();
        final hexStr = addressStr.startsWith('0x') ? addressStr.substring(2) : addressStr;
        final addressBytes = hex.decode(hexStr);
        final padded = List<int>.filled(32, 0);
        padded.setRange(12, 32, addressBytes);
        encoded.addAll(padded);
      } else if (value is bool) {
        encoded.addAll(_encodeUint256(value ? BigInt.one : BigInt.zero));
      }
    }
    return Uint8List.fromList(encoded);
  }

  static const String _permit2Abi = '''[
    {
      "inputs": [
        {"name": "owner", "type": "address"},
        {"name": "permitSingle", "type": "tuple", "components": [
          {"name": "details", "type": "tuple", "components": [
            {"name": "token", "type": "address"},
            {"name": "amount", "type": "uint160"},
            {"name": "expiration", "type": "uint48"},
            {"name": "nonce", "type": "uint48"}
          ]},
          {"name": "spender", "type": "address"},
          {"name": "sigDeadline", "type": "uint256"}
        ]},
        {"name": "signature", "type": "bytes"}
      ],
      "name": "permit",
      "outputs": [],
      "stateMutability": "nonpayable",
      "type": "function"
    }
  ]''';

  static const String _universalRouterAbi = '''[
    {
      "inputs": [
        {"name": "commands", "type": "bytes"},
        {"name": "inputs", "type": "bytes[]"},
        {"name": "deadline", "type": "uint256"}
      ],
      "name": "execute",
      "outputs": [],
      "stateMutability": "payable",
      "type": "function"
    }
  ]''';
}

class RouterCommands {
  final Uint8List commandBytes;
  final List<Uint8List> inputs;

  const RouterCommands({required this.commandBytes, required this.inputs});
}
