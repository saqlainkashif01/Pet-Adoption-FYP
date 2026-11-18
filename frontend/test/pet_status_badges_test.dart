import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/models/response_models/pet_response.dart';

void main() {
  group('PetResponse Status and Live Badges Tests', () {
    test('Correctly parses approved, live, and pending statuses from various types', () {
      // Case 1: Approved + Live (MySQL int is_live: 1, string is_approved: 'Approved')
      final pet1 = PetResponse.fromJson({
        'pet_id': 'pet-1',
        'name': 'Buddy',
        'is_approved': 'Approved',
        'is_live': 1,
        'status': 'available',
      });
      expect(pet1.isApprovedClean, isTrue);
      expect(pet1.isRejectedClean, isFalse);
      expect(pet1.isLive, isTrue);
      expect(pet1.isAdoptedClean, isFalse);

      // Case 2: Pending + Not Live (MySQL int is_live: 0, string is_approved: 'Pending')
      final pet2 = PetResponse.fromJson({
        'pet_id': 'pet-2',
        'name': 'Milo',
        'is_approved': 'Pending',
        'is_live': 0,
        'status': 'available',
      });
      expect(pet2.isApprovedClean, isFalse);
      expect(pet2.isRejectedClean, isFalse);
      expect(pet2.isLive, isFalse);
      expect(pet2.isAdoptedClean, isFalse);

      // Case 3: Rejected
      final pet3 = PetResponse.fromJson({
        'pet_id': 'pet-3',
        'name': 'Rocky',
        'is_approved': 'Rejected',
        'is_live': false,
        'status': 'available',
      });
      expect(pet3.isApprovedClean, isFalse);
      expect(pet3.isRejectedClean, isTrue);
      expect(pet3.isLive, isFalse);

      // Case 4: Adopted pet
      final pet4 = PetResponse.fromJson({
        'pet_id': 'pet-4',
        'name': 'Luna',
        'is_approved': 'Approved',
        'is_live': true,
        'status': 'adopted',
      });
      expect(pet4.isApprovedClean, isTrue);
      expect(pet4.isAdoptedClean, isTrue);
      expect(pet4.isLive, isTrue);

      // Case 5: Boolean is_approved / string is_live edge cases
      final pet5 = PetResponse.fromJson({
        'pet_id': 'pet-5',
        'name': 'Bella',
        'is_approved': 'true',
        'is_live': '1',
      });
      expect(pet5.isApprovedClean, isTrue);
      expect(pet5.isLive, isTrue);
    });
  });
}
