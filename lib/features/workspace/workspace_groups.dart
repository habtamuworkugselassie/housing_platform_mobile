import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../bids/screens/my_bids_screen.dart';
import '../orders/screens/my_orders_screen.dart';
import '../orders/screens/my_quotes_screen.dart';
import '../purchase/screens/my_purchase_orders_screen.dart';
import 'banking/banking_dashboard_screen.dart';
import 'banking/loan_applications_screen.dart';
import 'company/company_members_screen.dart';
import 'company/company_profile_screen.dart';
import 'construction/inventory_screen.dart';
import 'construction/material_orders_screen.dart';
import 'construction/my_invitations_screen.dart';
import 'construction/my_tasks_screen.dart';
import 'construction/projects_screen.dart';
import 'properties/agent_messages_screen.dart';
import 'properties/company_buildings_screen.dart';
import 'properties/my_properties_screen.dart';
import 'properties/property_form_screen.dart';
import 'properties/received_purchase_orders_screen.dart';
import 'screens/enquiries_screen.dart';
import 'screens/seller_listings_screen.dart';
import 'screens/seller_orders_screen.dart';
import 'screens/seller_quotes_screen.dart';
import 'supply/supplier_dashboard_screen.dart';
import 'tenders/developer_tenders_screen.dart';
import 'tenders/tender_alerts_screen.dart';
import 'workspace_access.dart';

/// One screen of the company workspace, as a tile on its home.
class WorkspaceItem {
  final String id;
  final String title;

  /// One line under the title: what the screen is for.
  final String description;
  final IconData icon;

  /// Whether this account may open it, on top of its group's rule. Defaults to always.
  final bool Function(WorkspaceAccess access) visible;
  final WidgetBuilder builder;

  const WorkspaceItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.builder,
    this.visible = _always,
  });

  static bool _always(WorkspaceAccess _) => true;
}

/// A group of workspace screens (Sell, Tenders, Construction, ...).
class WorkspaceGroup {
  final String id;
  final String Function(WorkspaceAccess access) title;
  final IconData icon;
  final bool Function(WorkspaceAccess access) visible;

  /// The screens built so far. A group with none, or none this account may open, is not shown.
  final List<WorkspaceItem> items;

  const WorkspaceGroup({required this.id, required this.title, required this.icon, required this.visible, required this.items});
}

