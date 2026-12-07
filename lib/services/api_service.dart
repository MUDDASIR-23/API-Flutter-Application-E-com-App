import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/pokedex.dart';

Future<Pokedex> fetchProducts() async {
  try {
    final response = await http
        .get(Uri.parse('https://dummyjson.com/products'))
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      return Pokedex.fromJson(data);
    } else {
      throw Exception('Failed to load products: ${response.statusCode}');
    }
  } catch (e) {
    rethrow;
  }
}
