import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import '../config.dart';
import '../l10n/strings.dart';
import '../state/providers.dart';
import '../theme/brand.dart';
import '../util/format.dart';
import '../values.dart';
import '../widgets/async_view.dart';

/// In-app profile editing for pros: details, visibility and services.
/// Photos and opening hours stay on the website.
class ProEditScreen extends ConsumerStatefulWidget {
  const ProEditScreen({super.key});
  @override
  ConsumerState<ProEditScreen> createState() => _ProEditScreenState();
}

class _ProEditScreenState extends ConsumerState<ProEditScreen> {
  ProDetails? _details;
  Object? _error;
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _phone = TextEditingController();
  final _line = TextEditingController();
  final _district = TextEditingController();
  String _city = cities.first;
  bool _published = false;
  bool _busy = false;
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _bio, _phone, _line, _district]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load({bool fillForm = true}) async {
    try {
      final d = await ref.read(repositoryProvider).myDetails();
      if (!mounted || d == null) return;
      setState(() {
        _details = d;
        _error = null;
        if (fillForm) {
          _name.text = d.name;
          _bio.text = d.bio;
          _phone.text = d.phone;
          _line.text = d.addressLine;
          _district.text = d.district;
          _city = cities.contains(d.city) ? d.city : cities.last;
          _published = d.published;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _guard(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() { _busy = true; _msg = ''; });
    try {
      await action();
      if (success != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
    } catch (e) {
      if (mounted) setState(() => _msg = S.of(context).error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() {
    final s = S.of(context);
    if (_name.text.trim().length < 2) {
      setState(() => _msg = s.t('pro.fillAll'));
      return Future.value();
    }
    return _guard(() async {
      await ref.read(repositoryProvider).updateBusiness(_details!.toUpdate(
            name: _name.text, bio: _bio.text, phone: _phone.text, city: _city,
            addressLine: _line.text, district: _district.text, published: _published,
          ));
      await _load(fillForm: false);
    }, success: s.t('pro.saved'));
  }

  Future<void> _editService([Service? svc]) async {
    final result = await showModalBottomSheet<(String, num, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ServiceSheet(service: svc),
    );
    if (result == null) return;
    await _guard(() async {
      await ref.read(repositoryProvider).saveService(id: svc?.id, name: result.$1, price: result.$2, durationMinutes: result.$3);
      await _load(fillForm: false);
    });
  }

  Future<void> _deleteService(Service svc) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('pro.deleteService')),
        content: Text(svc.name),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('pro.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error), child: Text(s.t('pro.delete'))),
        ],
      ),
    );
    if (ok != true) return;
    await _guard(() async {
      await ref.read(repositoryProvider).deleteService(svc.id);
      await _load(fillForm: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final d = _details;
    return Scaffold(
      appBar: AppBar(backgroundColor: brandDark, foregroundColor: Colors.white, title: Text(s.t('pro.editProfile'))),
      body: d == null
          ? Center(child: _error != null ? ErrorRetry(error: _error!, onRetry: _load) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
              Card(child: SwitchListTile(
                value: _published,
                onChanged: _busy ? null : (v) => setState(() => _published = v),
                title: Text(s.t('pro.published'), style: const TextStyle(fontWeight: FontWeight.bold)),
                secondary: Icon(_published ? Icons.visibility : Icons.visibility_off, color: _published ? Colors.green : null),
              )),
              const SizedBox(height: 16),
              Text(s.t('pro.info'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              TextField(controller: _name, decoration: InputDecoration(labelText: s.t('pro.bizName'), prefixIcon: const Icon(Icons.storefront))),
              const SizedBox(height: 12),
              TextField(controller: _bio, minLines: 2, maxLines: 5, maxLength: 1000, decoration: InputDecoration(labelText: s.t('pro.bio'), alignLabelWithHint: true)),
              const SizedBox(height: 4),
              TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: s.t('pro.phone'), prefixIcon: const Icon(Icons.phone_outlined))),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _city,
                decoration: InputDecoration(labelText: s.t('pro.city'), prefixIcon: const Icon(Icons.place_outlined)),
                items: [for (final c in cities) DropdownMenuItem(value: c, child: Text(cityLabel(c, s.lang)))],
                onChanged: (v) => setState(() => _city = v ?? _city),
              ),
              const SizedBox(height: 12),
              TextField(controller: _line, decoration: InputDecoration(labelText: s.t('pro.address'), prefixIcon: const Icon(Icons.map_outlined))),
              const SizedBox(height: 12),
              TextField(controller: _district, decoration: InputDecoration(labelText: s.t('pro.district'))),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: brandPurple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.save_outlined),
                label: Text(s.t('pro.save')),
              ),
              if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_msg, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error))),
              const SizedBox(height: 28),
              Row(children: [
                Expanded(child: Text(s.t('pro.services'), style: theme.textTheme.titleLarge)),
                TextButton.icon(onPressed: _busy ? null : () => _editService(), icon: const Icon(Icons.add), label: Text(s.t('pro.addService'))),
              ]),
              if (d.services.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.t('pro.noServices'), style: TextStyle(color: theme.colorScheme.error))),
              for (final svc in d.services)
                Card(child: ListTile(
                  title: Text(svc.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${formatPrice(svc.price)} ${s.t('common.mad')} · ${svc.durationMinutes} ${s.t('common.min')}'),
                  onTap: _busy ? null : () => _editService(svc),
                  trailing: IconButton(onPressed: _busy ? null : () => _deleteService(svc), icon: const Icon(Icons.delete_outline), tooltip: s.t('pro.delete')),
                )),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => launchUrl(Uri.parse('$apiBase/pro'), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(s.t('pro.photosOnSite')),
              ),
            ]),
    );
  }
}

class _ServiceSheet extends StatefulWidget {
  const _ServiceSheet({this.service});
  final Service? service;
  @override
  State<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends State<_ServiceSheet> {
  late final _name = TextEditingController(text: widget.service?.name ?? '');
  late final _price = TextEditingController(text: widget.service == null ? '' : formatPrice(widget.service!.price));
  late final _duration = TextEditingController(text: '${widget.service?.durationMinutes ?? 30}');
  String _msg = '';

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _submit() {
    final price = num.tryParse(_price.text.trim().replaceAll(',', '.'));
    final duration = int.tryParse(_duration.text.trim());
    if (_name.text.trim().length < 2 || price == null || price < 0 || duration == null || duration < 5 || duration > 600) {
      setState(() => _msg = S.of(context).t('pro.checkService'));
      return;
    }
    Navigator.pop(context, (_name.text.trim(), price, duration));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.service == null ? s.t('pro.addService') : widget.service!.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(controller: _name, autofocus: widget.service == null, decoration: InputDecoration(labelText: s.t('pro.serviceName'))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.t('pro.price')))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _duration, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('pro.duration')))),
        ]),
        if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _submit, style: FilledButton.styleFrom(backgroundColor: brandPurple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)), child: Text(s.t('pro.save'))),
      ]),
    );
  }
}
