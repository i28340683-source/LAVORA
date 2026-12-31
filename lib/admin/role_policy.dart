/// Central role and capability vocabulary for LAVORA's administration area.
///
/// IMPORTANT: This is a client-side policy helper only. It must never be used
/// as the sole authorization check for Firestore writes or sensitive actions.
/// The same rules must be enforced by trusted backend code / Firestore rules.
enum LavoraRole {
  owner,
  superAdmin,
  deputyAdmin,
  admin,
  bd,
  customerService,
  manager,
  user,
}

enum LavoraCapability {
  viewAdministration,
  manageSuperAdmins,
  manageAdmins,
  manageBdTeam,
  manageCustomerService,
  promoteUsers,
  manageOfficialBadges,
  manageCustomerServiceBadge,
  manageFrames,
  manageBackgrounds,
  manageVip,
  viewSupportRequests,
}

class LavoraRolePolicy {
  const LavoraRolePolicy._();

  static const Map<LavoraRole, Set<LavoraCapability>> _capabilities = {
    LavoraRole.owner: {
      LavoraCapability.viewAdministration,
      LavoraCapability.manageSuperAdmins,
      LavoraCapability.manageAdmins,
      LavoraCapability.manageBdTeam,
      LavoraCapability.manageCustomerService,
      LavoraCapability.promoteUsers,
      LavoraCapability.manageOfficialBadges,
      LavoraCapability.manageCustomerServiceBadge,
      LavoraCapability.manageFrames,
      LavoraCapability.manageBackgrounds,
      LavoraCapability.manageVip,
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.superAdmin: {
      LavoraCapability.viewAdministration,
      LavoraCapability.manageAdmins,
      LavoraCapability.manageBdTeam,
      LavoraCapability.manageCustomerService,
      LavoraCapability.promoteUsers,
      LavoraCapability.manageOfficialBadges,
      LavoraCapability.manageCustomerServiceBadge,
      LavoraCapability.manageFrames,
      LavoraCapability.manageBackgrounds,
      LavoraCapability.manageVip,
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.deputyAdmin: {
      LavoraCapability.viewAdministration,
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.admin: {
      LavoraCapability.viewAdministration,
      LavoraCapability.manageBdTeam,
      LavoraCapability.promoteUsers,
      LavoraCapability.manageOfficialBadges,
      LavoraCapability.manageFrames,
      LavoraCapability.manageBackgrounds,
      LavoraCapability.manageVip,
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.bd: {
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.customerService: {
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.manager: {
      LavoraCapability.viewAdministration,
      LavoraCapability.viewSupportRequests,
    },
    LavoraRole.user: {},
  };

  static bool can(
    LavoraRole role,
    LavoraCapability capability,
  ) {
    return _capabilities[role]?.contains(capability) ?? false;
  }

  /// Client-side convenience only; ownership is bootstrapped manually and
  /// cannot be granted or changed through the role-management callable.
  static bool canGrantRole({
    required LavoraRole actor,
    required LavoraRole target,
  }) {
    if (target == LavoraRole.owner) return false;
    if (actor == LavoraRole.owner) return true;

    if (actor == LavoraRole.superAdmin) {
      return target == LavoraRole.admin ||
          target == LavoraRole.bd ||
          target == LavoraRole.customerService ||
          target == LavoraRole.manager ||
          target == LavoraRole.user;
    }

    if (actor == LavoraRole.deputyAdmin) {
      return target == LavoraRole.bd ||
          target == LavoraRole.customerService ||
          target == LavoraRole.manager ||
          target == LavoraRole.user;
    }

    if (actor == LavoraRole.admin) {
      return target == LavoraRole.bd || target == LavoraRole.user;
    }

    return false;
  }

  static String label(LavoraRole role) {
    switch (role) {
      case LavoraRole.owner:
        return 'صاحب التطبيق';
      case LavoraRole.superAdmin:
        return 'Super Admin';
      case LavoraRole.deputyAdmin:
        return 'نائب المدير العام';
      case LavoraRole.admin:
        return 'Admin';
      case LavoraRole.bd:
        return 'BD';
      case LavoraRole.customerService:
        return 'خدمة العملاء';
      case LavoraRole.manager:
        return 'Manager - مدير مساعد';
      case LavoraRole.user:
        return 'مستخدم';
    }
  }
}
