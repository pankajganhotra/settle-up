import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

const introPages = [
  TvcOnboardingPage(
    icon: Icons.groups_rounded,
    title: 'Split with anyone',
    body: 'Make a group for the trip, the flat or the dinner, and add what each person paid.',
  ),
  TvcOnboardingPage(
    icon: Icons.balance_rounded,
    title: 'See who owes whom',
    body: 'Settle Up works out the fewest payments needed so everyone ends even.',
  ),
  TvcOnboardingPage(
    icon: Icons.mail_outline_rounded,
    title: 'Add friends by email',
    body: 'Add someone before they join. When they sign in with that email, their share is theirs.',
  ),
];
