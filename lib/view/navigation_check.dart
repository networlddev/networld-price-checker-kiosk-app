import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/utils/navigation_check_utilty.dart';
import 'package:netpospricechecker/view/price_checker_screen.dart';
import 'package:netpospricechecker/view/shared_folder_config_screen.dart';
import 'package:netpospricechecker/view/user_validation_screen.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:provider/provider.dart';

// class NavigationCheck extends StatefulWidget {
//   const NavigationCheck({super.key});

//   @override
//   State<NavigationCheck> createState() => _NavigationCheckState();
// }

// class _NavigationCheckState extends State<NavigationCheck> {
//   Pages page = Pages.userValidationScreen;
//   // @override
//   // void initState() {
//   //   getImages();
//   //   super.initState();
//   // }

//   // void getImages() {

//   // }

//   @override
//   Widget build(BuildContext context) {
//    // return PriceCheckerScreen();
//    page = NavigationCheckUtility.getNavigationPage();
//     switch (page) {
//       case Pages.priceCheckerScreen:
//         return const PriceCheckerScreen();
//       case Pages.urlScreen:
//         return const SharedFolderConfigScreen();
//       case Pages.userValidationScreen:
//         return UserValidationScreen();
//       default:
//         return UserValidationScreen();
//     }
//   }
// }
class NavigationCheck extends StatefulWidget {
  const NavigationCheck({super.key});

  @override
  State<NavigationCheck> createState() => _NavigationCheckState();
}

class _NavigationCheckState extends State<NavigationCheck> {
  Widget _screen = const Scaffold(
    body: Center(child: CircularProgressIndicator(color: Colors.white)),
  );

  @override
  void initState() {
    super.initState();
    _checkAndNavigate();
  }

  Future<void> _checkAndNavigate() async {

   
    final box = Hive.box(HiveBoxes.authenticationBox);
    

    final bool isConfigured = box.get(HiveBoxes.isConfiguredKey, defaultValue: false) as bool;
    final String? savedUrl = box.get(HiveBoxes.urlBoxKey);



    await Future.delayed(const Duration(milliseconds: 500)); 
    if (!mounted) return;

    if (isConfigured && savedUrl != null && savedUrl.isNotEmpty) {
   
      setState(() {
        _screen = const PriceCheckerScreen();
      });
    } else {
     
      setState(() {
        _screen = UserValidationScreen();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _screen;
  }
}