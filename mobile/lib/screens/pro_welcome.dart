import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/models.dart';
import '../home/visuals.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../theme/brand.dart';
import '../values.dart';

/// Pro landing: benefits + login, or a 2-step sign-up (account, then business).
/// [signedIn]: the account exists but has no business yet → straight to step 2.
class ProWelcome extends ConsumerStatefulWidget {
  const ProWelcome({super.key, required this.signedIn, required this.onReady, required this.onLogout});
  final bool signedIn;
  final Future<void> Function() onReady;
  final Future<void> Function() onLogout;
  @override
  ConsumerState<ProWelcome> createState() => _ProWelcomeState();
}

class _ProWelcomeState extends ConsumerState<ProWelcome> {
  late bool _register = widget.signedIn;
  late int _step = widget.signedIn ? 1 : 0;
  late bool _accountDone = widget.signedIn;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _bizName = TextEditingController();
  final _phone = TextEditingController();
  String? _category;
  String? _city;
  bool _hidePassword = true;
  bool _busy = false;
  String _msg = '';

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _bizName, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() { _busy = true; _msg = ''; });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _msg = S.of(context).error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fail(String key) => setState(() => _msg = S.of(context).t(key));

  Future<void> _login() => _guard(() async {
        final r = await ref.read(repositoryProvider).login(_email.text, _password.text);
        if (r == 'mfa') {
          if (mounted) _fail('pro.mfa');
        } else {
          await widget.onReady();
        }
      });

  Future<void> _nextStep() async {
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty) return _fail('pro.fillAll');
    if (!_accountDone && _password.text.length < 8) return _fail('pro.passwordMin');
    await _guard(() async {
      if (!_accountDone) {
        await ref.read(repositoryProvider).register(_name.text, _email.text, _password.text);
        _accountDone = true;
      }
      if (mounted) setState(() => _step = 1);
    });
  }

  Future<void> _create() async {
    if (_bizName.text.trim().length < 2 || _category == null || _city == null || _phone.text.trim().isEmpty) return _fail('pro.fillAll');
    await _guard(() async {
      await ref.read(repositoryProvider).createBusiness(name: _bizName.text, category: _category!, city: _city!, phone: _phone.text);
      await widget.onReady();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: brandDark,
      body: Container(
        decoration: const BoxDecoration(gradient: brandGradient),
        child: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          Row(children: [
            IconButton(onPressed: () => context.canPop() ? context.pop() : context.go('/'), icon: const BackButtonIcon(), color: Colors.white),
            const Spacer(),
            if (widget.signedIn) TextButton(onPressed: widget.onLogout, child: Text(s.t('pro.logout'), style: const TextStyle(color: Colors.white70))),
          ]),
          Center(child: Container(
            width: 96, height: 96, padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(shape: BoxShape.circle, color: brandDark, boxShadow: [BoxShadow(color: brandGold.withOpacity(0.35), blurRadius: 32, spreadRadius: 2)]),
            child: Image.asset(logoAsset),
          )),
          const SizedBox(height: 16),
          Text(s.t('pro.heroTitle'), textAlign: TextAlign.center, style: theme.textTheme.headlineSmall?.copyWith(color: brandGoldLight, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(s.t('pro.heroText'), textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70)),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 3.2, mainAxisSpacing: 8, crossAxisSpacing: 8,
            children: [
              _Benefit(Icons.event_available, s.t('pro.b1')),
              _Benefit(Icons.bolt, s.t('pro.b2')),
              _Benefit(Icons.chat_bubble_outline, s.t('pro.b3')),
              _Benefit(Icons.card_giftcard, s.t('pro.b4')),
            ],
          ),
          const SizedBox(height: 20),
          if (!widget.signedIn) ...[
            _Tabs(
              labels: [s.t('pro.tabLogin'), s.t('pro.tabRegister')],
              selected: _register ? 1 : 0,
              onSelect: (i) => setState(() { _register = i == 1; _msg = ''; }),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(24)),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey('$_register-$_step'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!_register) ..._loginForm(s) else ...[
                      _Steps(step: _step, labels: [s.t('pro.step1'), s.t('pro.step2')]),
                      const SizedBox(height: 16),
                      if (_step == 0) ..._accountForm(s) else ..._businessForm(s),
                    ],
                    if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error))),
                  ]),
                ),
              ),
            ),
          ),
        ])),
      ),
    );
  }

  Widget _goldButton(String label, VoidCallback onPressed) => FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(backgroundColor: brandGold, foregroundColor: brandDark, minimumSize: const Size.fromHeight(52), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: brandDark)) : Text(label),
      );

  Widget _passwordField(S s) => TextField(
        controller: _password,
        obscureText: _hidePassword,
        autofillHints: const [AutofillHints.password],
        decoration: InputDecoration(
          labelText: s.t('pro.password'),
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(onPressed: () => setState(() => _hidePassword = !_hidePassword), icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off)),
        ),
      );

  Widget _emailField(S s) => TextField(
        controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email],
        decoration: InputDecoration(labelText: s.t('pro.email'), prefixIcon: const Icon(Icons.alternate_email)),
      );

  List<Widget> _loginForm(S s) => [
        _emailField(s),
        const SizedBox(height: 12),
        _passwordField(s),
        const SizedBox(height: 18),
        _goldButton(s.t('pro.login'), _login),
      ];

  List<Widget> _accountForm(S s) => [
        TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: s.t('pro.yourName'), prefixIcon: const Icon(Icons.person_outline))),
        const SizedBox(height: 12),
        _emailField(s),
        const SizedBox(height: 12),
        _passwordField(s),
        const SizedBox(height: 18),
        _goldButton(s.t('pro.continue'), _nextStep),
      ];

  List<Widget> _businessForm(S s) {
    final catalog = ref.watch(catalogProvider);
    return [
      if (widget.signedIn) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t('pro.finishSetup'), textAlign: TextAlign.center)),
      TextField(controller: _bizName, decoration: InputDecoration(labelText: s.t('pro.bizName'), prefixIcon: const Icon(Icons.storefront))),
      const SizedBox(height: 14),
      Text(s.t('pro.category'), style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      catalog.when(
        data: (c) => _CategoryGrid(categories: c.categories, selected: _category, lang: s.lang, onSelect: (v) => setState(() => _category = v)),
        loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => TextButton.icon(onPressed: () => ref.invalidate(catalogProvider), icon: const Icon(Icons.refresh), label: Text(s.error(e))),
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        value: _city,
        decoration: InputDecoration(labelText: s.t('pro.city'), prefixIcon: const Icon(Icons.place_outlined)),
        items: [for (final c in cities) DropdownMenuItem(value: c, child: Text(cityLabel(c, s.lang)))],
        onChanged: (v) => setState(() => _city = v),
      ),
      const SizedBox(height: 12),
      TextField(controller: _phone, keyboardType: TextInputType.phone, autofillHints: const [AutofillHints.telephoneNumber], decoration: InputDecoration(labelText: s.t('pro.phone'), hintText: '06XXXXXXXX', prefixIcon: const Icon(Icons.phone_outlined))),
      const SizedBox(height: 18),
      _goldButton(s.t('pro.create'), _create),
    ];
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withOpacity(0.14))),
        child: Row(children: [
          Icon(icon, color: brandGold, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
        ]),
      );
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(30)),
        child: Row(children: [
          for (final (i, label) in labels.indexed)
            Expanded(child: GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(color: i == selected ? brandGold : Colors.transparent, borderRadius: BorderRadius.circular(26)),
                child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: i == selected ? brandDark : Colors.white)),
              ),
            )),
        ]),
      );
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step, required this.labels});
  final int step;
  final List<String> labels;
  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.outlineVariant;
    return Row(children: [
      for (final (i, label) in labels.indexed) ...[
        if (i > 0) Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 8), color: step >= i ? brandGold : muted)),
        CircleAvatar(
          radius: 14,
          backgroundColor: step >= i ? brandPurple : muted,
          child: step > i ? const Icon(Icons.check, size: 16, color: brandGold) : Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontWeight: step == i ? FontWeight.bold : FontWeight.normal)),
      ],
    ]);
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.categories, required this.selected, required this.lang, required this.onSelect});
  final List<CategoryDef> categories;
  final String? selected;
  final String lang;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.95,
        children: [
          for (final c in categories)
            GestureDetector(
              onTap: () => onSelect(c.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: selected == c.value ? brandGold : Colors.transparent, width: 3)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset(categoryImage(c.key), fit: BoxFit.cover),
                    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xCC14021C)]))),
                    Positioned(left: 6, right: 6, bottom: 6, child: Text(c.label(lang), textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
                    if (selected == c.value) const Positioned(top: 6, right: 6, child: CircleAvatar(radius: 11, backgroundColor: brandGold, child: Icon(Icons.check, size: 14, color: brandDark))),
                  ]),
                ),
              ),
            ),
        ],
      );
}
