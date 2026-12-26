class FarmerProfile {
  const FarmerProfile({
    this.id,
    required this.name,
    required this.phone,
    required this.village,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String village;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'village': village,
        'created_at': createdAt,
      };

  factory FarmerProfile.fromMap(Map<String, Object?> map) => FarmerProfile(
        id: map['id'] as int,
        name: map['name'] as String,
        phone: map['phone'] as String,
        village: map['village'] as String,
        createdAt: map['created_at'] as String,
      );
}

class FarmField {
  const FarmField({
    this.id,
    required this.name,
    required this.areaMilli,
    required this.areaUnit,
    required this.landStatus,
    required this.location,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final int areaMilli;
  final String areaUnit;
  final String landStatus;
  final String location;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'area_milli': areaMilli,
        'area_unit': areaUnit,
        'land_status': landStatus,
        'location': location,
        'created_at': createdAt,
      };

  factory FarmField.fromMap(Map<String, Object?> map) => FarmField(
        id: map['id'] as int,
        name: map['name'] as String,
        areaMilli: map['area_milli'] as int,
        areaUnit: map['area_unit'] as String,
        landStatus: map['land_status'] as String,
        location: map['location'] as String,
        createdAt: map['created_at'] as String,
      );
}

class CropSeason {
  const CropSeason({
    this.id,
    required this.fieldId,
    required this.crop,
    required this.variety,
    required this.season,
    required this.sowingDate,
    required this.expectedHarvestDate,
    required this.createdAt,
  });

  final int? id;
  final int fieldId;
  final String crop;
  final String variety;
  final String season;
  final String sowingDate;
  final String expectedHarvestDate;
  final String createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'field_id': fieldId,
        'crop': crop,
        'variety': variety,
        'season': season,
        'sowing_date': sowingDate,
        'expected_harvest_date': expectedHarvestDate,
        'created_at': createdAt,
      };

  factory CropSeason.fromMap(Map<String, Object?> map) => CropSeason(
        id: map['id'] as int,
        fieldId: map['field_id'] as int,
        crop: map['crop'] as String,
        variety: map['variety'] as String,
        season: map['season'] as String,
        sowingDate: map['sowing_date'] as String,
        expectedHarvestDate: map['expected_harvest_date'] as String,
        createdAt: map['created_at'] as String,
      );
}
