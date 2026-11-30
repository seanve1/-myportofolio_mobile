import 'package:flutter/material.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:provider/provider.dart';

/// Supports both absolute HTTP(S) links and Django static image paths.
class EducationLogo extends StatelessWidget {
  const EducationLogo({super.key, required this.logo, this.size = 56});

  final String? logo;
  final double size;

  static Uri? resolve(String? logo, String baseUrl) {
    final value = logo?.trim() ?? '';
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    final base = Uri.tryParse(baseUrl);
    if (uri == null || base == null) return null;
    final resolved = base.resolveUri(uri);
    if (resolved.host.isEmpty ||
        (resolved.scheme != 'http' && resolved.scheme != 'https')) {
      return null;
    }
    return resolved;
  }

  @override
  Widget build(BuildContext context) {
    final uri = resolve(logo, context.read<ApiClient>().baseUrl);
    final placeholder = SizedBox.square(
      dimension: size,
      child: const CircleAvatar(child: Icon(Icons.school_outlined)),
    );
    if (uri == null) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        uri.toString(),
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
