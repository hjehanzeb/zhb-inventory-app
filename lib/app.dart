import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/home/home_screen.dart';
import 'features/inventory/screens/add_product_screen.dart';
import 'features/invoicing/screens/invoice_detail_screen.dart';
import 'features/invoicing/screens/live_invoices_screen.dart';

final routerProvider = Provider<GoRouterAdapter>((ref) => GoRouterAdapter());

class GoRouterAdapter {
  Route<T>? onGenerateRoute<T>(RouteSettings settings) {
    switch (settings.name) {
      case HomeScreen.route:
        return _page(settings, const HomeScreen());
      case LiveInvoicesScreen.route:
        return _page(settings, const LiveInvoicesScreen());
      case AddProductScreen.route:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        return _page(
          settings,
          AddProductScreen(
            initialBarcode: args['barcode'] as String?,
            returnInvoiceId: args['returnInvoiceId'] as String?,
          ),
        );
      case InvoiceDetailScreen.route:
        final id = settings.arguments as String? ?? (settings.arguments?.toString() ?? '');
        return _page(settings, InvoiceDetailScreen(invoiceId: id));
      default:
        return null;
    }
  }

  PageRouteBuilder<T> _page<T extends Object?>(
    RouteSettings settings,
    Widget child,
  ) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => child,
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }
}
