import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/insider.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';

/// Shown once at first open. Skipping costs nothing.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  void _finish() {
    Store.instance.signInAsked = true;
    if (!Account.instance.signedIn) Insider.instance.count('signin_skipped');
    onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final account = Account.instance;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: account,
          builder: (context, _) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Wordmark(size: 56),
                  const SizedBox(height: 28),
                  Text(
                    'لو دخلت بحساب جوجل، اسمك وإيميلك هيتحفظوا عندنا، ونقدر نوصلك لو اشتكيت أو طلبت حاجة. ولو مش عايز، عادي: تقدر تبلّغنا من غير ما نعرف انت مين، والتطبيق كله شغال من غير حساب ومن غير نت.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, height: 1.8, color: c.muted),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: account.busy
                        ? null
                        : () async {
                            if (await account.signIn()) _finish();
                          },
                    child: Text(account.busy ? 'بندخّلك…' : 'ادخل بحساب جوجل'),
                  ),
                  if (account.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        account.error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: c.error),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _finish, child: const Text('تخطّي')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
