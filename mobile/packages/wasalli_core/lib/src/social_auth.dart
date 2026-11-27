import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';
import 'config.dart';
import 'models.dart';

class SocialAuth {
  SocialAuth._();

  static Future<String?> signIn(SocialProvider provider) async {
    try {
      return switch (provider) {
        SocialProvider.GOOGLE => await _google(),
        SocialProvider.FACEBOOK => await _facebook(),
      };
    } on PlatformException catch (error) {
      throw ApiException(error.message ?? 'La connexion sociale a échoué.');
    }
  }

  static Future<String?> _google() async {
    if (!AppConfig.googleSignInConfigured) {
      throw ApiException(
          'La connexion Google doit être configurée pour cette application.');
    }
    final account = await GoogleSignIn(
      clientId: kIsWeb
          ? AppConfig.googleWebClientId
          : AppConfig.googleIosClientId.isEmpty
              ? null
              : AppConfig.googleIosClientId,
      serverClientId: AppConfig.googleWebClientId,
      scopes: const ['email'],
    ).signIn();
    if (account == null) return null;
    final idToken = (await account.authentication).idToken;
    if (idToken == null || idToken.isEmpty) {
      throw ApiException("Google n'a pas fourni de jeton d'identité.");
    }
    return idToken;
  }

  static Future<String?> _facebook() async {
    if (!AppConfig.facebookSignInConfigured) {
      throw ApiException(
          'La connexion Facebook doit être configurée pour cette application.');
    }
    if (kIsWeb) {
      await FacebookAuth.instance.webAndDesktopInitialize(
        appId: AppConfig.facebookAppId,
        cookie: true,
        xfbml: true,
        version: 'v24.0',
      );
    }
    final result = await FacebookAuth.instance.login(
      permissions: const ['email', 'public_profile'],
    );
    if (result.status == LoginStatus.cancelled) return null;
    if (result.status != LoginStatus.success || result.accessToken == null) {
      throw ApiException(result.message ?? 'La connexion Facebook a échoué.');
    }
    return result.accessToken!.tokenString;
  }
}
