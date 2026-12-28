import 'package:email_validator/email_validator.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';
import 'package:timezone/timezone.dart' as tz;

import 'generated/protocol.dart';
import 'validation.dart';

/// No email endpoint is exported. Only these two web actions create sessions.
/// Serverpod verifies the bearer token before TicketRoute receives a Session.
void initializeAuth(Serverpod pod) {
  pod.initializeAuthServices(
    tokenManagerBuilders: [
      ServerSideSessionsConfigFromPasswords(
        defaultSessionInactivityTimeout: const Duration(days: 90),
      ),
    ],
    identityProviderBuilders: [EmailIdpConfigFromPasswords()],
  );
}

Future<Json> signIn(
  Session session,
  String action,
  Json input,
  String platform,
  DateTime now,
) async {
  final email = input.text('email', 254, required: true).toLowerCase();
  check(EmailValidator.validate(email), 'invalid_email');
  final idp = AuthServices.getIdentityProvider<EmailIdp>();
  final services = AuthServices.instance;
  final password = input['password'];
  if (password is! String || password.isEmpty || password.length > 256) {
    throw const Failure('invalid_password');
  }

  try {
    return await session.db.transaction((tx) async {
      final AuthSuccess login;
      final Account account;
      if (action == 'register') {
        check(
          idp.config.passwordValidationFunction(password),
          'invalid_password',
        );
        final timezone = input.text('timezone', 128, required: true);
        try {
          tz.getLocation(timezone);
        } on tz.LocationNotFoundException {
          throw const Failure('invalid_timezone');
        }
        final existing = await idp.admin.findAccount(
          session,
          email: email,
          transaction: tx,
        );
        check(existing == null, 'email_in_use', 409);
        // The email is an unverified login identifier. Serverpod's direct
        // creation API hashes the password without generating an OTP.
        final user = await services.authUsers.create(session, transaction: tx);
        await idp.admin.createEmailAuthentication(
          session,
          authUserId: user.id,
          email: email,
          password: password,
          transaction: tx,
        );
        await services.userProfiles.createUserProfile(
          session,
          user.id,
          UserProfileData(email: email),
          transaction: tx,
        );
        account = await Account.db.insertRow(
          session,
          Account(
            authUserId: user.id,
            email: email,
            apiId: uid(),
            timezone: timezone,
            desktopAt: platform == 'mac' ? now : null,
          ),
          transaction: tx,
        );
        login = await services.tokenManager.issueToken(
          session,
          authUserId: user.id,
          method: idp.method,
          scopes: user.scopes,
          transaction: tx,
        );
      } else {
        login = await idp.login(
          session,
          email: email,
          password: password,
          transaction: tx,
        );
        final found = await Account.db.findFirstRow(
          session,
          where: (a) => a.authUserId.equals(login.authUserId),
          transaction: tx,
          lockMode: LockMode.forUpdate,
        );
        if (found == null) throw const Failure('invalid_credentials', 401);
        account = found;
        if (platform == 'mac') {
          account.desktopAt = now;
          await Account.db.updateRow(session, account, transaction: tx);
        }
      }
      await Device.db.insertRow(
        session,
        Device(
          owner: account.id!,
          platform: platform,
          loginId: login.serverSideSessionId,
        ),
        transaction: tx,
      );
      return {'token': login.token, 'email': account.email};
    });
  } on EmailAccountLoginException catch (e) {
    if (e.reason == EmailAccountLoginExceptionReason.tooManyAttempts) {
      throw const Failure('too_many_attempts', 429);
    }
    throw const Failure('invalid_credentials', 401);
  } on DatabaseUniqueViolationException {
    // Two signups can race the email lookup. The database unique index decides.
    if (action == 'register') throw const Failure('email_in_use', 409);
    rethrow;
  }
}

Future<void> removeAccount(
  Session session,
  Account account,
  Transaction tx,
) async {
  final services = AuthServices.instance;
  await services.tokenManager.revokeAllTokens(
    session,
    authUserId: account.authUserId,
    transaction: tx,
  );
  // Foreign-key cascades cover the email credential, profile, session
  // metadata, tasks, planner series and outcomes, photos, ticket ledger,
  // agent credential and idempotency receipts.
  await services.authUsers.delete(
    session,
    authUserId: account.authUserId,
    transaction: tx,
  );
}
