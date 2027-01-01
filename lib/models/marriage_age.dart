import 'ward_profile.dart';

/// The youngest a bride and a groom may be: the ages for marriage in India.
/// The server has the same in `minAgeFor` in `functions/src/rules.ts`.
const int brideMinAge = 18;
const int groomMinAge = 21;

/// The youngest age for [gender]. [floor] is the admin setting *Minimum age*,
/// which can only raise it.
int minAgeFor(Gender gender, {int floor = brideMinAge}) {
  final int least = gender == Gender.male ? groomMinAge : brideMinAge;
  return floor > least ? floor : least;
}
