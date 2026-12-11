// ignore_for_file: non_constant_identifier_names

import "dart:async";
import "dart:convert";

import "package:flutter/material.dart";
import "package:http/http.dart" as http;
import "package:petadoption/models/api_status.dart";
import "package:petadoption/models/health_info.dart";
import "package:petadoption/models/request_models/add_donor.dart";
import "package:petadoption/models/request_models/animalType_request.dart";
import "package:petadoption/models/request_models/animal_breed.dart";
import "package:petadoption/models/request_models/animal_breed_request.dart";
import "package:petadoption/models/request_models/application_model.dart";
import "package:petadoption/models/request_models/favourite.dart";
import "package:petadoption/models/request_models/pet_request.dart";
import "package:petadoption/models/request_models/proof_image.dart";
import "package:petadoption/models/request_models/refresh_token_request.dart";
import "package:petadoption/models/request_models/signup_request.dart";
import "package:petadoption/models/request_models/single_disease.dart";
import "package:petadoption/models/request_models/single_pet.dart";
import "package:petadoption/models/request_models/update_animal.dart";
import "package:petadoption/models/request_models/userinforequest.dart";
import "package:petadoption/models/response_models/breed_type.dart";
import "package:petadoption/models/response_models/health_info.dart";
import "package:petadoption/models/response_models/meetup_verification.dart";
import "package:petadoption/models/response_models/payment.dart";
import "package:petadoption/models/response_models/payment_intent_model.dart";
import "package:petadoption/models/response_models/user_profile.dart";
import "package:petadoption/models/response_models/user_verification.dart";
import "package:petadoption/services/global_service.dart";
import "package:petadoption/services/http_service.dart";
import "package:petadoption/helpers/locator.dart";

import "package:petadoption/models/request_models/add_adopter.dart";
import "package:petadoption/models/request_models/delete_user.dart";
import "package:petadoption/models/request_models/add_bulk.dart";
import "package:petadoption/models/request_models/login_request.dart";
import "package:petadoption/models/request_models/message_model.dart";
import "package:petadoption/models/request_models/single_disability.dart";
import "package:petadoption/models/request_models/single_vaccine.dart";
import "package:petadoption/models/hive_models/user.dart";
import "package:petadoption/models/response_models/get_vaccines.dart";
import "package:petadoption/models/response_models/get_disease.dart";
import "package:petadoption/models/response_models/get_disability.dart";
import "package:petadoption/models/response_models/message_info.dart";
import "../models/request_models/update_breed.dart";
import "../models/response_models/meetup.dart";
import "../models/response_models/pet_response.dart";
import "../models/response_models/secure_meetup.dart";

class APIService implements IAPIService {
  final HttpService _httpService = locator<HttpService>();
  final GlobalService _globalService = locator<GlobalService>();

  ApiStatus _handleError(dynamic e, StackTrace s) {
    _globalService.logError("Error Occured!", e.toString(), s);
    debugPrint(e.toString());
    final message = e is TimeoutException
        ? 'The request timed out. Check your connection and try again.'
        : e is http.ClientException
            ? 'Could not reach the server. Check your connection and try again.'
            : e is StateError
                ? e.message.toString()
                : 'Could not complete this request. Please try again.';
    return ApiStatus(data: {'message': message}, errorCode: "PA0006");
  }

