import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The company types of the Directory, the same eight the web lists under `/directory`.
class DirectoryCategory {
  final String type;
  final String label;
  final IconData icon;
  const DirectoryCategory(this.type, this.label, this.icon);
}

const List<DirectoryCategory> directoryCategories = [
  DirectoryCategory('REAL_ESTATE_COMPANY', 'Real-estate developers', LucideIcons.building2),
  DirectoryCategory('BANK', 'Banks', LucideIcons.landmark),
  DirectoryCategory('INSURANCE', 'Insurance', LucideIcons.shield),
  DirectoryCategory('CONTRACTOR', 'Contractors', LucideIcons.hammer),
  DirectoryCategory('CONSULTANT_ARCHITECT', 'Consultants & architects', LucideIcons.pencilRuler),
  DirectoryCategory('SUPPLIER', 'Construction material suppliers', LucideIcons.package),
  DirectoryCategory('FINISHING_CONTRACTOR', 'Finishing work', LucideIcons.paintbrush),
  DirectoryCategory('MEDIA_COMPANY', 'Media companies', LucideIcons.megaphone),
];

/// The portal role a company's staff sign in with, by company type (the website's `portalRoleOf`
/// and the backend's `OrganizationRoles`): real estate -> REALTOR, a bank -> BANKER, every other
/// company -> SUPPLIER.
String portalRoleForType(String type) =>
    type == 'REAL_ESTATE_COMPANY' ? 'REALTOR' : type == 'BANK' ? 'BANKER' : 'SUPPLIER';

/// The company types an account with this role can run or join (the website's `companyTypesForRole`).
List<String> companyTypesForRole(String role) =>
    directoryCategories.where((c) => portalRoleForType(c.type) == role).map((c) => c.type).toList();
