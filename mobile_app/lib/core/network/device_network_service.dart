// ==============================================================================
// SAFIPAY DEVICE & IP GEOLOCATION INTELLIGENCE SERVICE
// File: lib/core/network/device_network_service.dart
// Detects real public IP, Country (ISO2 + Name), City, ISP, Device Model & OS.
// ==============================================================================

import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../shared/models/country_data.dart';

class DeviceNetworkInfo {
  final String ipAddress;
  final String countryCode;
  final String countryName;
  final String city;
  final String region;
  final String isp;
  final String deviceName;
  final String deviceModel;
  final String deviceBrand;
  final String osVersion;
  final String deviceId;
  final bool isDetectedFromNetwork;

  const DeviceNetworkInfo({
    this.ipAddress = 'Unknown',
    this.countryCode = 'AF',
    this.countryName = 'Afghanistan',
    this.city = '',
    this.region = '',
    this.isp = '',
    this.deviceName = 'SafiPay Mobile',
    this.deviceModel = 'Mobile Device',
    this.deviceBrand = '',
    this.osVersion = '',
    this.deviceId = '',
    this.isDetectedFromNetwork = false,
  });

  String get displayDevice {
    if (deviceModel.isNotEmpty && osVersion.isNotEmpty) {
      return '$deviceModel • $osVersion';
    }
    if (deviceName.isNotEmpty && osVersion.isNotEmpty) {
      return '$deviceName • $osVersion';
    }
    return deviceName;
  }

  String get locationSummary {
    if (city.isNotEmpty && countryName.isNotEmpty) {
      return '$city, $countryName';
    }
    return countryName;
  }

  Map<String, dynamic> toMetadataJson() => {
        'ip_address': ipAddress,
        'country_code': countryCode,
        'country_name': countryName,
        'city': city,
        'region': region,
        'isp': isp,
        'device_name': deviceName,
        'device_model': deviceModel,
        'device_brand': deviceBrand,
        'os_version': osVersion,
        'device_id': deviceId,
      };
}

class DeviceNetworkService {
  DeviceNetworkService._internal();
  static final DeviceNetworkService _instance = DeviceNetworkService._internal();
  factory DeviceNetworkService() => _instance;

  DeviceNetworkInfo? _cached;

  Future<DeviceNetworkInfo> detect({bool forceRefresh = false}) async {
    if (!forceRefresh && _cached != null && _cached!.isDetectedFromNetwork) {
      return _cached!;
    }

    final hw = await _detectDeviceHardware();
    final geo = await _detectIpGeolocation();

    final info = DeviceNetworkInfo(
      ipAddress: geo['ip'] ?? 'Unknown',
      countryCode: geo['country_code'] ?? 'AF',
      countryName: geo['country_name'] ??
          WorldCountries.byIso2(geo['country_code'] ?? 'AF').name,
      city: geo['city'] ?? '',
      region: geo['region'] ?? '',
      isp: geo['isp'] ?? '',
      deviceName: hw['device_name'] ?? 'SafiPay Mobile',
      deviceModel: hw['device_model'] ?? 'Mobile Device',
      deviceBrand: hw['device_brand'] ?? '',
      osVersion: hw['os_version'] ?? '',
      deviceId: hw['device_id'] ?? '',
      isDetectedFromNetwork: geo['detected'] == 'true',
    );
    _cached = info;
    return info;
  }

