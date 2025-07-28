import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:pointycastle/export.dart';

class EncryptionServer {
  late AsymmetricKeyPair keyPair;
  late String publicKeyPem;
  late String privateKeyPem;

  // Генерація RSA ключів
  void generateKey() {
    final keyGen = RSAKeyGenerator();
    final secureRandom = FortunaRandom();
    
    // Ініціалізація генератора випадкових чисел
    final seedSource = Random.secure();
    final seeds = <int>[];
    for (int i = 0; i < 32; i++) {
      seeds.add(seedSource.nextInt(256));
    }
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));

    final params = RSAKeyGeneratorParameters(BigInt.parse('65537'), 4096, 64);
    final rngParams = ParametersWithRandom(params, secureRandom);
    keyGen.init(rngParams);

    keyPair = keyGen.generateKeyPair();
    
    // Простий PEM формат для збереження ключів
    final publicKey = keyPair.publicKey as RSAPublicKey;
    final privateKey = keyPair.privateKey as RSAPrivateKey;
    
    publicKeyPem = _encodePublicKeyToPem(publicKey);
    privateKeyPem = _encodePrivateKeyToPem(privateKey);

    // Збереження ключів у файли
    File('private_key.pem').writeAsStringSync(privateKeyPem);
    File('public_key.pem').writeAsStringSync(publicKeyPem);
    
    print('RSA ключі згенеровано та збережено');
  }

  // Шифрування повідомлення
  Map<String, String> encryptionMsg(String publicRsaKey, String message) {
    // Генерація AES ключа
    final random = Random.secure();
    final aesKey = Uint8List(32);
    for (int i = 0; i < 32; i++) {
      aesKey[i] = random.nextInt(256);
    }

    // Генерація nonce
    final nonce = Uint8List(12);
    for (int i = 0; i < 12; i++) {
      nonce[i] = random.nextInt(256);
    }

    // AES-GCM шифрування
    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(KeyParameter(aesKey), 128, nonce, Uint8List(0));
    cipher.init(true, params);

    final messageBytes = utf8.encode(message);
    final encryptedBytes = cipher.process(messageBytes);
    
    // Розділення зашифрованих даних та auth tag
    final encryptedData = encryptedBytes.sublist(0, encryptedBytes.length - 16);
    final authTag = encryptedBytes.sublist(encryptedBytes.length - 16);

    // RSA шифрування AES ключa
    final publicKey = _parsePublicKeyFromPem(publicRsaKey);
    final rsaCipher = OAEPEncoding(RSAEngine());
    rsaCipher.init(true, PublicKeyParameter<RSAPublicKey>(publicKey));
    
    final encryptedKey = rsaCipher.process(aesKey);

    final data = '${base64.encode(nonce)}.${base64.encode(authTag)}.${base64.encode(encryptedData)}';
    
    print('Повідомлення зашифровано');
    return {
      'key': base64.encode(encryptedKey),
      'data': data,
    };
  }

  // Розшифрування повідомлення
  String decryptionServer(Map<String, String> encryptedData) {
    final privateKey = File('private_key.pem').readAsStringSync();
    final parsedPrivateKey = _parsePrivateKeyFromPem(privateKey);

    // RSA розшифрування AES ключa
    final rsaCipher = OAEPEncoding(RSAEngine());
    rsaCipher.init(false, PrivateKeyParameter<RSAPrivateKey>(parsedPrivateKey));
    
    final encryptedKeyBytes = base64.decode(encryptedData['key']!);
    final aesKey = rsaCipher.process(encryptedKeyBytes);

    // Парсинг зашифрованих даних
    final parts = encryptedData['data']!.split('.');
    if (parts.length != 3) {
      throw Exception('Неправильний формат зашифрованих даних');
    }

    final nonce = base64.decode(parts[0]);
    final authTag = base64.decode(parts[1]);
    final encryptedMessage = base64.decode(parts[2]);

    // AES-GCM розшифрування
    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(KeyParameter(aesKey), 128, nonce, Uint8List(0));
    cipher.init(false, params);

    final encryptedWithTag = Uint8List.fromList([...encryptedMessage, ...authTag]);
    final decryptedBytes = cipher.process(encryptedWithTag);
    
    print('Повідомлення розшифровано');
    return utf8.decode(decryptedBytes);
  }

  // Спрощений PEM енкодинг для публічного ключа
  String _encodePublicKeyToPem(RSAPublicKey publicKey) {
    final modulusBytes = _bigIntToBytes(publicKey.modulus!);
    final exponentBytes = _bigIntToBytes(publicKey.exponent!);
    
    // Простий формат: modulus_length:modulus:exponent_length:exponent
    final data = '${modulusBytes.length}:${base64.encode(modulusBytes)}:${exponentBytes.length}:${base64.encode(exponentBytes)}';
    return '-----BEGIN PUBLIC KEY-----\n${base64.encode(utf8.encode(data))}\n-----END PUBLIC KEY-----';
  }

  // Спрощений PEM енкодинг для приватного ключа
  String _encodePrivateKeyToPem(RSAPrivateKey privateKey) {
    final modulusBytes = _bigIntToBytes(privateKey.modulus!);
    final exponentBytes = _bigIntToBytes(privateKey.exponent!);
    final privateExponentBytes = _bigIntToBytes(privateKey.privateExponent!);
    final pBytes = _bigIntToBytes(privateKey.p!);
    final qBytes = _bigIntToBytes(privateKey.q!);
    
    final data = '${modulusBytes.length}:${base64.encode(modulusBytes)}:'
                '${exponentBytes.length}:${base64.encode(exponentBytes)}:'
                '${privateExponentBytes.length}:${base64.encode(privateExponentBytes)}:'
                '${pBytes.length}:${base64.encode(pBytes)}:'
                '${qBytes.length}:${base64.encode(qBytes)}';
    
    return '-----BEGIN PRIVATE KEY-----\n${base64.encode(utf8.encode(data))}\n-----END PRIVATE KEY-----';
  }

  // Конвертація BigInt в байти
  Uint8List _bigIntToBytes(BigInt bigInt) {
    var bytes = <int>[];
    while (bigInt > BigInt.zero) {
      bytes.insert(0, (bigInt & BigInt.from(0xff)).toInt());
      bigInt = bigInt >> 8;
    }
    return Uint8List.fromList(bytes);
  }

  // Конвертація байтів у BigInt
  BigInt _bytesToBigInt(Uint8List bytes) {
    BigInt result = BigInt.zero;
    for (int byte in bytes) {
      result = (result << 8) + BigInt.from(byte);
    }
    return result;
  }

  // Парсинг публічного ключа з PEM
  RSAPublicKey _parsePublicKeyFromPem(String pem) {
    final keyData = pem
        .replaceAll('-----BEGIN PUBLIC KEY-----', '')
        .replaceAll('-----END PUBLIC KEY-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '');

    final decodedData = utf8.decode(base64.decode(keyData));
    final parts = decodedData.split(':');
    
    if (parts.length != 4) {
      throw Exception('Неправильний формат публічного ключа');
    }

    final modulusLength = int.parse(parts[0]);
    final modulusBytes = base64.decode(parts[1]);
    final exponentLength = int.parse(parts[2]);
    final exponentBytes = base64.decode(parts[3]);

    final modulus = _bytesToBigInt(modulusBytes);
    final exponent = _bytesToBigInt(exponentBytes);

    return RSAPublicKey(modulus, exponent);
  }

  // Парсинг приватного ключа з PEM
  RSAPrivateKey _parsePrivateKeyFromPem(String pem) {
    final keyData = pem
        .replaceAll('-----BEGIN PRIVATE KEY-----', '')
        .replaceAll('-----END PRIVATE KEY-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '');

    final decodedData = utf8.decode(base64.decode(keyData));
    final parts = decodedData.split(':');
    
    if (parts.length != 10) {
      throw Exception('Неправильний формат приватного ключа');
    }

    final modulus = _bytesToBigInt(base64.decode(parts[1]));
    final exponent = _bytesToBigInt(base64.decode(parts[3]));
    final privateExponent = _bytesToBigInt(base64.decode(parts[5]));
    final p = _bytesToBigInt(base64.decode(parts[7]));
    final q = _bytesToBigInt(base64.decode(parts[9]));

    return RSAPrivateKey(modulus, privateExponent, p, q);
  }

  // HTTP сервер
  Future<void> startServer() async {
    final app = Router();

    // Endpoint для генерації ключів
    app.post('/generate-key', (Request request) async {
      try {
        generateKey();
        return Response.ok(
          json.encode({'message': 'Ключі згенеровано успішно'}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.internalServerError(
          body: json.encode({'error': 'Помилка генерації ключів: $e'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    // Endpoint для отримання публічного ключa
    app.get('/public-key', (Request request) async {
      try {
        final publicKey = File('public_key.pem').readAsStringSync();
        return Response.ok(
          json.encode({'publicKey': publicKey}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.notFound(
          json.encode({'error': 'Публічний ключ не знайдено'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    // Endpoint для шифрування
    app.post('/encrypt', (Request request) async {
      try {
        final body = await request.readAsString();
        final data = json.decode(body);
        
        final publicKey = data['publicKey'] as String;
        final message = data['message'] as String;
        
        final result = encryptionMsg(publicKey, message);
        
        return Response.ok(
          json.encode(result),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.badRequest(
          body: json.encode({'error': 'Помилка шифрування: $e'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    // Endpoint для розшифрування
    app.post('/decrypt', (Request request) async {
      try {
        final body = await request.readAsString();
        final data = json.decode(body);
        
        final encryptedData = {
          'key': data['key'] as String,
          'data': data['data'] as String,
        };
        
        final result = decryptionServer(encryptedData);
        
        return Response.ok(
          json.encode({'message': result}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.badRequest(
          body: json.encode({'error': 'Помилка розшифрування: $e'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    // Додавання CORS заголовків
    final handler = Pipeline()
        .addMiddleware((handler) {
          return (request) async {
            final response = await handler(request);
            return response.change(headers: {
              ...response.headers,
              'Access-Control-Allow-Origin': '*',
              'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
              'Access-Control-Allow-Headers': 'Content-Type, Authorization',
            });
          };
        })
        .addMiddleware(logRequests())
        .addHandler(app);

    final server = await serve(handler, 'localhost', 8080);
    print('Сервер запущено на http://localhost:8080');
  }
}

void main() async {
  final encryptionServer = EncryptionServer();
  await encryptionServer.startServer();
}