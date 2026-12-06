import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:netpospricechecker/core/utils/provisioning_setup.dart';
import 'package:netpospricechecker/core/utils/shop_connection_service.dart';
import 'package:netpospricechecker/view/widgets/price_checker_startup.dart';
import 'package:netpospricechecker/view/widgets/kiosk_admin_access.dart';
import 'package:hive_flutter/adapters.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/routes_manager.dart';
import 'package:netpospricechecker/view/navigation_check.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:netpospricechecker/view_models/user_validation_view_model.dart';
import 'package:provider/provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final connection = ShopConnectionService(saveUrl: (url) async {
    if (!Hive.isBoxOpen(HiveBoxes.urlBox)) {
      throw StateError('Saved settings are still loading.');
    }
    final box = Hive.box(HiveBoxes.urlBox);
    await box.put(HiveBoxes.urlBoxKey, url);
    await box.flush();
  });
  const MethodChannel('networld/shop_connection')
      .setMethodCallHandler((call) async {
    final values = Map<String, dynamic>.from(call.arguments as Map? ?? {});
    if (call.method == 'test') return connection.test(values);
    if (call.method == 'save') return connection.save(values);
    throw MissingPluginException();
  });
  runApp(const RestartWidget(
      child:
          PriceCheckerStartup(initialize: _initializeStorage, child: MyApp())));
}

Future<void> _initializeStorage() async {
  await Hive.initFlutter();
  await Hive.openBox(HiveBoxes.authenticationBox);
  await Hive.openBox(HiveBoxes.urlBox);
  await Hive.openBox<String>(HiveBoxes.expiryDateBox);
  if (Platform.isAndroid) {
    await ProvisioningSetup(
      checkShop: UserValidationViewModel().checkShopBaseUri,
      saveConfiguration: (url) async {
        final urlBox = Hive.box(HiveBoxes.urlBox);
        final authBox = Hive.box(HiveBoxes.authenticationBox);
        await urlBox.put(HiveBoxes.urlBoxKey, url.toString());
        await authBox.put(HiveBoxes.isConfiguredKey, true);
        await urlBox.flush();
        await authBox.flush();
      },
    ).applyPending();
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => UserValidationViewModel(),
        ),
        ChangeNotifierProvider(
          create: (_) => PriceCheckerViewModel(),
        )
      ],
      child: MaterialApp(
        builder: (context, child) => KioskAdminAccess(
          child: child ?? const SizedBox.shrink(),
        ),
        //  navigatorKey: navigatorKey,
        title: 'Price Checker',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        debugShowCheckedModeBanner: false,
        // initialRoute: Routes.userValidationScreen,
        home: const NavigationCheck(),
        onGenerateRoute: RouteGenerator.getRoute,
      ),
    );
  }
}
// final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
// void restartApp() async {
//  navigatorKey.currentState?.pushAndRemoveUntil(
//     MaterialPageRoute(builder: (context) => const MyApp()),
//     (route) => false,
//   );
// }

class RestartWidget extends StatefulWidget {
  final Widget child;

  const RestartWidget({Key? key, required this.child}) : super(key: key);

  static void restartApp(BuildContext context) {
    final state = context.findAncestorStateOfType<_RestartWidgetState>();
    state?.restartApp();
  }

  @override
  State<RestartWidget> createState() => _RestartWidgetState();
}

class _RestartWidgetState extends State<RestartWidget> {
  Key key = UniqueKey();

  void restartApp() {
    setState(() {
      key = UniqueKey(); // Completely rebuilds the subtree
    });
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: key, child: widget.child);
  }
}
