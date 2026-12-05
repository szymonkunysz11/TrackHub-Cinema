import 'media_item.dart';

class Person {
  const Person({
    required this.id,
    required this.name,
    this.profileUrl,
    this.knownForDepartment,
  });

  final int id;
  final String name;
  final String? profileUrl;
  final String? knownForDepartment;
}

class PersonDetails {
  const PersonDetails({
    required this.person,
    required this.biography,
    required this.filmography,
    this.birthday,
    this.placeOfBirth,
  });

  final Person person;
  final String biography;
  final List<MediaItem> filmography;
  final DateTime? birthday;
  final String? placeOfBirth;
}
