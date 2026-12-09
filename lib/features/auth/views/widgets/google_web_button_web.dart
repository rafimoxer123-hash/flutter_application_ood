import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as gsi;

/// Web: tombol "Masuk dengan Google" resmi dari Google Identity Services.
/// Di web, login Google wajib lewat tombol ini (bukan tombol buatan sendiri).
Widget buildGoogleWebButton() => gsi.renderButton(
  configuration: gsi.GSIButtonConfiguration(
    type: gsi.GSIButtonType.standard,
    theme: gsi.GSIButtonTheme.outline,
    size: gsi.GSIButtonSize.large,
    text: gsi.GSIButtonText.signinWith,
    shape: gsi.GSIButtonShape.pill,
    logoAlignment: gsi.GSIButtonLogoAlignment.center,
    minimumWidth: 280,
    locale: 'id',
  ),
);
