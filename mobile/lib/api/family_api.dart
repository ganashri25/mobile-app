import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_api.dart';
import '../models/family_member.dart';

class FamilyApi {
  FamilyApi({http.Client? client}) : _client = client ?? http.Client();

  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  final http.Client _client;

  void dispose() => _client.close();

  Future<List<FamilySummary>> getFamilies(String token) async {
    final uri = Uri.parse('$_baseUrl/api/families');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    final decoded = _decodeList(response, resource: 'families');
    return decoded
        .map(
          (item) => FamilySummary(
            id: (item['id'] as num).toInt(),
            name: item['name'] as String,
          ),
        )
        .toList(growable: false);
  }

  Future<FamilySummary> getFamily(int familyId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return FamilySummary(
      id: (decoded['id'] as num).toInt(),
      name: decoded['name'] as String,
    );
  }

  Future<FamilySummary> createFamily(String token, String name) async {
    final uri = Uri.parse('$_baseUrl/api/families');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'name': name}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw _apiError(response);
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return FamilySummary(
      id: (decoded['id'] as num).toInt(),
      name: decoded['name'] as String,
    );
  }

  Future<FamilyMember> addMember(
    int familyId,
    String token, {
    required String name,
    required String relationship,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/members');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'name': name, 'relationship': relationship}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw _apiError(response);
    }
    return FamilyMember.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<List<FamilyMember>> getMembers(int familyId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/members');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }

    final decoded = _decodeList(response, resource: 'members');
    return decoded
        .map((item) => FamilyMember.fromJson(item))
        .toList(growable: false);
  }

  Future<List<BrandSummary>> getBrands(String token) async {
    final uri = Uri.parse('$_baseUrl/api/brands');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'brands')
        .map(BrandSummary.fromJson)
        .toList(growable: false);
  }

  Future<List<SizeSummary>> getBrandSizes(int brandId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/brands/$brandId/sizes');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'sizes')
        .map(SizeSummary.fromJson)
        .toList(growable: false);
  }

  Future<List<PurchaseSummary>> getPurchases(
    int familyId,
    String token,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/purchases');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'purchases')
        .map(PurchaseSummary.fromJson)
        .toList(growable: false);
  }

  List<Map<String, dynamic>> _decodeList(
    http.Response response, {
    String resource = 'members',
  }) {
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List<dynamic>) {
      throw FormatException('The API returned an unexpected $resource response.');
    }
    if (decoded.any((item) => item is! Map<String, dynamic>)) {
      throw FormatException('The API returned an unexpected $resource response.');
    }
    return decoded.cast<Map<String, dynamic>>();
  }

  Exception _apiError(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        return AuthApiException(
          decoded['message'] as String,
          statusCode: response.statusCode,
        );
      }
    } on FormatException {
      // Fall through to the generic HTTP status.
    }
    return AuthApiException(
      'The API returned HTTP ${response.statusCode}.',
      statusCode: response.statusCode,
    );
  }
}

class FamilySummary {
  const FamilySummary({required this.id, required this.name});

  final int id;
  final String name;
}

class BrandSummary {
  const BrandSummary({
    required this.id,
    required this.name,
    required this.websiteUrl,
  });

  final int id;
  final String name;
  final String? websiteUrl;

  factory BrandSummary.fromJson(Map<String, dynamic> json) => BrandSummary(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        websiteUrl: json['websiteUrl'] as String?,
      );
}

class SizeSummary {
  const SizeSummary({
    required this.id,
    required this.brandId,
    required this.category,
    required this.sizeSystem,
    required this.label,
    required this.sortOrder,
  });

  final int id;
  final int brandId;
  final String category;
  final String sizeSystem;
  final String label;
  final int sortOrder;

  factory SizeSummary.fromJson(Map<String, dynamic> json) => SizeSummary(
        id: (json['id'] as num).toInt(),
        brandId: (json['brandId'] as num).toInt(),
        category: json['category'] as String,
        sizeSystem: json['sizeSystem'] as String,
        label: json['label'] as String,
        sortOrder: (json['sortOrder'] as num).toInt(),
      );
}

class PurchaseSummary {
  const PurchaseSummary({
    required this.id,
    required this.familyMemberId,
    required this.sizeId,
    required this.productName,
    required this.purchasedOn,
    required this.price,
    required this.currencyCode,
  });

  final int id;
  final int familyMemberId;
  final int sizeId;
  final String productName;
  final String purchasedOn;
  final double? price;
  final String currencyCode;

  factory PurchaseSummary.fromJson(Map<String, dynamic> json) =>
      PurchaseSummary(
        id: (json['id'] as num).toInt(),
        familyMemberId: (json['familyMemberId'] as num).toInt(),
        sizeId: (json['sizeId'] as num).toInt(),
        productName: json['productName'] as String,
        purchasedOn: json['purchasedOn'] as String,
        price: (json['price'] as num?)?.toDouble(),
        currencyCode: json['currencyCode'] as String,
      );
}
