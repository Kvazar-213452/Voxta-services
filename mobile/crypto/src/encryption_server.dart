import 'dart:io';
import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:pointycastle/export.dart';
import 'encryption_service.dart';

class EncryptionServer {
  late AsymmetricKeyPair keyPair;
  late String publicKeyPem;
  late String privateKeyPem;

  void generateKey() {
    keyPair = EncryptionService.generateRSAKeyPair();
    EncryptionService.saveKeyPair(keyPair);
  }

  Map<String, String> encryptionMsg(String publicRsaKey, String message) {
    return EncryptionService.encryptMessage(publicRsaKey, message);
  }

  String decryptionServer(Map<String, String> encryptedData) {
    return EncryptionService.decryptMessage(encryptedData);
  }

  Future<void> startServer() async {
    final app = Router();

    app.get('/public_key_mobile', (Request request) async {
      try {
        final publicKey = File('public_key.pem').readAsStringSync();
        return Response.ok(
          json.encode({'key': publicKey}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.notFound(
          json.encode({'error': 'Публічний ключ не знайдено'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    app.post('/encryption', (Request request) async {
      try {
        final body = await request.readAsString();
        final data = json.decode(body);
        
        final publicKey = data['key'] as String;
        final message = data['data'] as String;
        
        final result = encryptionMsg(publicKey, message);
        
        return Response.ok(
          json.encode({'code': 1, 'message' : result}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.badRequest(
          body: json.encode({'error': 'Помилка шифрування: $e'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

    app.post('/decrypt', (Request request) async {
      try {
        final body = await request.readAsString();
        final data = json.decode(body);

        final encryptedData = {
          'key': data['data']['key'] as String,
          'data': data['data']['data'] as String,
        };
        
        final result = decryptionServer(encryptedData);
        
        return Response.ok(
          json.encode({'code': 1, 'message': result}),
          headers: {'Content-Type': 'application/json'},
        );
      } catch (e) {
        return Response.badRequest(
          body: json.encode({'error': 'Помилка розшифрування: $e'}),
          headers: {'Content-Type': 'application/json'},
        );
      }
    });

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

    final server = await serve(handler, 'localhost', 4002);
    print('Сервер запущено на http://localhost:4002');
  }
}