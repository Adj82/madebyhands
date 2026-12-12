/// States and union territories of India, for address-entry dropdowns.
///
/// Kept as a flat constant list rather than fetched from anywhere, since this
/// is a fixed, rarely-changing set (unlike product categories, which are
/// admin-managed in Firestore).
const List<String> kIndianStatesAndUnionTerritories = [
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chhattisgarh',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
  'Andaman and Nicobar Islands',
  'Chandigarh',
  'Dadra and Nagar Haveli and Daman and Diu',
  'Delhi',
  'Jammu and Kashmir',
  'Ladakh',
  'Lakshadweep',
  'Puducherry',
];

/// The entry of [kIndianStatesAndUnionTerritories] that [name] refers to,
/// tolerating case, "&" for "and", and older names (Orissa, Pondicherry…).
String? matchIndianState(String? name) {
  String simplify(String value) => value
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[^a-z]'), '');
  final wanted = simplify(name ?? '');
  if (wanted.isEmpty) return null;
  const aliases = {
    'orissa': 'Odisha',
    'pondicherry': 'Puducherry',
    'uttaranchal': 'Uttarakhand',
    'nctofdelhi': 'Delhi',
    'newdelhi': 'Delhi',
    'dadraandnagarhaveli': 'Dadra and Nagar Haveli and Daman and Diu',
    'damananddiu': 'Dadra and Nagar Haveli and Daman and Diu',
    'andamanandnicobar': 'Andaman and Nicobar Islands',
  };
  final alias = aliases[wanted];
  if (alias != null) return alias;
  for (final state in kIndianStatesAndUnionTerritories) {
    if (simplify(state) == wanted) return state;
  }
  return null;
}
