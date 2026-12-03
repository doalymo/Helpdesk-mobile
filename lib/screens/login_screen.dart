import 'package:flutter/material.dart';
import '../services/auth_store.dart';
import '../services/locale_store.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.auth,
    required this.locale,
  });

  final AuthStore auth;
  final LocaleStore locale;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();

  bool hidden = true;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void submit() {
    final emailValue = email.text.trim();
    final passwordValue = password.text;

    if (emailValue.isEmpty || passwordValue.isEmpty) {
      setState(() {
        error = widget.locale.isArabic
            ? 'يرجى إدخال البريد الإلكتروني وكلمة المرور'
            : 'Please enter your email and password';
      });
      return;
    }

    setState(() {
      error = widget.auth.login(
        emailValue,
        passwordValue,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n(widget.locale.languageCode);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.support_agent,
                        size: 72,
                        color: Theme.of(context).colorScheme.primary,
                      ),

                      const SizedBox(height: 12),

                      Text(
                        l.t('app'),
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),

                      Text(l.t('login')),

                      const SizedBox(height: 16),

                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(
                            value: 'ar',
                            label: Text(l.t('arabic')),
                          ),
                          ButtonSegment(
                            value: 'en',
                            label: Text(l.t('english')),
                          ),
                        ],
                        selected: {widget.locale.languageCode},
                        onSelectionChanged: (value) {
                          widget.locale.setLanguage(value.first);
                        },
                      ),

                      const SizedBox(height: 24),

                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          labelText: l.t('email'),
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                      ),

                      const SizedBox(height: 12),

                      TextField(
                        controller: password,
                        obscureText: hidden,
                        onSubmitted: (_) => submit(),
                        decoration: InputDecoration(
                          labelText: l.t('password'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                hidden = !hidden;
                              });
                            },
                            icon: Icon(
                              hidden
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                      ),

                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),

                      const SizedBox(height: 18),

                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: submit,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(l.t('signIn')),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),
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
