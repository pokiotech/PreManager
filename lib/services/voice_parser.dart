import 'package:flutter/material.dart';
import 'package:string_similarity/string_similarity.dart';
class VoiceCommand {
  final String? productName;

  /// Quantity in billing units
  /// Kg products -> kg
  /// Packed products -> pieces
  final double quantity;

  const VoiceCommand({
    required this.productName,
    required this.quantity,
  });
}

class VoiceParser {

  static const Map<String, double> wordNumbers = {

    "zero": 0,
    "one": 1,
    "two": 2,
    "three": 3,
    "four": 4,
    "five": 5,
    "six": 6,
    "seven": 7,
    "eight": 8,
    "nine": 9,
    "ten": 10,

    // Malayalam-English

    "ara": 0.5,
    "half": 0.5,

    "kaal": 0.25,
    "quarter": 0.25,

    "mukkal": 0.75,
  };

  static VoiceCommand? parse(
      String speech,
      List<Map<String, dynamic>> products,
      ) {

    speech = speech.toLowerCase().trim();

    speech = speech.replaceAll("1/2", "half");
    speech = speech.replaceAll("1 / 2", "half");

    speech = speech.replaceAll("1/4", "quarter");
    speech = speech.replaceAll("1 / 4", "quarter");

    speech = speech.replaceAll("3/4", "mukkal");
    speech = speech.replaceAll("3 / 4", "mukkal");

    double quantity = 1;

    //-----------------------------------------
    // Numeric value
    //-----------------------------------------

    final numeric = RegExp(r'\d+(\.\d+)?').firstMatch(speech);

    double? value;

    if (numeric != null) {

      value = double.parse(numeric.group(0)!);

    } else {

      for (final item in wordNumbers.entries) {

        if (speech.contains(item.key)) {

          value = item.value;
          break;

        }

      }

    }

    value ??= 1;

    //-----------------------------------------
    // Quantity
    //-----------------------------------------

    if (RegExp(r'\b(g|gm|gram|grams)\b').hasMatch(speech)) {

      quantity = value / 1000;

    }
    else if (RegExp(r'\b(kg|kilo|kilogram)\b').hasMatch(speech)) {

      quantity = value;

    }
    else {

      // packed items
      quantity = value;

    }

    //-----------------------------------------
    // Product Matching
    //-----------------------------------------
/*
    String? matchedProduct;

    int longestMatch = 0;

    for (final product in products) {

      final productName =
      product["name"].toString().toLowerCase().trim();

      if (speech.contains(productName)) {

        if (productName.length > longestMatch) {

          longestMatch = productName.length;
          matchedProduct = product["name"].toString();

        }

      }

    }

    //-----------------------------------------
    // Return
    //-----------------------------------------

    return VoiceCommand(

      productName: matchedProduct,

      quantity: quantity,

    );
*/

    //-----------------------------------------
// Find closest matching product
//-----------------------------------------
//-----------------------------------------
// Remove quantity words from speech
//-----------------------------------------

    String cleanSpeech = speech;

    cleanSpeech = cleanSpeech.replaceAll(RegExp(r'\d+(\.\d+)?'), '');

    for (final item in wordNumbers.keys) {
      cleanSpeech = cleanSpeech.replaceAll(item, '');
    }

    cleanSpeech = cleanSpeech.replaceAll(
        RegExp(r'\b(kg|kilo|kilogram|gram|grams|gm|g|packet|packets|piece|pieces)\b'),
        '');

    cleanSpeech = cleanSpeech.replaceAll("/", "");
    cleanSpeech = cleanSpeech.trim();

//-----------------------------------------
// Find closest matching product
//-----------------------------------------

    String? matchedProduct;
    double bestScore = 0;

    for (final product in products) {

      final productName =
      product['name'].toString().toLowerCase();

      final score =
      cleanSpeech.similarityTo(productName);

      //debugPrint("$speech  <--->  $productName = $score");

      if (score > bestScore) {

        bestScore = score;
        matchedProduct = product['name'];

      }
    }

// Accept only if confidence is good enough
    if (bestScore < 0.45) {
      matchedProduct = null;
    }

    return VoiceCommand(
      productName: matchedProduct,
      quantity: quantity,
    );
  }

}