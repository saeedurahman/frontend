import 'package:equatable/equatable.dart';

/// Metadata for one selectable demo business returned by `GET /auth/demo/types`.
class DemoTypeInfo extends Equatable {
  const DemoTypeInfo({
    required this.type,
    required this.title,
    required this.tagline,
    required this.iconKey,
    required this.businessName,
    required this.itemCount,
    required this.customerCount,
    required this.ready,
    this.coverImageUrl,
  });

  factory DemoTypeInfo.fromJson(Map<String, dynamic> json) => DemoTypeInfo(
        type: '${json['type'] ?? ''}',
        title: '${json['title'] ?? ''}',
        tagline: '${json['tagline'] ?? ''}',
        iconKey: '${json['icon_key'] ?? 'store'}',
        businessName: '${json['business_name'] ?? ''}',
        coverImageUrl: json['cover_image_url'] as String?,
        itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
        customerCount: (json['customer_count'] as num?)?.toInt() ?? 0,
        ready: json['ready'] == true,
      );

  final String type;
  final String title;
  final String tagline;
  final String iconKey;
  final String businessName;
  final String? coverImageUrl;
  final int itemCount;
  final int customerCount;
  final bool ready;

  @override
  List<Object?> get props => [
        type,
        title,
        tagline,
        iconKey,
        businessName,
        coverImageUrl,
        itemCount,
        customerCount,
        ready,
      ];
}
