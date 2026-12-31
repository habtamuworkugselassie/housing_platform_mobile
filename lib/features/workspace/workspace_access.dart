/// Who may see what in the company workspace: the same rules as the website's
/// `workspaceSections.js`. Roles decide what an account can open; the organization type decides
/// how it is grouped and named. Pure, so it is tested on its own.
library;

/// The organization "kind" that decides grouping and the overview's content.
enum PortalKind { developer, supplier, builder, bank, insurance, media, other, none }

/// Organization type (`REAL_ESTATE_COMPANY`, `SUPPLIER`, ...) to its portal kind.
PortalKind portalKind(String? orgType) {
  switch (orgType) {
    case 'REAL_ESTATE_COMPANY':
    case 'DEVELOPER':
      return PortalKind.developer;
    case 'SUPPLIER':
      return PortalKind.supplier;
    case 'CONTRACTOR':
    case 'FINISHING_CONTRACTOR':
    case 'CONSULTANT_ARCHITECT':
      return PortalKind.builder;
    case 'BANK':
      return PortalKind.bank;
    case 'INSURANCE':
      return PortalKind.insurance;
    case 'MEDIA_COMPANY':
      return PortalKind.media;
    default:
      return orgType == null || orgType.isEmpty ? PortalKind.none : PortalKind.other;
  }
}

class WorkspaceAccess {
  /// Upper-case role names (BUYER, SUPPLIER, REALTOR, BANKER, ADMIN, ...).
  final Set<String> roles;

  /// Platform staff: the workspace shows them nothing (they have the admin portal on the web).
  final bool isAdmin;

  /// The account manages an organization.
  final bool hasOrganization;

  /// The organization's type, or null when there is none or it is unknown.
  final String? orgType;

  /// Waiting for a company admin to approve the account's join request: read-only, so no screen
  /// that only creates is offered.
  final bool pending;

  WorkspaceAccess({Iterable<String> roles = const [], bool isAdmin = false, this.hasOrganization = false, this.orgType, this.pending = false})
      : roles = roles.map((r) => r.toUpperCase()).toSet(),
        isAdmin = isAdmin || roles.any((r) => const {'ADMIN', 'SUPER_ADMIN'}.contains(r.toUpperCase()));

  bool hasRole(String role) => roles.contains(role.toUpperCase());

  bool get realtor => hasRole('REALTOR');
  bool get supplier => hasRole('SUPPLIER');
  bool get buyer => hasRole('BUYER');
  bool get banker => hasRole('BANKER');
  bool get seller => supplier || realtor;
  bool get org => hasOrganization;

  PortalKind get kind => portalKind(orgType);

  /// Without a known type, fall back to what the roles imply.
  bool get developer => kind == PortalKind.developer || (kind == PortalKind.none && realtor);
  bool get builder => kind == PortalKind.builder;
  bool get supplyKind => kind == PortalKind.supplier || (kind == PortalKind.none && supplier && !realtor);

  /// Builders, insurers and media companies sell services: their "Sell" group is "Services",
  /// and it has no product orders.
  bool get servicesLabel => builder || kind == PortalKind.insurance || kind == PortalKind.media;

  /// Bids on tenders: a company that is not a bank.
  bool get bidder => org && !banker && !isAdmin;

  /// Whether the account menu offers "Company workspace": a company, or a selling or banking role.
  bool get canOpenWorkspace => !isAdmin && (org || seller || banker);

  // Group rules, one per group of the website's workspace.
  bool get showProperties => realtor && !isAdmin;
  bool get showSell => seller && !isAdmin;
  bool get showTenders => !isAdmin && (realtor || (org && !banker));
  bool get showConstruction => !isAdmin && (developer || builder);
  bool get showSupply => supplier && supplyKind && !isAdmin;
  bool get showBanking => banker && !isAdmin;
  bool get showBuy => !isAdmin;
  bool get showCompany => org && !isAdmin;

  /// Product orders are for sellers of goods, not of services.
  bool get showSellerOrders => showSell && !servicesLabel;

  String get sellGroupTitle => servicesLabel ? 'Services' : 'Sell';
}
