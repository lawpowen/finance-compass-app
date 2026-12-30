import 'package:flutter/material.dart';

import '../shared/compass_ui.dart';

class UnavailableAccountPage extends StatelessWidget {
  const UnavailableAccountPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: Colors.transparent,
        body: CompassBackground(
          child: SafeArea(
            child: Padding(
              padding: compassPagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CompassPageHeader(
                    leading: CompassBackButton(),
                    title: '账户详情',
                  ),
                  SizedBox(height: compassSpace24),
                  CompassEmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: '账户已移除或类型已改变，请返回账户列表。',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