  Future<Map<String, String>> _detectDeviceHardware() async {
    final fallbackOs = kIsWeb
        ? 'Web Browser'
        : '${Platform.operatingSystem.toUpperCase()} ${Platform.operatingSystemVersion.split(' ').first}';

    try {
      final plugin = DeviceInfoPlugin();
      if (!kIsWeb && Platform.isAndroid) {
        final android = await plugin.androidInfo;
        final brand = _capitalize(android.brand);
        final model = android.model;
        final label = model.toLowerCase().startsWith(brand.toLowerCase())
            ? model
            : '$brand $model'.trim();
        return {
          'device_name': android.device,
          'device_model': label.isNotEmpty ? label : 'Android Device',
          'device_brand': brand,
          'os_version': 'Android ${android.version.release}',
          'device_id': android.id,
        };
      }

      if (!kIsWeb && Platform.isIOS) {
        final ios = await plugin.iosInfo;
        final machine = ios.utsname.machine;
        final modelLabel = _friendlyAppleModel(machine, ios.model);
        return {
          'device_name': ios.name,
          'device_model': modelLabel,
          'device_brand': 'Apple',
          'os_version': '${ios.systemName} ${ios.systemVersion}',
          'device_id': ios.identifierForVendor ?? ios.name,
        };
      }

      if (!kIsWeb && Platform.isMacOS) {
        final mac = await plugin.macOsInfo;
        return {
          'device_name': mac.computerName,
          'device_model': mac.model,
          'device_brand': 'Apple',
          'os_version': 'macOS ${mac.majorVersion}.${mac.minorVersion}',
          'device_id': mac.systemGUID ?? mac.computerName,
        };
      }
    } catch (_) {
      // Fallback safely when running in unit tests or unsupported targets
    }

    return {
      'device_name': 'SafiPay App',
      'device_model': 'Mobile Device',
      'device_brand': '',
      'os_version': fallbackOs,
      'device_id': '',
    };
  }

  Future<Map<String, String>> _detectIpGeolocation() async {
    // Provider 1: ipwho.is (HTTPS, reliable country_code + city + ISP)
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['success'] != false && data['country_code'] != null) {
          final iso = data['country_code'].toString().toUpperCase();
          final conn = data['connection'] as Map<String, dynamic>?;
          return {
            'ip': data['ip']?.toString() ?? 'Unknown',
            'country_code': iso,
            'country_name': data['country']?.toString() ??
                WorldCountries.byIso2(iso).name,
            'city': data['city']?.toString() ?? '',
            'region': data['region']?.toString() ?? '',
            'isp': conn?['isp']?.toString() ?? '',
            'detected': 'true',
          };
        }
      }
    } catch (_) {}

    // Provider 2: ipapi.co (HTTPS fallback)
    try {
      final res = await http
          .get(Uri.parse('https://ipapi.co/json/'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['country_code'] != null && data['error'] != true) {
          final iso = data['country_code'].toString().toUpperCase();
          return {
            'ip': data['ip']?.toString() ?? 'Unknown',
            'country_code': iso,
            'country_name': data['country_name']?.toString() ??
                WorldCountries.byIso2(iso).name,
            'city': data['city']?.toString() ?? '',
            'region': data['region']?.toString() ?? '',
            'isp': data['org']?.toString() ?? '',
            'detected': 'true',
          };
        }
      }
    } catch (_) {}

    return {'detected': 'false'};
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  String _friendlyAppleModel(String machine, String fallbackModel) {
    const known = <String, String>{
      'iPhone14,2': 'iPhone 13 Pro',
      'iPhone14,3': 'iPhone 13 Pro Max',
      'iPhone14,5': 'iPhone 13',
      'iPhone14,7': 'iPhone 14',
      'iPhone14,8': 'iPhone 14 Plus',
      'iPhone15,2': 'iPhone 14 Pro',
      'iPhone15,3': 'iPhone 14 Pro Max',
      'iPhone15,4': 'iPhone 15',
      'iPhone15,5': 'iPhone 15 Plus',
      'iPhone16,1': 'iPhone 15 Pro',
      'iPhone16,2': 'iPhone 15 Pro Max',
      'iPhone17,1': 'iPhone 16 Pro',
      'iPhone17,2': 'iPhone 16 Pro Max',
      'iPhone17,3': 'iPhone 16',
      'iPhone17,4': 'iPhone 16 Plus',
    };
    return known[machine] ??
        (machine.isNotEmpty && !machine.contains('x86') && !machine.contains('arm64')
            ? '$fallbackModel ($machine)'
            : fallbackModel);
  }
}
