import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/features/workspace/workspace_access.dart';
import 'package:housing_platform_mobile/features/workspace/workspace_groups.dart';

List<String> groupIds(WorkspaceAccess a) => visibleWorkspaceGroups(a).map((g) => g.id).toList();
List<String> itemIds(WorkspaceAccess a, String group) =>
    visibleWorkspaceGroups(a).firstWhere((g) => g.id == group).items.map((i) => i.id).toList();

void main() {
  test('organization types map to the website\'s portal kinds', () {
    expect(portalKind('REAL_ESTATE_COMPANY'), PortalKind.developer);
    expect(portalKind('DEVELOPER'), PortalKind.developer);
    expect(portalKind('SUPPLIER'), PortalKind.supplier);
    for (final t in ['CONTRACTOR', 'FINISHING_CONTRACTOR', 'CONSULTANT_ARCHITECT']) {
      expect(portalKind(t), PortalKind.builder);
    }
    expect(portalKind('BANK'), PortalKind.bank);
    expect(portalKind('INSURANCE'), PortalKind.insurance);
    expect(portalKind('MEDIA_COMPANY'), PortalKind.media);
    expect(portalKind('SOMETHING_NEW'), PortalKind.other);
    expect(portalKind(null), PortalKind.none);
  });

  test('roles are read case-insensitively; sellers are suppliers or realtors', () {
    final a = WorkspaceAccess(roles: ['supplier']);
    expect(a.supplier, isTrue);
    expect(a.seller, isTrue);
    expect(WorkspaceAccess(roles: ['REALTOR']).seller, isTrue);
    expect(WorkspaceAccess(roles: ['BUYER']).seller, isFalse);
  });

  test('the workspace entry: a company, or a selling or banking role; never an admin', () {
    expect(WorkspaceAccess(roles: ['BUYER']).canOpenWorkspace, isFalse);
    expect(WorkspaceAccess(roles: ['BUYER'], hasOrganization: true).canOpenWorkspace, isTrue);
    expect(WorkspaceAccess(roles: ['SUPPLIER']).canOpenWorkspace, isTrue);
    expect(WorkspaceAccess(roles: ['BANKER']).canOpenWorkspace, isTrue);
    expect(WorkspaceAccess(roles: ['SUPPLIER', 'ADMIN'], hasOrganization: true).canOpenWorkspace, isFalse);
    expect(WorkspaceAccess(roles: ['SUPPLIER'], isAdmin: true).canOpenWorkspace, isFalse);
  });

  test('a supplier company sells products: Sell with listings, quotes and orders', () {
    final a = WorkspaceAccess(roles: ['SUPPLIER'], hasOrganization: true, orgType: 'SUPPLIER');
    expect(a.showSell, isTrue);
    expect(a.sellGroupTitle, 'Sell');
    expect(itemIds(a, 'sell'), ['listings', 'quotes', 'orders']);
    expect(a.showSupply, isTrue);
    expect(a.showTenders, isTrue); // bids: a company that is not a bank
    expect(a.showConstruction, isFalse);
    expect(a.showBanking, isFalse);
    expect(a.showCompany, isTrue);
  });

  test('builders, insurers and media companies sell services: "Services", no product orders', () {
    for (final type in ['CONTRACTOR', 'CONSULTANT_ARCHITECT', 'INSURANCE', 'MEDIA_COMPANY']) {
      final a = WorkspaceAccess(roles: ['SUPPLIER'], hasOrganization: true, orgType: type);
      expect(a.sellGroupTitle, 'Services', reason: type);
      expect(itemIds(a, 'sell'), ['listings', 'quotes'], reason: type);
      final sell = visibleWorkspaceGroups(a).firstWhere((g) => g.id == 'sell');
      expect(sell.title(a), 'Services');
    }
    expect(WorkspaceAccess(roles: ['SUPPLIER'], orgType: 'CONTRACTOR').showConstruction, isTrue);
  });

  test('without a known type, the roles decide: a realtor is a developer, a lone supplier is supply', () {
    final realtor = WorkspaceAccess(roles: ['REALTOR']);
    expect(realtor.developer, isTrue);
    expect(realtor.showConstruction, isTrue);
    expect(realtor.showProperties, isTrue);
    expect(realtor.showSupply, isFalse);
    final supplier = WorkspaceAccess(roles: ['SUPPLIER']);
    expect(supplier.supplyKind, isTrue);
    expect(supplier.showSupply, isTrue);
    expect(WorkspaceAccess(roles: ['SUPPLIER', 'REALTOR']).supplyKind, isFalse);
  });

  test('a bank: banking, no tenders and no sell', () {
    final a = WorkspaceAccess(roles: ['BANKER'], hasOrganization: true, orgType: 'BANK');
    expect(a.showBanking, isTrue);
    expect(a.showTenders, isFalse);
    expect(a.showSell, isFalse);
    expect(a.bidder, isFalse);
  });

  test('an admin sees no group at all', () {
    final a = WorkspaceAccess(roles: ['ADMIN', 'SUPPLIER', 'REALTOR', 'BANKER', 'BUYER'], hasOrganization: true, orgType: 'SUPPLIER');
    for (final shown in [a.showProperties, a.showSell, a.showTenders, a.showConstruction, a.showSupply, a.showBanking, a.showBuy, a.showCompany]) {
      expect(shown, isFalse);
    }
    expect(groupIds(a), isEmpty);
  });

  test('groups with nothing built yet are left out; built ones keep the website order', () {
    final supplier = WorkspaceAccess(roles: ['SUPPLIER', 'BUYER'], hasOrganization: true, orgType: 'SUPPLIER');
    expect(groupIds(supplier), ['sell', 'tenders', 'construction', 'supply', 'buy', 'company']);
    // Anyone may be invited to another company's project; the builder's own entries stay the builder's.
    expect(itemIds(supplier, 'construction'), ['myTasks', 'constructionInvitations']);
    expect(itemIds(supplier, 'buy'), ['myOrders', 'myEnquiries', 'myQuotes', 'purchases']);
    // Purchase orders are a buyer's.
    final noBuyerRole = WorkspaceAccess(roles: ['SUPPLIER'], hasOrganization: true, orgType: 'SUPPLIER');
    expect(itemIds(noBuyerRole, 'buy'), ['myOrders', 'myEnquiries', 'myQuotes']);
  });

  test('the registry lists every website group, so later screens only add items', () {
    expect(workspaceGroups.map((g) => g.id), ['properties', 'sell', 'tenders', 'construction', 'supply', 'banking', 'buy', 'company']);
    final extended = [
      for (final g in workspaceGroups)
        g.id == 'tenders'
            ? WorkspaceGroup(id: g.id, title: g.title, icon: g.icon, visible: g.visible, items: [
                WorkspaceItem(
                    id: 'bids', title: 'Bids', description: '', icon: g.icon, visible: (a) => a.org && !a.banker, builder: (_) => throw UnimplementedError()),
              ])
            : g,
    ];
    final company = WorkspaceAccess(roles: ['BUYER'], hasOrganization: true, orgType: 'CONTRACTOR');
    expect(visibleWorkspaceGroups(company, extended).map((g) => g.id), contains('tenders'));
    final bank = WorkspaceAccess(roles: ['BANKER'], hasOrganization: true, orgType: 'BANK');
    expect(visibleWorkspaceGroups(bank, extended).map((g) => g.id), isNot(contains('tenders')));
  });
}
