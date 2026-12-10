/// A single user-saved personal fact stored strictly on-device with consent.
class PersonalFact {
  const PersonalFact({
    required this.id,
    required this.label,
    required this.value,
    required this.updatedAtIso,
  });

  factory PersonalFact.fromJson(Map<String, dynamic> json) {
    return PersonalFact(
      id: json['id'] as String? ?? 'fact',
      label: json['label'] as String? ?? '',
      value: json['value'] as String? ?? '',
      updatedAtIso: json['updatedAtIso'] as String? ?? '',
    );
  }

  final String id;
  final String label;
  final String value;
  final String updatedAtIso;

  PersonalFact copyWith({
    String? label,
    String? value,
    String? updatedAtIso,
  }) {
    return PersonalFact(
      id: id,
      label: label ?? this.label,
      value: value ?? this.value,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'value': value,
        'updatedAtIso': updatedAtIso,
      };
}
