import 'package:json_annotation/json_annotation.dart';

part 'education.g.dart';

/// Education record exchanged with the Django REST API.
@JsonSerializable(fieldRename: FieldRename.snake)
class Education {
  const Education({
    required this.schoolName,
    required this.degree,
    required this.startYear,
    this.endYear,
    this.logo,
    this.id,
    this.starCount = 0,
    this.isStarred = false,
  });

  factory Education.fromJson(Map<String, dynamic> json) =>
      _$EducationFromJson(json);

  @JsonKey(includeToJson: false)
  final String? id;
  final String schoolName;
  final String degree;

  // Django uses CharField(max_length: 4), not integer or DateTime fields.
  final String startYear;
  final String? endYear;
  final String? logo;

  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starCount;

  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isStarred;

  Map<String, dynamic> toJson() => _$EducationToJson(this);
}

extension EducationDisplay on Education {
  String get period =>
      '$startYear - ${(endYear ?? '').trim().isEmpty ? 'Present' : endYear}';
}
