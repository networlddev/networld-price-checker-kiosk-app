import 'package:flutter/material.dart';
import 'package:netpospricechecker/core/utils/navigation_check_utilty.dart';
import 'package:netpospricechecker/view/price_checker_screen.dart';
import 'package:netpospricechecker/view/shared_folder_config_screen.dart';
import 'package:netpospricechecker/view/user_validation_screen.dart';

class NavigationCheck extends StatelessWidget {
  const NavigationCheck({super.key});

  @override
  Widget build(BuildContext context) {
    switch (NavigationCheckUtility.getNavigationPage()) {
      case Pages.priceCheckerScreen:
        return const PriceCheckerScreen();
      case Pages.urlScreen:
        return const SharedFolderConfigScreen();
      case Pages.userValidationScreen:
        return UserValidationScreen();
    }
  }
}