/// THE registry of the company workspace: every group the website's workspace has, in the
/// website's order, with the website's visibility rules (`workspace_access.dart`).
///
/// To add a screen, add a [WorkspaceItem] to its group's `items` below, with its own `visible`
/// rule when the website has one (for example `(a) => a.realtor` for "My tenders"). Groups whose
/// screens are not built yet are listed with no items, so they are already decided by the same
/// rules and appear as soon as an item is added.
final List<WorkspaceGroup> workspaceGroups = [
  WorkspaceGroup(
    id: 'properties',
    title: (_) => 'Properties',
    icon: LucideIcons.house,
    visible: (a) => a.showProperties,
    // Not built: agents, sponsorship applications, credit offers and property documents (website).
    items: [
      WorkspaceItem(
        id: 'propertiesHome',
        title: 'My properties',
        description: "Your company's listed properties.",
        icon: LucideIcons.house,
        builder: (_) => const MyPropertiesScreen(),
      ),
      WorkspaceItem(
        id: 'submitProperty',
        title: 'Submit a property',
        description: 'List a new property.',
        icon: LucideIcons.housePlus,
        visible: (a) => !a.pending,
        builder: (_) => const PropertyFormScreen(),
      ),
      WorkspaceItem(
        id: 'buildings',
        title: 'Buildings',
        description: 'Buildings and projects you manage.',
        icon: LucideIcons.building2,
        builder: (_) => const CompanyBuildingsScreen(),
      ),
      WorkspaceItem(
        id: 'messages',
        title: 'Messages',
        description: 'Conversations with buyers.',
        icon: LucideIcons.messageCircle,
        builder: (_) => const AgentMessagesScreen(),
      ),
      WorkspaceItem(
        id: 'purchaseOrdersReceived',
        title: 'Purchase orders received',
        description: "Buyers' reservations and purchase orders on your properties.",
        icon: LucideIcons.receiptText,
        builder: (_) => const ReceivedPurchaseOrdersScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'sell',
    title: (a) => a.sellGroupTitle,
    icon: LucideIcons.store,
    visible: (a) => a.showSell,
    items: [
      WorkspaceItem(
        id: 'listings',
        title: 'My products and services',
        description: 'Products and services you offer on the marketplace.',
        icon: LucideIcons.tag,
        builder: (_) => const SellerListingsScreen(),
      ),
      WorkspaceItem(
        id: 'quotes',
        title: 'Quote requests',
        description: 'Price requests from buyers waiting for your answer.',
        icon: LucideIcons.fileText,
        builder: (_) => const SellerQuotesScreen(),
      ),
      WorkspaceItem(
        id: 'orders',
        title: 'Orders',
        description: 'Orders to accept, confirm and dispatch.',
        icon: LucideIcons.shoppingBag,
        visible: (a) => a.showSellerOrders,
        builder: (_) => const SellerOrdersScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'tenders',
    title: (_) => 'Tenders',
    icon: LucideIcons.gavel,
    visible: (a) => a.showTenders,
    items: [
      WorkspaceItem(
        id: 'myTenders',
        title: 'My tenders',
        description: 'Post tenders, follow invitations and bids, evaluate and award.',
        icon: LucideIcons.gavel,
        visible: (a) => a.realtor,
        builder: (_) => const DeveloperTendersScreen(),
      ),
      WorkspaceItem(
        id: 'myBids',
        title: 'My bids',
        description: 'Tenders you were invited to and the bids you made.',
        icon: LucideIcons.fileSignature,
        visible: (a) => a.bidder,
        builder: (_) => const MyBidsScreen(),
      ),
      WorkspaceItem(
        id: 'tenderAlerts',
        title: 'Tender alerts',
        description: 'Which tenders you are invited to automatically.',
        icon: LucideIcons.bellRing,
        visible: (a) => a.bidder,
        builder: (_) => const TenderAlertsScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'construction',
    title: (_) => 'Construction',
    icon: LucideIcons.hardHat,
    // Anyone may be invited to another company's project (a subcontractor, a consultant, the
    // client), so the group is there for every account; the builder's own entries are not.
    visible: (a) => !a.isAdmin,
    // Not built yet: the construction dashboard (visible: realtor), bill of quantities, material usage.
    items: [
      WorkspaceItem(
        id: 'projects',
        title: 'Projects',
        description: 'Construction projects, their phases and progress.',
        icon: LucideIcons.hardHat,
        visible: (a) => a.showConstruction,
        builder: (_) => const ConstructionProjectsScreen(),
      ),
      WorkspaceItem(
        id: 'myTasks',
        title: 'My tasks',
        description: 'The tasks given to you in every project.',
        icon: LucideIcons.listChecks,
        builder: (_) => const MyTasksScreen(),
      ),
      WorkspaceItem(
        id: 'constructionInvitations',
        title: 'Projects shared with me',
        description: 'Projects of other companies you are invited to.',
        icon: LucideIcons.share2,
        builder: (_) => const MyInvitationsScreen(),
      ),
      WorkspaceItem(
        id: 'materialOrders',
        title: 'Material orders',
        description: 'Orders for building materials and their delivery.',
        icon: LucideIcons.truck,
        visible: (a) => a.showConstruction && (a.realtor || a.supplier),
        builder: (_) => const MaterialOrdersScreen(),
      ),
      WorkspaceItem(
        id: 'inventory',
        title: 'Inventory',
        description: 'Materials in stock, with low stock highlighted.',
        icon: LucideIcons.boxes,
        visible: (a) => a.showConstruction && (a.realtor || a.supplier),
        builder: (_) => const MaterialInventoryScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'supply',
    title: (_) => 'Supply',
    icon: LucideIcons.truck,
    visible: (a) => a.showSupply,
    items: [
      WorkspaceItem(
        id: 'supplier',
        title: 'Supplier dashboard',
        description: 'Your material orders, revenue and stock at a glance.',
        icon: LucideIcons.truck,
        builder: (_) => const SupplierDashboardScreen(),
      ),
      WorkspaceItem(
        id: 'supplyOrders',
        title: 'Material orders',
        description: 'Material orders sent to you.',
        icon: LucideIcons.inbox,
        builder: (_) => const MaterialOrdersScreen(),
      ),
      WorkspaceItem(
        id: 'supplyInventory',
        title: 'Inventory',
        description: 'Materials in stock, with low stock highlighted.',
        icon: LucideIcons.boxes,
        builder: (_) => const MaterialInventoryScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'banking',
    title: (_) => 'Banking',
    icon: LucideIcons.landmark,
    visible: (a) => a.showBanking,
    // Credit products and financing offers open from the dashboard, as on the website.
    items: [
      WorkspaceItem(
        id: 'banking',
        title: 'Banking dashboard',
        description: 'Your bank, its credit products and financing offers.',
        icon: LucideIcons.landmark,
        builder: (_) => const BankingDashboardScreen(),
      ),
      WorkspaceItem(
        id: 'loanApplications',
        title: 'Loan applications',
        description: 'Review, approve or reject loan applications.',
        icon: LucideIcons.fileCheck,
        builder: (_) => const LoanApplicationsScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'buy',
    title: (_) => 'Buy',
    icon: LucideIcons.shoppingCart,
    visible: (a) => a.showBuy,
    // Loans (visible: buyer) is not built yet.
    items: [
      WorkspaceItem(
        id: 'myOrders',
        title: 'My orders',
        description: 'Products you ordered and their status.',
        icon: LucideIcons.package,
        builder: (_) => const MyOrdersScreen(),
      ),
      WorkspaceItem(
        id: 'myEnquiries',
        title: 'My enquiries',
        description: 'What you asked companies about.',
        icon: LucideIcons.mailCheck,
        builder: (_) => const EnquiriesScreen(mine: true),
      ),
      WorkspaceItem(
        id: 'myQuotes',
        title: 'My quotes',
        description: 'Prices you asked sellers for.',
        icon: LucideIcons.messagesSquare,
        builder: (_) => const MyQuotesScreen(),
      ),
      WorkspaceItem(
        id: 'purchases',
        title: 'My purchase orders',
        description: 'Property purchase orders and reservations.',
        icon: LucideIcons.fileSignature,
        visible: (a) => a.buyer,
        builder: (_) => const MyPurchaseOrdersScreen(),
      ),
    ],
  ),
  WorkspaceGroup(
    id: 'company',
    title: (_) => 'Company',
    icon: LucideIcons.badgeCheck,
    visible: (a) => a.showCompany,
    items: [
      WorkspaceItem(
        id: 'companyProfile',
        title: 'Company profile',
        description: 'Logo, description, photos and expo reservations.',
        icon: LucideIcons.building2,
        builder: (_) => const CompanyProfileScreen(),
      ),
      WorkspaceItem(
        id: 'members',
        title: 'Team members',
        description: 'Approve people who ask to join your company.',
        icon: LucideIcons.users,
        builder: (_) => const CompanyMembersScreen(),
      ),
      WorkspaceItem(
        id: 'enquiries',
        title: 'Enquiries',
        description: 'What people asked from your pages, and how to reply.',
        icon: LucideIcons.mailQuestion,
        builder: (_) => const EnquiriesScreen(),
      ),
      WorkspaceItem(
        id: 'reviews',
        title: 'Reviews',
        description: 'What customers wrote about your company and properties.',
        icon: LucideIcons.star,
        builder: (_) => const ReceivedReviewsScreen(),
      ),
    ],
  ),
];

/// The groups this account sees, each with only the items it may open; empty groups dropped.
List<WorkspaceGroup> visibleWorkspaceGroups(WorkspaceAccess access, [List<WorkspaceGroup>? groups]) => [
      for (final g in groups ?? workspaceGroups)
        if (g.visible(access))
          WorkspaceGroup(
            id: g.id,
            title: g.title,
            icon: g.icon,
            visible: g.visible,
            items: [for (final i in g.items) if (i.visible(access)) i],
          ),
    ].where((g) => g.items.isNotEmpty).toList();
