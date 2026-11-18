import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/models/response_models/animal_type.dart';
import 'package:petadoption/models/response_models/breed_type.dart';
import 'package:petadoption/models/response_models/breed_reponse.dart';
import 'package:petadoption/models/request_models/favourite.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/response_models/pet_response.dart';

void main() {
  test('API objects are decoded instead of cast from JSON', () {
    final response = ApiStatus(errorCode: 'PA0004', data: {'pet_id': '7', 'name': 'Milo'});
    final pet = response.dataAs(PetResponse.fromJson);
    expect(pet.petId, '7');
    expect(pet.name, 'Milo');
    final dynamic dynamicResponse = ApiStatus(errorCode: 'PA0004', data: {'pet_id': '8'});
    final PetResponse decoded = dynamicResponse.dataAs(PetResponse.fromJson);
    expect(decoded.petId, '8');
    response.data = pet;
    expect(identical(response.dataAs(PetResponse.fromJson), pet), isTrue);
  });
  test('favourites accept numeric IDs from MySQL', () {
    final favourite = Favourite.fromJson({'fav_id': 1, 'user_id': 2, 'pet_id': 3});
    expect(favourite.favouriteId, '1');
    expect(favourite.userId, '2');
    expect(favourite.petId, '3');
  });
  test('animal types accept numeric IDs from MySQL', () {
    final animal = AnimalType.fromJson({'animal_id': 12, 'name': 'Cat'});
    expect(animal.animalId, '12');
    expect(animal.name, 'Cat');
  });
  test('breed models accept numeric IDs from MySQL', () {
    final breed = BreedType.fromJson({'breed_id': 4, 'name': 'Persian'});
    final response = BreedResponse.fromJson({
      'breed_id': 4, 'animal_id': 12, 'name': 'Persian',
    });
    expect(breed.breedId, '4');
    expect(response.breedId, '4');
    expect(response.animalId, '12');
  });
}
