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

  Future<List<FamilyMember>> getMembers(
    int familyId,
    String token, {
    String? query,
    String? relationship,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (relationship != null && relationship.trim().isNotEmpty) {
      params['relationship'] = relationship.trim();
    }
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/members').replace(
      queryParameters: params.isEmpty ? null : params,
    );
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

  Future<FamilyMember> getMember(
    int familyId,
    int memberId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId',
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return FamilyMember.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<FamilyMember> updateMember(
    int familyId,
    int memberId,
    String token, {
    required String name,
    required String relationship,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId',
    );
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'name': name, 'relationship': relationship}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return FamilyMember.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteMember(
    int familyId,
    int memberId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId',
    );
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _apiError(response);
    }
  }

  Future<List<MeasurementSummary>> getMeasurements(
    int familyId,
    int memberId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/measurements',
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'measurements')
        .map(MeasurementSummary.fromJson)
        .toList(growable: false);
  }

  Future<MeasurementSummary> addMeasurement(
    int familyId,
    int memberId,
    String token, {
    required String measurementType,
    required double value,
    required String unit,
    required DateTime measuredAt,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/measurements',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'measurementType': measurementType,
            'value': value,
            'unit': unit,
            'measuredAt': measuredAt.toUtc().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw _apiError(response);
    }
    return MeasurementSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<MeasurementSummary> updateMeasurement(
    int familyId,
    int memberId,
    int measurementId,
    String token, {
    required String measurementType,
    required double value,
    required String unit,
    required DateTime measuredAt,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/measurements/$measurementId',
    );
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'measurementType': measurementType,
            'value': value,
            'unit': unit,
            'measuredAt': measuredAt.toUtc().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return MeasurementSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteMeasurement(
    int familyId,
    int memberId,
    int measurementId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/measurements/$measurementId',
    );
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _apiError(response);
    }
  }

  Future<List<BrandSummary>> getBrands(
    String token, {
    String? query,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    final uri = Uri.parse('$_baseUrl/api/brands').replace(
      queryParameters: params.isEmpty ? null : params,
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'brands')
        .map(BrandSummary.fromJson)
        .toList(growable: false);
  }

  Future<BrandSummary> createBrand(String token, String name) async {
    final uri = Uri.parse('$_baseUrl/api/brands');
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
    return BrandSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<BrandSummary> updateBrand(
    int brandId,
    String token, {
    String? name,
    String? websiteUrl,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/brands/$brandId');
    final body = <String, Object?>{
      if (name != null) 'name': name,
      if (websiteUrl != null) 'websiteUrl': websiteUrl,
    };
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return BrandSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteBrand(int brandId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/brands/$brandId');
    final response = await _client
        .delete(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _apiError(response);
    }
  }

  Future<SizeSummary> createBrandSize(
    int brandId,
    String token, {
    required String category,
    required String sizeSystem,
    required String label,
    int sortOrder = 0,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/brands/$brandId/sizes');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'category': category,
            'sizeSystem': sizeSystem,
            'label': label,
            'sortOrder': sortOrder,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw _apiError(response);
    }
    return SizeSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<SizeSummary> updateBrandSize(
    int sizeId,
    String token, {
    String? category,
    String? sizeSystem,
    String? label,
    int? sortOrder,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/sizes/$sizeId');
    final body = <String, Object?>{
      if (category != null) 'category': category,
      if (sizeSystem != null) 'sizeSystem': sizeSystem,
      if (label != null) 'label': label,
      if (sortOrder != null) 'sortOrder': sortOrder,
    };
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return SizeSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteBrandSize(int sizeId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/sizes/$sizeId');
    final response = await _client
        .delete(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _apiError(response);
    }
  }

  Future<List<SizeSummary>> getBrandSizes(
    int brandId,
    String token, {
    String? query,
    String? category,
    String? sizeSystem,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (category != null && category.trim().isNotEmpty) {
      params['category'] = category.trim();
    }
    if (sizeSystem != null && sizeSystem.trim().isNotEmpty) {
      params['sizeSystem'] = sizeSystem.trim();
    }
    final uri = Uri.parse('$_baseUrl/api/brands/$brandId/sizes').replace(
      queryParameters: params.isEmpty ? null : params,
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'sizes')
        .map(SizeSummary.fromJson)
        .toList(growable: false);
  }

  Future<List<MemberBrandSizeSummary>> getMemberBrandSizes(
    int familyId,
    int memberId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/sizes',
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'family member sizes')
        .map(MemberBrandSizeSummary.fromJson)
        .toList(growable: false);
  }

  Future<MemberBrandSizeSummary> addMemberBrandSize(
    int familyId,
    int memberId,
    String token, {
    required int brandId,
    required String category,
    required String sizeSystem,
    required String label,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/sizes',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'brandId': brandId,
            'category': category,
            'sizeSystem': sizeSystem,
            'label': label,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw _apiError(response);
    }
    return MemberBrandSizeSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<MemberBrandSizeSummary> updateMemberBrandSize(
    int familyId,
    int memberId,
    int memberSizeId,
    String token, {
    required int brandId,
    required String category,
    required String sizeSystem,
    required String label,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/sizes/$memberSizeId',
    );
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'brandId': brandId,
            'category': category,
            'sizeSystem': sizeSystem,
            'label': label,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw _apiError(response);
    }
    return MemberBrandSizeSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteMemberBrandSize(
    int familyId,
    int memberId,
    int memberSizeId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/members/$memberId/sizes/$memberSizeId',
    );
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) {
      throw _apiError(response);
    }
  }

  Future<List<PurchaseSummary>> getPurchases(
    int familyId,
    String token, {
    String? query,
    int? memberId,
    int? brandId,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (memberId != null) {
      params['memberId'] = memberId.toString();
    }
    if (brandId != null) {
      params['brandId'] = brandId.toString();
    }
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/purchases').replace(
      queryParameters: params.isEmpty ? null : params,
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'purchases')
        .map(PurchaseSummary.fromJson)
        .toList(growable: false);
  }

  Future<PurchaseSummary> addPurchase(
    int familyId,
    String token, {
    required int familyMemberId,
    required int sizeId,
    required String productName,
    required String purchasedOn,
    required double price,
    required String currencyCode,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/purchases');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'familyMemberId': familyMemberId,
            'sizeId': sizeId,
            'productName': productName,
            'purchasedOn': purchasedOn,
            'price': price,
            'currencyCode': currencyCode,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) throw _apiError(response);
    return PurchaseSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<PurchaseSummary> updatePurchase(
    int familyId,
    int purchaseId,
    String token, {
    required int familyMemberId,
    required int sizeId,
    required String productName,
    required String purchasedOn,
    required double price,
    required String currencyCode,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/purchases/$purchaseId',
    );
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'familyMemberId': familyMemberId,
            'sizeId': sizeId,
            'productName': productName,
            'purchasedOn': purchasedOn,
            'price': price,
            'currencyCode': currencyCode,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw _apiError(response);
    return PurchaseSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deletePurchase(
    int familyId,
    int purchaseId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/purchases/$purchaseId',
    );
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) throw _apiError(response);
  }

  Future<List<NoteSummary>> getNotes(int familyId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'notes')
        .map(NoteSummary.fromJson)
        .toList(growable: false);
  }

  Future<List<NoteSummary>> getMemberNotes(
    int familyId,
    int memberId,
    String token,
  ) async {
    final uri = Uri.parse(
      '$_baseUrl/api/families/$familyId/notes?familyMemberId=$memberId',
    );
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    return _decodeList(response, resource: 'notes')
        .map(NoteSummary.fromJson)
        .toList(growable: false);
  }

  Future<NoteSummary> getNote(
    int familyId,
    int noteId,
    String token,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes/$noteId');
    final response = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw _apiError(response);
    return NoteSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<NoteSummary> addMemberNote(
    int familyId,
    int memberId,
    String token,
    String body,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'familyMemberId': memberId, 'body': body}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) throw _apiError(response);
    return NoteSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<NoteSummary> addPurchaseNote(
    int familyId,
    int purchaseId,
    String token,
    String body,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes');
    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'purchaseId': purchaseId, 'body': body}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) throw _apiError(response);
    return NoteSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<NoteSummary> updateNote(
    int familyId,
    int noteId,
    String token,
    String body,
  ) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes/$noteId');
    final response = await _client
        .patch(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'body': body}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw _apiError(response);
    return NoteSummary.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteNote(int familyId, int noteId, String token) async {
    final uri = Uri.parse('$_baseUrl/api/families/$familyId/notes/$noteId');
    final response = await _client.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 204) throw _apiError(response);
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
      throw FormatException(
          'The API returned an unexpected $resource response.');
    }
    if (decoded.any((item) => item is! Map<String, dynamic>)) {
      throw FormatException(
          'The API returned an unexpected $resource response.');
    }
    return decoded.cast<Map<String, dynamic>>();
  }

  Exception _apiError(http.Response response) {
    String? code;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['code'] is String) {
        code = decoded['code'] as String;
      }
    } on FormatException {
      // The status code still provides a safe user-facing message.
    }
    return AuthApiException(
      AuthApiException.userMessageForStatus(response.statusCode, code: code),
      statusCode: response.statusCode,
      code: code,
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

class NoteSummary {
  const NoteSummary({
    required this.id,
    required this.familyId,
    required this.authorUserId,
    required this.familyMemberId,
    required this.purchaseId,
    required this.measurementId,
    required this.body,
    this.createdAt = '',
    this.updatedAt = '',
  });

  final int id;
  final int familyId;
  final int? authorUserId;
  final int? familyMemberId;
  final int? purchaseId;
  final int? measurementId;
  final String body;
  final String createdAt;
  final String updatedAt;

  factory NoteSummary.fromJson(Map<String, dynamic> json) => NoteSummary(
        id: (json['id'] as num).toInt(),
        familyId: (json['familyId'] as num).toInt(),
        authorUserId: (json['authorUserId'] as num?)?.toInt(),
        familyMemberId: (json['familyMemberId'] as num?)?.toInt(),
        purchaseId: (json['purchaseId'] as num?)?.toInt(),
        measurementId: (json['measurementId'] as num?)?.toInt(),
        body: json['body'] as String,
        createdAt: json['createdAt'] as String? ?? '',
        updatedAt: json['updatedAt'] as String? ?? '',
      );
}

class MeasurementSummary {
  const MeasurementSummary({
    required this.id,
    required this.familyMemberId,
    required this.measurementType,
    required this.value,
    required this.unit,
    required this.measuredAt,
    required this.note,
  });

  final int id;
  final int familyMemberId;
  final String measurementType;
  final double value;
  final String unit;
  final String measuredAt;
  final String? note;

  factory MeasurementSummary.fromJson(Map<String, dynamic> json) =>
      MeasurementSummary(
        id: (json['id'] as num).toInt(),
        familyMemberId: (json['familyMemberId'] as num).toInt(),
        measurementType: json['measurementType'] as String,
        value: (json['value'] as num).toDouble(),
        unit: json['unit'] as String,
        measuredAt: json['measuredAt'] as String,
        note: json['note'] as String?,
      );
}

class MemberBrandSizeSummary {
  const MemberBrandSizeSummary({
    required this.id,
    required this.familyMemberId,
    required this.brandId,
    required this.brandName,
    required this.category,
    required this.sizeSystem,
    required this.label,
  });

  final int id;
  final int familyMemberId;
  final int brandId;
  final String brandName;
  final String category;
  final String sizeSystem;
  final String label;

  factory MemberBrandSizeSummary.fromJson(Map<String, dynamic> json) =>
      MemberBrandSizeSummary(
        id: (json['id'] as num).toInt(),
        familyMemberId: (json['familyMemberId'] as num).toInt(),
        brandId: (json['brandId'] as num).toInt(),
        brandName: json['brandName'] as String,
        category: json['category'] as String,
        sizeSystem: json['sizeSystem'] as String,
        label: json['label'] as String,
      );
}
