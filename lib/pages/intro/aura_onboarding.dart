// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/pages/intro/aura_registration.dart';
import 'package:fluffychat/widgets/aura_logo.dart';
import 'package:fluffychat/widgets/layouts/login_scaffold.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

import '../../widgets/spatial/spatial_surface.dart';

const auraHomeserver = 'aura-matrix-production.up.railway.app';

class AuraOnboarding extends StatefulWidget {
  const AuraOnboarding({super.key});

  @override
  State<AuraOnboarding> createState() => _AuraOnboardingState();
}

class _AuraOnboardingState extends State<AuraOnboarding> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _invite = TextEditingController();
  bool _register = true;
  bool _busy = false;
  bool _visible = false;
  String? _error;

  String tr(String ru, String en) =>
      Localizations.localeOf(context).languageCode == 'ru' ? ru : en;

  Future<void> _submit() async {
    if (_busy) return;
    final name = _username.text.trim().toLowerCase();
    final password = _password.text;
    final invite = _invite.text.trim();
    if (!RegExp(r'^[a-z0-9._=-]{1,64}$').hasMatch(name)) {
      setState(
        () => _error = tr(
          'Введите имя: латиница, цифры, точка или подчёркивание.',
          'Enter a valid username using Latin letters, digits, dots or underscores.',
        ),
      );
      return;
    }
    if (password.isEmpty ||
        (_register &&
            (password.length < 12 || utf8.encode(password).length > 72))) {
      setState(
        () => _error = tr(
          'Для регистрации нужен пароль от 12 символов (до 72 байт).',
          'Use a password of at least 12 characters and at most 72 bytes.',
        ),
      );
      return;
    }
    if (_register && invite.isEmpty) {
      setState(
        () => _error = tr(
          'Введите код приглашения.',
          'Enter your invitation code.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final transport = http.Client();
    try {
      final matrix = Matrix.of(context);
      final client = await matrix.getLoginClient();
      await client
          .checkHomeserver(Uri.https(auraHomeserver, ''))
          .timeout(const Duration(seconds: 90));
      if (!mounted) return;
      if (_register) {
        await registerAuraAccount(
          transport: transport,
          homeserver: Uri.https(auraHomeserver, ''),
          username: name,
          password: password,
          invitation: invite,
        );
        if (!mounted) return;
        // Account exists even if the following sign-in encounters a network error.
        setState(() => _register = false);
      }
      await client.login(
        LoginType.mLoginPassword,
        identifier: AuthenticationUserIdentifier(user: name),
        password: password,
        initialDeviceDisplayName: 'AURA',
      );
      await AppSettings.defaultHomeserver.setItem(auraHomeserver);
      if (mounted) context.go('/backup');
    } on AuraRegistrationException catch (e) {
      if (mounted) {
        setState(
          () => _error = switch (e.code) {
            'M_USER_IN_USE' => tr(
              'Имя занято. Если регистрация уже прошла, нажмите «Войти».',
              'Username taken. If registration already succeeded, sign in.',
            ),
            'M_LIMIT_EXCEEDED' => tr(
              'Слишком много попыток. Повторите позже.',
              'Too many attempts. Try again later.',
            ),
            'M_FORBIDDEN' || 'M_UNAUTHORIZED' => tr(
              'Код приглашения недействителен или истёк.',
              'Invitation code is invalid or expired.',
            ),
            'SERVER_UNAVAILABLE' => tr(
              'Сервер запускается или временно недоступен. Повторите позже.',
              'Server is starting or temporarily unavailable. Try again later.',
            ),
            _ => tr(
              'Регистрация не выполнена. Проверьте приглашение и попробуйте снова.',
              'Registration failed. Check your invitation and try again.',
            ),
          },
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _error = tr(
            'Сервер долго отвечает. Попробуйте ещё раз.',
            'Server is taking too long. Try again.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _register
              ? tr(
                  'Не удалось зарегистрироваться. Проверьте код и соединение.',
                  'Could not register. Check your invitation and connection.',
                )
              : tr(
                  'Не удалось войти. Проверьте имя, пароль и соединение.',
                  'Could not sign in. Check username, password and connection.',
                ),
        );
      }
    } finally {
      transport.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _invite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: LoginScaffold(
        appBar: AppBar(title: const Text('AURA'), centerTitle: true),
        body: SpatialBackground(
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(
                SpatialTokens.outerInset(MediaQuery.sizeOf(context).width),
              ),
              child: SpatialSurface(
                child: AutofillGroup(
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const Center(
                        child: SpatialArrival(
                          distance: 4,
                          fadeFrom: .75,
                          duration: SpatialMotion.micro,
                          child: AuraLogo(size: 96, decorative: true),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SpatialArrival(
                        enter: false,
                        identity: _register,
                        distance: 4,
                        fadeFrom: .45,
                        child: Text(
                          _register
                              ? tr('Создать аккаунт', 'Create account')
                              : tr('Войти в AURA', 'Sign in to AURA'),
                          style: Theme.of(context).textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _username,
                        enabled: !_busy,
                        autocorrect: false,
                        autofillHints: [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: tr('Имя пользователя', 'Username'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: !_visible,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: [
                          _register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        textInputAction: _register
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onSubmitted: (_) {
                          if (!_register) _submit();
                        },
                        decoration: InputDecoration(
                          labelText: tr('Пароль', 'Password'),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _visible = !_visible),
                            icon: Icon(
                              _visible
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                          ),
                        ),
                      ),
                      SpatialResize(
                        alignment: Alignment.topCenter,
                        child: _register
                            ? Column(
                                children: [
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: _invite,
                                    enabled: !_busy,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      labelText: tr(
                                        'Код приглашения',
                                        'Invitation code',
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SpatialPress(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            textStyle: Theme.of(
                              context,
                            ).textTheme.labelLarge?.copyWith(fontSize: 16),
                          ),
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator.adaptive(),
                                )
                              : Text(
                                  _register
                                      ? tr('Зарегистрироваться', 'Register')
                                      : tr('Войти', 'Sign in'),
                                ),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _register = !_register;
                                _error = null;
                              }),
                        child: Text(
                          _register
                              ? tr(
                                  'Уже есть аккаунт? Войти',
                                  'Already have an account? Sign in',
                                )
                              : tr('Создать аккаунт', 'Create account'),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => context.push(
                                '${GoRouterState.of(context).uri.path}/sign_in',
                              ),
                        child: Text(
                          tr(
                            'Войти с другого сервера',
                            'Sign in to another server',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