  Future<ApiStatus> _processResponse(dynamic response) async {
    if (response is ApiStatus) return response;
    if (response is! http.Response && response is! http.StreamedResponse) {
      return ApiStatus(data: null, errorCode: "PA0006");
    }

    try {
      String body;
      int statusCode;

      if (response is http.Response) {
        body = response.body;
        statusCode = response.statusCode;
      } else {
        body = await (response as http.StreamedResponse)
            .stream
            .bytesToString()
            .timeout(const Duration(seconds: 45));
        statusCode = response.statusCode;
      }

      debugPrint("API response status: $statusCode");

      if (statusCode >= 200 && statusCode < 300) {
        final decoded = json.decode(body);
        // Flexible data extraction: check for 'data' key, otherwise use root
        dynamic data = (decoded is Map && decoded.containsKey('data'))
            ? decoded['data']
            : decoded;

        return ApiStatus(
            data: data, errorCode: "PA0004", statusCode: statusCode);
      } else {
        return ApiStatus(
            data: body, errorCode: "PA0006", statusCode: statusCode);
      }
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> checkAvailability({required String email, String? phone}) async {
    try {
      final payload = <String, dynamic>{
        'email': email.trim().toLowerCase(),
      };
      if (phone != null && phone.trim().isNotEmpty) {
        payload['phone'] = phone.trim();
        payload['phone_number'] = phone.trim();
      }
      var response = await _httpService.postData('api/auth/check-availability', payload);
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> signUp(SignupRequest signup) async {
    try {
      var response = await _httpService.postData('api/users/', signup.toJson());
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> login(LoginRequest login) async {
    try {
      var response =
          await _httpService.postData('api/users/login', login.toJson());
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> refreshToken(RefreshTokenRequest token) async {
    try {
      final response =
          await _httpService.postData('api/users/token', token.toJson());
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> forgotPassword({required String email}) async {
    try {
      var response = await _httpService.postData('api/auth/forgot-password', {
        'email': email.trim(),
      });
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      var response = await _httpService.postData('api/auth/reset-password', {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      });
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> resetPassword(LoginRequest login) async {
    return forgotPassword(email: login.email);
  }

  // <============================ User Requests =======================>

  @override
  Future<ApiStatus> getProfile(SingleUser user) async => _processResponse(
      await _httpService.getData('api/users/profile/${user.userId}'));

  @override
  Future<ApiStatus> userInfo(UserInfoRequest userInfo) async =>
      _processResponse(
          await _httpService.postData('api/users/email', userInfo.toJson()));

  @override
  Future<ApiStatus> userInfoById(SingleUser userInfo) async => _processResponse(
      await _httpService.getData('api/users/id/${userInfo.userId}'));

  @override
  Future<ApiStatus> getUserinfo(SingleUser user) async => _processResponse(
      await _httpService.getData('api/users/id/${user.userId}'));

  @override
  Future<ApiStatus> getUsers() async =>
      _processResponse(await _httpService.getData('api/users/'));

  @override
  Future<ApiStatus> updateUser(User user) async => _processResponse(
      await _httpService.putData('api/users/${user.userId}', user.toJson()));

  @override
  Future<ApiStatus> deleteUser(SingleUser user) async => _processResponse(
      await _httpService.deleteData('api/users/${user.userId}', null));

  @override
  Future<ApiStatus> getAdopters() async =>
      _processResponse(await _httpService.getData('api/adopter'));

  @override
  Future<ApiStatus> addAdopter(AddAdopter adopter) async => _processResponse(
      await _httpService.postData('api/adopter', adopter.toJson()));

  @override
  Future<ApiStatus> updateAdopter(UserProfile user) async =>
      _processResponse(await _httpService.putData(
          'api/adopter/${user.adopterId}', user.toJson()));

  @override
  Future<ApiStatus> deleteAdopter(SingleUser user) async => _processResponse(
      await _httpService.deleteData('api/adopter/${user.userId}', null));

  @override
  Future<ApiStatus> getDonors() async =>
      _processResponse(await _httpService.getData('api/donor'));

  @override
  Future<ApiStatus> addDonor(AddDonor donor) async => _processResponse(
      await _httpService.postData('api/donor', donor.toJson()));

  @override
  Future<ApiStatus> updateDonor(UserProfile user) async => _processResponse(
      await _httpService.putData('api/donor/${user.donorId}', user.toJson()));

  @override
  Future<ApiStatus> deleteDonor(SingleUser user) async => _processResponse(
      await _httpService.deleteData('api/donor/${user.userId}', null));

  // <============================ Pet Requests =======================>

  @override
  Future<ApiStatus> getPets({double? lat, double? lng}) async {
    final query = (lat != null && lng != null) ? '?lat=$lat&lng=$lng' : '';
    return _processResponse(await _httpService.getData('api/pet$query'));
  }

  @override
  Future<ApiStatus> getPetById(SinglePet pet) async =>
      _processResponse(await _httpService.getData('api/pet/${pet.petId}'));

  @override
  Future<ApiStatus> getPetByUserId(SingleUser user) async => _processResponse(
      await _httpService.getData('api/pet/user/${user.userId}'));

  @override
  Future<ApiStatus> getPetsByAnimalId(PetResponse pet) async =>
      _processResponse(
          await _httpService.getData('api/pet/animal/${pet.animalId}'));

  @override
  Future<ApiStatus> getPetsByBreedId(PetResponse pet) async => _processResponse(
      await _httpService.getData('api/pet/breed/${pet.breedId}'));

  @override
  Future<ApiStatus> addPet(PetRequest pet) async {
    try {
      if ((pet.imagePath != null && pet.imagePath!.isNotEmpty) ||
          pet.imageBytes != null) {
        return await _processResponse(
          await _httpService.sendMultipartWithImage(
            'POST',
            'api/pet/',
            pet.toJson(),
            filePath: pet.imagePath,
            bytes: pet.imageBytes,
          ),
        );
      }
      return await _processResponse(
          await _httpService.postData('api/pet/', pet.toJson()));
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> updatePet(PetResponse pet) async {
    try {
      if ((pet.imagePath != null && pet.imagePath!.isNotEmpty) ||
          pet.imageBytes != null) {
        return await _processResponse(
          await _httpService.sendMultipartWithImage(
            'PUT',
            'api/pet/${pet.petId}',
            pet.toJson(),
            filePath: pet.imagePath,
            bytes: pet.imageBytes,
          ),
        );
      }
      return await _processResponse(
          await _httpService.putData('api/pet/${pet.petId}', pet.toJson()));
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> deletePet(SinglePet pet) async {
    try {
      return await _processResponse(
          await _httpService.deleteData('api/pets/${pet.petId}', null));
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  // <============================ Message Requests =======================>

  @override
  Future<ApiStatus> addMessage(MessageModel message) async => _processResponse(
      await _httpService.postData('api/messages/', message.toJson()));

  @override
  Future<ApiStatus> getMessages(MessageInfo message, {String? role}) async {
    final query = (role != null && role.trim().isNotEmpty)
        ? '?role=${Uri.encodeQueryComponent(role.trim().toLowerCase())}'
        : '';
    return _processResponse(
        await _httpService.getData('api/messages/user/${message.userId}$query'));
  }

  @override
  Future<ApiStatus> getMessagesBetweenUsers(MessageModel message,
      {String? petId, bool markRead = true}) async {
    final params = <String>[];
    final effectivePetId = petId ?? message.petId;
    if (effectivePetId != null && effectivePetId.trim().isNotEmpty) {
      params.add('pet_id=${Uri.encodeQueryComponent(effectivePetId.trim())}');
    }
    if (!markRead) {
      params.add('mark_read=false');
    }
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _processResponse(await _httpService.getData(
        'api/messages/between/${message.senderId}/${message.receiverId}$query'));
  }

  @override
  Future<ApiStatus> markMessagesRead(
      {required String senderId, String? petId}) async {
    return _processResponse(await _httpService.postData('api/messages/read', {
      'sender_id': senderId,
      if (petId != null && petId.trim().isNotEmpty) 'pet_id': petId.trim(),
    }));
  }

  @override
  Future<ApiStatus> updateMessages(MessageModel message) async =>
      _processResponse(await _httpService.putData(
          'api/messages/${message.messageId}', message.toJson()));

  @override
  Future<ApiStatus> deleteMessage(MessageModel message) async =>
      _processResponse(await _httpService.deleteData(
          'api/messages/${message.messageId}', null));

  @override
  Future<ApiStatus> deleteConversation(String otherUserId,
      {String? petId, String? petName}) async {
    final params = <String>[];
    if (petId != null && petId.trim().isNotEmpty) {
      params.add('pet_id=${Uri.encodeQueryComponent(petId.trim())}');
    }
    if (petName != null && petName.trim().isNotEmpty) {
      params.add('pet_name=${Uri.encodeQueryComponent(petName.trim())}');
    }
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _processResponse(await _httpService.deleteData(
      'api/messages/conversations/$otherUserId$query',
      {
        'other_user_id': otherUserId,
        if (petId != null && petId.trim().isNotEmpty) 'pet_id': petId.trim(),
        if (petName != null && petName.trim().isNotEmpty)
          'pet_name': petName.trim(),
      },
    ));
  }

  // <============================ Health Requests =======================>

  @override
  Future<ApiStatus> getHealth() async =>
      _processResponse(await _httpService.getData('api/health/'));

  @override
  Future<ApiStatus> getHealthById(PetHealthInfo health) async =>
      _processResponse(
          await _httpService.getData('api/health/${health.healthId}'));

  @override
  Future<ApiStatus> getHealthByPetId(SinglePet pet) async => _processResponse(
      await _httpService.getData('api/health/pet/${pet.petId}'));

  @override
  Future<ApiStatus> addHealthInfo(HealthInfoModel health) async =>
      _processResponse(
          await _httpService.postData('api/health/', health.toJson()));

  @override
  Future<ApiStatus> updateHealth(HealthInfoModel health) async =>
      _processResponse(await _httpService.putData(
          'api/health/${health.healthId}', health.toJson()));

  @override
  Future<ApiStatus> deleteHealth(PetHealthInfo health) async =>
      _processResponse(
          await _httpService.deleteData('api/health/${health.healthId}', null));

  // <============================ Image Uploads =======================>

  @override
  Future<ApiStatus> uploadProfileImage(String filePath, String userId) async {
    try {
      final response = await _httpService.uploadImage(
          'api/users/upload-profile/$userId', {}, filePath);
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> uploadCnicImage(String filePath, String userId) async {
    try {
      final response = await _httpService.uploadImage(
          'api/users/upload-cnic/$userId', {}, filePath);
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> uploadCnicBackImage(String filePath, String userId) async {
    try {
      return await _processResponse(await _httpService.uploadImage(
          'api/users/upload-cnic-back/$userId', {}, filePath));
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> uploadBillImage(String filePath, String userId) async {
    try {
      final response = await _httpService.uploadImage(
          'api/users/upload-bill/$userId', {}, filePath);
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> uploadPetImage(String filePath, String petId) async {
    try {
      final response = await _httpService.uploadImage(
          'api/pet/upload-image/$petId', {}, filePath);
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  @override
  Future<ApiStatus> uploadSecureMeetupImages(ProofImages image) async {
    try {
      final response = await _httpService.uploadMultipleImages(
          'api/secure-meetups/upload',
          {'meetup_id': image.meetupId},
          image.toImageJson());
      return await _processResponse(response);
    } catch (e, s) {
      return _handleError(e, s);
    }
  }

  // <============================ Animal Type & Breed =======================>

  @override
  Future<ApiStatus> getAnimalType() async =>
      _processResponse(await _httpService.getData('api/animal/type'));

  @override
  Future<ApiStatus> addAnimalType(AddAnimalType animal) async =>
      _processResponse(
          await _httpService.postData('api/animal/type', animal.toJson()));

  @override
  Future<ApiStatus> addAnimalTypeBulk(AddAnimalType animal) async =>
      _processResponse(
          await _httpService.postData('api/animal/type/bulk', animal.toJson()));

  @override
  Future<ApiStatus> updateAnimalType(UpdateAnimal animal) async =>
      _processResponse(await _httpService.putData(
          'api/animal/type/${animal.animalId}', animal.toJson()));

  @override
  Future<ApiStatus> deleteAnimalType(GetAnimal animal) async =>
      _processResponse(
          await _httpService.deleteData('api/animal/type/${animal.id}', null));

  @override
  Future<ApiStatus> getAnimalBreeds() async =>
      _processResponse(await _httpService.getData('api/animal/breed'));

  @override
  Future<ApiStatus> getAnimalBreed(GetAnimal breed) async => _processResponse(
      await _httpService.getData('api/animal/breed/animal/${breed.id}'));

  @override
  Future<ApiStatus> addAnimalBreed(AddAnimalBreed animal) async =>
      _processResponse(
          await _httpService.postData('api/animal/breed', animal.toJson()));

  @override
  Future<ApiStatus> addAnimalBreedBulk(AddAnimalBreed animal) async =>
      _processResponse(await _httpService.postData(
          'api/animal/breed/bulk', animal.toJson()));

  @override
  Future<ApiStatus> updateBreed(UpdateBreed breed) async =>
      _processResponse(await _httpService.putData(
          'api/animal/breed/${breed.breedId}', breed.toJson()));

  @override
  Future<ApiStatus> deleteAnimalBreed(BreedType breed) async =>
      _processResponse(await _httpService.deleteData(
          'api/animal/breed/${breed.breedId}', null));

  // <============================ Vaccine, Disease, Disability =======================>

  @override
  Future<ApiStatus> getVaccines() async =>
      _processResponse(await _httpService.getData('api/vaccines/'));

  @override
  Future<ApiStatus> getAnimalVaccineById(GetAnimal vaccine) async =>
      _processResponse(
          await _httpService.getData('api/vaccines/animal/${vaccine.id}'));

  @override
  Future<ApiStatus> addVaccine(AddInBulk vaccine) async => _processResponse(
      await _httpService.postData('api/vaccines/', vaccine.toJson()));

  @override
  Future<ApiStatus> addVaccineBulk(AddInBulk vaccines) async =>
      _processResponse(
          await _httpService.postData('api/vaccines/bulk', vaccines.toJson()));

  @override
  Future<ApiStatus> updateVaccine(Vaccine vaccine) async =>
      _processResponse(await _httpService.putData(
          'api/vaccines/${vaccine.vaccineId}', vaccine.toJson()));

  @override
  Future<ApiStatus> deleteVaccine(SingleVaccine vaccine) async =>
      _processResponse(await _httpService.deleteData(
          'api/vaccines/${vaccine.vaccineId}', null));

  @override
  Future<ApiStatus> getDiseases() async =>
      _processResponse(await _httpService.getData('api/diseases/'));

  @override
  Future<ApiStatus> getAnimalDiseaseById(GetAnimal disease) async =>
      _processResponse(
          await _httpService.getData('api/diseases/animal/${disease.id}'));

  @override
  Future<ApiStatus> addDisease(AddInBulk disease) async => _processResponse(
      await _httpService.postData('api/diseases/', disease.toJson()));

  @override
  Future<ApiStatus> addDiseasesBulk(AddInBulk diseases) async =>
      _processResponse(
          await _httpService.postData('api/diseases/bulk', diseases.toJson()));

  @override
  Future<ApiStatus> updateDisease(Disease disease) async =>
      _processResponse(await _httpService.putData(
          'api/diseases/${disease.diseaseId}', disease.toJson()));

  @override
  Future<ApiStatus> deleteDisease(SingleDisease disease) async =>
      _processResponse(await _httpService.deleteData(
          'api/diseases/${disease.diseaseId}', null));

  @override
  Future<ApiStatus> getDisability() async =>
      _processResponse(await _httpService.getData('api/disabilities/'));

  @override
  Future<ApiStatus> getAnimalDisabilityById(GetAnimal disability) async =>
      _processResponse(await _httpService
          .getData('api/disabilities/animal/${disability.id}'));

  @override
  Future<ApiStatus> addDisability(AddInBulk disability) async =>
      _processResponse(await _httpService.postData(
          'api/disabilities/', disability.toJson()));

  @override
  Future<ApiStatus> addDisabilityBulk(AddInBulk disability) async =>
      _processResponse(await _httpService.postData(
          'api/disabilities/bulk', disability.toJson()));

  @override
  Future<ApiStatus> updateDisability(Disability disability) async =>
      _processResponse(await _httpService.putData(
          'api/disabilities/${disability.disabilityId}', disability.toJson()));

  @override
  Future<ApiStatus> deleteDisability(SingleDisability disability) async =>
      _processResponse(await _httpService.deleteData(
          'api/disabilities/${disability.disabilityId}', null));

  // <============================ Meetup Requests =======================>

  @override
  Future<ApiStatus> getMeetups() async =>
      _processResponse(await _httpService.getData('api/meetups/'));

  @override
  Future<ApiStatus> getMeetupsById(Meetup meetup) async => _processResponse(
      await _httpService.getData('api/meetups/${meetup.meetupId}'));

  @override
  Future<ApiStatus> getMeetupsByUserId(Meetup meetup) async => _processResponse(
      await _httpService.getData('api/meetups/user/${meetup.userId}'));

  @override
  Future<ApiStatus> getMeetupsBetweenUserId(Meetup meetup) async =>
      _processResponse(await _httpService.getData(
          'api/meetups/between/${meetup.userId}/${meetup.receiverId}'));

  @override
  Future<ApiStatus> getMeetupsByPetId(Meetup meetup) async => _processResponse(
      await _httpService.getData('api/meetups/pet/${meetup.petId}'));

  @override
  Future<ApiStatus> addMeetup(Meetup meetup) async => _processResponse(
      await _httpService.postData('api/meetups/', meetup.toJson()));

  @override
  Future<ApiStatus> updateMeetup(Meetup meetup) async {
    final id = (meetup.meetupId != null && meetup.meetupId!.isNotEmpty)
        ? meetup.meetupId!
        : '';
    final endpoint = id.isNotEmpty ? 'api/meetups/$id' : 'api/meetups';
    return _processResponse(
        await _httpService.putData(endpoint, meetup.toJson()));
  }

  @override
  Future<ApiStatus> deleteMeetup(Meetup meetup) async => _processResponse(
      await _httpService.deleteData('api/meetups/${meetup.meetupId}', null));

  @override
  Future<ApiStatus> completeMeetup(String meetupId) async => _processResponse(
      await _httpService.postData('api/meetups/$meetupId/complete', {}));

  @override
  Future<ApiStatus> respondToMeetup(
    String meetupId, {
    required String action,
    String? proposedTime,
    String? rescheduleNote,
  }) async {
    final payload = <String, dynamic>{
      'action': action,
      if (proposedTime != null && proposedTime.isNotEmpty)
        'proposed_time': proposedTime,
      if (rescheduleNote != null && rescheduleNote.trim().isNotEmpty)
        'reschedule_note': rescheduleNote.trim(),
    };
    return _processResponse(
        await _httpService.patchData('api/meetups/$meetupId/respond', payload));
  }

  // <============================ Meetup Verifications =======================>

  @override
  Future<ApiStatus> getMeetupVerifications() async =>
      _processResponse(await _httpService.getData('api/meetup-verifications/'));

  @override
  Future<ApiStatus> getMeetupVerificationById(
          MeetupVerification meetup) async =>
      _processResponse(await _httpService.getData(
          'api/meetup-verifications/${meetup.meetupId ?? meetup.verificationId}'));

  @override
  Future<ApiStatus> addMeetupVerification(MeetupVerification meetup) async =>
      _processResponse(await _httpService.postData(
          'api/meetup-verifications/', meetup.toJson()));

  @override
  Future<ApiStatus> updateMeetupVerification(MeetupVerification meetup) async =>
      _processResponse(await _httpService.putData(
          'api/meetup-verifications/${meetup.meetupId ?? meetup.verificationId}',
          meetup.toJson()));

  @override
  Future<ApiStatus> deleteMeetupVerification(MeetupVerification meetup) async =>
      _processResponse(await _httpService.deleteData(
          'api/meetup-verifications/${meetup.meetupId ?? meetup.verificationId}',
          null));

  // <============================ User Verifications =======================>

  @override
  Future<ApiStatus> getUserVerifications() async =>
      _processResponse(await _httpService.getData('api/user-verifications/'));

  @override
  Future<ApiStatus> getUserVerificationById(UserVerification user) async =>
      _processResponse(await _httpService
          .getData('api/user-verifications/${user.verificationId}'));

  @override
  Future<ApiStatus> getUserVerificationByUserId(UserVerification user) async =>
      _processResponse(await _httpService
          .getData('api/user-verifications/user/${user.userId}'));

  @override
  Future<ApiStatus> addUserVerification(UserVerification user) async =>
      _processResponse(await _httpService.postData(
          'api/user-verifications/', user.toJson()));

  @override
  Future<ApiStatus> updateUserVerification(UserVerification user) async =>
      _processResponse(await _httpService.putData(
          'api/user-verifications/${user.verificationId}', user.toJson()));

  @override
  Future<ApiStatus> deleteUserVerification(UserVerification user) async =>
      _processResponse(await _httpService.deleteData(
          'api/user-verifications/${user.verificationId}', null));

  // <============================ Secure Meetups =======================>

  @override
  Future<ApiStatus> getSecureMeetups() async =>
      _processResponse(await _httpService.getData('api/secure-meetups/'));

  @override
  Future<ApiStatus> getSecureMeetupsByMeetupID(SecureMeetup meetup) async =>
      _processResponse(await _httpService
          .getData('api/secure-meetups/meetup/${meetup.meetupId}'));

  @override
  Future<ApiStatus> addSecureMeetup(SecureMeetup secure) async =>
      _processResponse(
          await _httpService.postData('api/secure-meetups/', secure.toJson()));

  @override
  Future<ApiStatus> updateSecureMeetup(SecureMeetup secure) async {
    if (secure.secureMeetupId != null &&
        secure.secureMeetupId!.isNotEmpty &&
        secure.secureMeetupId != 'null') {
      return _processResponse(await _httpService.putData(
          'api/secure-meetups/${secure.secureMeetupId}', secure.toJson()));
    } else {
      return _processResponse(
          await _httpService.postData('api/secure-meetups/', secure.toJson()));
    }
  }

  @override
  Future<ApiStatus> confirmSecureMeetup(Map<String, dynamic> payload) async =>
      _processResponse(
          await _httpService.postData('api/secure-meetups/confirm', payload));

  @override
  Future<ApiStatus> deleteSecureMeetup(SecureMeetup meetup) async =>
      _processResponse(await _httpService.deleteData(
          'api/secure-meetups/${meetup.secureMeetupId}', null));

  // <============================ Payments =======================>

  @override
  Future<ApiStatus> getPayments() async =>
      _processResponse(await _httpService.getData('api/payments/'));

  @override
  Future<ApiStatus> getUserPaymentByPaymentId(Payment payment) async =>
      _processResponse(
          await _httpService.getData('api/payments/${payment.paymentId}'));

  @override
  Future<ApiStatus> getUserPaymentByUserId(Payment payment) async =>
      _processResponse(await _httpService.getData(
          'api/payments/user/${payment.userId}${payment.meetupId == null ? '' : '?meetup_id=${Uri.encodeQueryComponent(payment.meetupId!)}'}'));

  @override
  Future<ApiStatus> addPayment(Payment payment) async => _processResponse(
      await _httpService.postData('api/payments/', payment.toJson()));

  @override
  Future<ApiStatus> deletePayment(Payment payment) async => _processResponse(
      await _httpService.deleteData('api/payments/${payment.paymentId}', null));

  @override
  Future<ApiStatus> createPaymentIntent(PaymentIntentRequest request) async =>
      _processResponse(await _httpService.postData(
          'api/payment/create-intent', request.toJson()));

  // <============================ Applications =======================>

  @override
  Future<ApiStatus> getApplications() async =>
      _processResponse(await _httpService.getData('api/applications/'));

  @override
  Future<ApiStatus> getUserApplicationBYId(
          ApplicationModel application) async =>
      _processResponse(await _httpService
          .getData('api/applications/${application.applicationId}'));

  @override
  Future<ApiStatus> getUserApplicationBYUserId(
          ApplicationModel application) async =>
      _processResponse(await _httpService.getData(
          'api/applications/user/${application.userId}${application.meetupId == null ? '' : '?meetup_id=${Uri.encodeQueryComponent(application.meetupId!)}'}'));

  @override
  Future<ApiStatus> addApplication(ApplicationModel application) async =>
      _processResponse(await _httpService.postData(
          'api/applications/', application.toJson()));

  @override
  Future<ApiStatus> updateApplication(ApplicationModel application) async =>
      _processResponse(await _httpService.putData(
          'api/applications/${application.applicationId}',
          application.toJson()));

  @override
  Future<ApiStatus> deleteApplication(ApplicationModel application) async =>
      _processResponse(await _httpService.deleteData(
          'api/applications/${application.applicationId}', null));

  // <============================ Chat Initiation & Security =======================>

  @override
  Future<ApiStatus> initiateChat(String petId,
          {String? adopterId, String? otherUserId}) async =>
      _processResponse(await _httpService.postData('api/chat/initiate', {
        'petId': petId,
        if (adopterId != null && adopterId.trim().isNotEmpty)
          'adopterId': adopterId.trim(),
        if (otherUserId != null && otherUserId.trim().isNotEmpty)
          'otherUserId': otherUserId.trim(),
      }));

  @override
  Future<ApiStatus> reportUser({
    required String reportedUserId,
    required String reason,
    String? details,
    String? petId,
  }) async =>
      _processResponse(await _httpService.postData('api/messages/report', {
        'reported_user_id': reportedUserId,
        'reason': reason,
        if (details != null && details.isNotEmpty) 'details': details,
        if (petId != null && petId.isNotEmpty) 'pet_id': petId,
      }));

  @override
  Future<ApiStatus> blockUser(String blockedUserId) async =>
      _processResponse(await _httpService.postData('api/messages/block', {
        'blocked_user_id': blockedUserId,
      }));

  // <============================ Formal Adoption Applications =======================>

  @override
  Future<ApiStatus> applyForAdoption({
    required String petId,
    required String profession,
    required String reason,
    String? experience,
    String? livingEnvironment,
    double? compatibilityScore,
    Map<String, dynamic>? compatibilityBreakdown,
  }) async =>
      _processResponse(await _httpService.postData('api/adoptions/apply', {
        'pet_id': petId,
        'profession': profession,
        'reason': reason,
        if (experience != null && experience.isNotEmpty) 'experience': experience,
        if (livingEnvironment != null && livingEnvironment.isNotEmpty)
          'living_environment': livingEnvironment,
        if (compatibilityScore != null) 'compatibility_score': compatibilityScore,
        if (compatibilityBreakdown != null)
          'compatibility_breakdown': compatibilityBreakdown,
      }));

  @override
  Future<ApiStatus> getAdoptionApplications({bool allScopes = false}) async =>
      _processResponse(await _httpService.getData(
          'api/adoptions/applications${allScopes ? '?scope=all' : ''}'));

  @override
  Future<ApiStatus> unhideConversation({
    required String otherUserId,
    String? petId,
  }) async =>
      _processResponse(await _httpService.postData(
        'api/messages/conversations/unhide',
        {
          'other_user_id': otherUserId,
          if (petId != null && petId.trim().isNotEmpty) 'pet_id': petId.trim(),
        },
      ));

  @override
  Future<ApiStatus> getAdoptionApplicationForPet(
    String petId, {
    String? otherUserId,
  }) async {
    final trimmedOther = otherUserId?.trim() ?? '';
    final query = trimmedOther.isNotEmpty
        ? '?other_user_id=${Uri.encodeQueryComponent(trimmedOther)}'
        : '';
    return _processResponse(
      await _httpService.getData('api/adoptions/for-pet/$petId$query'),
    );
  }

  @override
  Future<ApiStatus> reviewAdoptionApplication(
    String applicationId, {
    required String status,
    String? reason,
  }) async =>
      _processResponse(await _httpService.postData(
        'api/adoptions/application/$applicationId/review',
        {
          'status': status,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      ));

  @override
  Future<ApiStatus> withdrawAdoptionApplication(String applicationId) async =>
      _processResponse(await _httpService.postData(
        'api/adoptions/application/$applicationId/withdraw',
        {},
      ));

  @override
  Future<ApiStatus> updateUserTrustStatus(
    String userId, {
    required String trustStatus,
    String? reason,
  }) async =>
      _processResponse(await _httpService.patchData(
        'api/admin/users/$userId/trust-status',
        {
          'trust_status': trustStatus,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      ));

  @override
  Future<ApiStatus> getUserProfileById(String userId) async =>
      _processResponse(await _httpService.getData('api/users/profile/$userId'));

  // <============================ Favourite Requests =======================>

  @override
  Future<ApiStatus> getFavourite(Favourite favourite) async => _processResponse(
      await _httpService.getData('api/favourite/user/${favourite.userId}'));

  @override
  Future<ApiStatus> addFavourite(Favourite favourite) async => _processResponse(
      await _httpService.postData('api/favourite/', favourite.toJson()));

  @override
  Future<ApiStatus> deleteFavourite(Favourite favourite) async =>
      _processResponse(await _httpService.deleteData(
          favourite.favouriteId != null
              ? 'api/favourite/${favourite.favouriteId}'
              : 'api/favourite/pet/${favourite.petId}',
          null));
}

abstract class IAPIService {
  Future<ApiStatus> createPaymentIntent(PaymentIntentRequest request);
  Future<ApiStatus> uploadSecureMeetupImages(ProofImages image);
  Future<ApiStatus> uploadProfileImage(String filePath, String userId);
  Future<ApiStatus> uploadCnicImage(String filePath, String userId);
  Future<ApiStatus> uploadCnicBackImage(String filePath, String userId);
  Future<ApiStatus> uploadBillImage(String filePath, String userId);
  Future<ApiStatus> uploadPetImage(String filePath, String petId);
  Future<ApiStatus> getVaccines();
  Future<ApiStatus> addVaccine(AddInBulk vaccine);
  Future<ApiStatus> addVaccineBulk(AddInBulk vaccines);
  Future<ApiStatus> updateVaccine(Vaccine vaccine);
  Future<ApiStatus> deleteVaccine(SingleVaccine vaccine);
  Future<ApiStatus> getDiseases();
  Future<ApiStatus> addDisease(AddInBulk disease);
  Future<ApiStatus> addDiseasesBulk(AddInBulk diseases);
  Future<ApiStatus> updateDisease(Disease disease);
  Future<ApiStatus> deleteDisease(SingleDisease disease);
  Future<ApiStatus> getDisability();
  Future<ApiStatus> addDisability(AddInBulk disability);
  Future<ApiStatus> addDisabilityBulk(AddInBulk disability);
  Future<ApiStatus> updateDisability(Disability disability);
  Future<ApiStatus> deleteDisability(SingleDisability disability);
  Future<ApiStatus> addMeetup(Meetup meetup);
  Future<ApiStatus> deleteMeetup(Meetup meetup);
  Future<ApiStatus> completeMeetup(String meetupId);
  Future<ApiStatus> respondToMeetup(
    String meetupId, {
    required String action,
    String? proposedTime,
    String? rescheduleNote,
  });
  Future<ApiStatus> updateMeetup(Meetup meetup);
  Future<ApiStatus> getMeetups();
  Future<ApiStatus> getMeetupsById(Meetup meetup);
  Future<ApiStatus> getMeetupsByUserId(Meetup meetup);
  Future<ApiStatus> getMeetupsBetweenUserId(Meetup meetup);
  Future<ApiStatus> getMeetupsByPetId(Meetup meetup);
  Future<ApiStatus> addMeetupVerification(MeetupVerification meetup);
  Future<ApiStatus> deleteMeetupVerification(MeetupVerification meetup);
  Future<ApiStatus> getMeetupVerificationById(MeetupVerification meetup);
  Future<ApiStatus> updateMeetupVerification(MeetupVerification meetup);
  Future<ApiStatus> getMeetupVerifications();
  Future<ApiStatus> addUserVerification(UserVerification user);
  Future<ApiStatus> deleteUserVerification(UserVerification user);
  Future<ApiStatus> getUserVerificationByUserId(UserVerification user);
  Future<ApiStatus> getUserVerificationById(UserVerification user);
  Future<ApiStatus> updateUserVerification(UserVerification user);
  Future<ApiStatus> getUserVerifications();
  Future<ApiStatus> addSecureMeetup(SecureMeetup secure);
  Future<ApiStatus> deleteSecureMeetup(SecureMeetup meetup);
  Future<ApiStatus> updateSecureMeetup(SecureMeetup secure);
  Future<ApiStatus> confirmSecureMeetup(Map<String, dynamic> payload);
  Future<ApiStatus> getSecureMeetups();
  Future<ApiStatus> getSecureMeetupsByMeetupID(SecureMeetup meetup);
  Future<ApiStatus> addPayment(Payment payment);
  Future<ApiStatus> deletePayment(Payment payment);
  Future<ApiStatus> getUserPaymentByUserId(Payment payment);
  Future<ApiStatus> getUserPaymentByPaymentId(Payment payment);
  Future<ApiStatus> getPayments();
  Future<ApiStatus> addApplication(ApplicationModel application);
  Future<ApiStatus> deleteApplication(ApplicationModel application);
  Future<ApiStatus> getUserApplicationBYUserId(ApplicationModel application);
  Future<ApiStatus> getUserApplicationBYId(ApplicationModel application);
  Future<ApiStatus> updateApplication(ApplicationModel application);
  Future<ApiStatus> getApplications();
  Future<ApiStatus> addFavourite(Favourite favourite);
  Future<ApiStatus> deleteFavourite(Favourite favourite);
  Future<ApiStatus> getFavourite(Favourite favourite);
  Future<ApiStatus> getHealth();
  Future<ApiStatus> getHealthById(PetHealthInfo health);
  Future<ApiStatus> deleteHealth(PetHealthInfo health);
  Future<ApiStatus> updateHealth(HealthInfoModel health);
  Future<ApiStatus> addHealthInfo(HealthInfoModel health);
  Future<ApiStatus> getHealthByPetId(SinglePet pet);
  Future<ApiStatus> getPets({double? lat, double? lng});
  Future<ApiStatus> getPetById(SinglePet pet);
  Future<ApiStatus> getPetsByAnimalId(PetResponse pet);
  Future<ApiStatus> getPetsByBreedId(PetResponse pet);
  Future<ApiStatus> getPetByUserId(SingleUser user);
  Future<ApiStatus> deletePet(SinglePet pet);
  Future<ApiStatus> updatePet(PetResponse pet);
  Future<ApiStatus> addPet(PetRequest pet);
  Future<ApiStatus> addMessage(MessageModel message);
  Future<ApiStatus> getMessages(MessageInfo message, {String? role});
  Future<ApiStatus> getMessagesBetweenUsers(MessageModel message,
      {String? petId, bool markRead = true});
  Future<ApiStatus> markMessagesRead(
      {required String senderId, String? petId});
  Future<ApiStatus> updateMessages(MessageModel message);
  Future<ApiStatus> deleteMessage(MessageModel message);
  Future<ApiStatus> deleteConversation(String otherUserId,
      {String? petId, String? petName});
  Future<ApiStatus> getUserinfo(SingleUser user);
  Future<ApiStatus> getProfile(SingleUser user);
  Future<ApiStatus> getUsers();
  Future<ApiStatus> deleteUser(SingleUser user);
  Future<ApiStatus> updateUser(User user);
  Future<ApiStatus> signUp(SignupRequest signup);
  Future<ApiStatus> checkAvailability({required String email, String? phone});
  Future<ApiStatus> login(LoginRequest login);
  Future<ApiStatus> refreshToken(RefreshTokenRequest token);
  Future<ApiStatus> userInfo(UserInfoRequest userInfo);
  Future<ApiStatus> userInfoById(SingleUser userInfo);
  Future<ApiStatus> getAdopters();
  Future<ApiStatus> addAdopter(AddAdopter adopter);
  Future<ApiStatus> deleteAdopter(SingleUser user);
  Future<ApiStatus> updateAdopter(UserProfile user);
  Future<ApiStatus> resetPassword(LoginRequest login);
  Future<ApiStatus> forgotPassword({required String email});
  Future<ApiStatus> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  });
  Future<ApiStatus> getDonors();
  Future<ApiStatus> addDonor(AddDonor donor);
  Future<ApiStatus> deleteDonor(SingleUser user);
  Future<ApiStatus> updateDonor(UserProfile user);
  Future<ApiStatus> addAnimalBreed(AddAnimalBreed animal);
  Future<ApiStatus> addAnimalBreedBulk(AddAnimalBreed animal);
  Future<ApiStatus> addAnimalType(AddAnimalType animal);
  Future<ApiStatus> addAnimalTypeBulk(AddAnimalType animal);
  Future<ApiStatus> deleteAnimalType(GetAnimal breed);
  Future<ApiStatus> deleteAnimalBreed(BreedType breed);
  Future<ApiStatus> updateAnimalType(UpdateAnimal animal);
  Future<ApiStatus> updateBreed(UpdateBreed animal);
  Future<ApiStatus> getAnimalType();
  Future<ApiStatus> getAnimalBreeds();
  Future<ApiStatus> getAnimalVaccineById(GetAnimal vaccine);
  Future<ApiStatus> getAnimalDiseaseById(GetAnimal disease);
  Future<ApiStatus> getAnimalDisabilityById(GetAnimal disablility);
  Future<ApiStatus> getAnimalBreed(GetAnimal breed);
  Future<ApiStatus> initiateChat(String petId,
      {String? adopterId, String? otherUserId});
  Future<ApiStatus> reportUser({
    required String reportedUserId,
    required String reason,
    String? details,
    String? petId,
  });
  Future<ApiStatus> blockUser(String blockedUserId);
  Future<ApiStatus> applyForAdoption({
    required String petId,
    required String profession,
    required String reason,
    String? experience,
    String? livingEnvironment,
    double? compatibilityScore,
    Map<String, dynamic>? compatibilityBreakdown,
  });
  Future<ApiStatus> getAdoptionApplications({bool allScopes = false});
  Future<ApiStatus> unhideConversation({
    required String otherUserId,
    String? petId,
  });
  Future<ApiStatus> getAdoptionApplicationForPet(
    String petId, {
    String? otherUserId,
  });
  Future<ApiStatus> reviewAdoptionApplication(
    String applicationId, {
    required String status,
    String? reason,
  });
  Future<ApiStatus> withdrawAdoptionApplication(String applicationId);
  Future<ApiStatus> updateUserTrustStatus(
    String userId, {
    required String trustStatus,
    String? reason,
  });
  Future<ApiStatus> getUserProfileById(String userId);
}
