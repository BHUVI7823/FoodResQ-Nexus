import 'package:flutter/material.dart';

import 'admin/admin_dashboard_screen.dart';
import 'donor/donor_dashboard_screen.dart';
import 'login_screen.dart';
import 'recipient/recipient_dashboard_screen.dart';
import 'volunteer/volunteer_dashboard_screen.dart';

class RoleDashboardRouter {
  static Widget screenForRole(String? role) {
    switch (role) {
      case 'donor':
        return const DonorDashboardScreen();
      case 'recipient':
        return const RecipientDashboardScreen();
      case 'volunteer':
        return const VolunteerDashboardScreen();
      case 'admin':
        return const AdminDashboardScreen();
      default:
        return const LoginScreen();
    }
  }
}
