import 'package:flutter/services.dart';

const connectionChannel = MethodChannel('lumina/connection');

Future<String?> readConnectionUrl() =>
    connectionChannel.invokeMethod<String>('read');

Future<void> writeConnectionUrl(String value) =>
    connectionChannel.invokeMethod<void>('write', {'url': value});
