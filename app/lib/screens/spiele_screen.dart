import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../router.dart';
import '../services/api_client.dart';
import '../services/spiele_service.dart';
import '../theme.dart';
import '../widgets/form_widgets.dart';
import '../widgets/page_scaffold.dart';
import 'spiel_edit_screen.dart';

/// Spieledatenbank: Spiele aus dem Google Sheet suchen, filtern und als
/// Karten durchswipen.
class SpieleScreen extends StatefulWidget {
  const SpieleScreen({super.key});

  @override
  State<SpieleScreen> createState() => _SpieleScreenState();
}

class _SpieleScreenState extends State<SpieleScreen> {
  static const List<int> _dauerOptionen = [10, 20, 30, 60];

  List<Spiel>? _spiele;
  bool _failed = false;
  String? _errorCode;
  SpielFilter _filter = const SpielFilter();
  bool _filterOpen = false;

  /// Gesetzt, solange die Swipe-Ansicht offen ist.
  List<Spiel>? _swipe;
  int _swipeStart = 0;

  final _searchController = TextEditingController();
  final _kinderController = TextEditingController();
  final _alterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _kinderController.dispose();
    _alterController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _spiele = null;
      _failed = false;
      _errorCode = null;
    });
    try {
      final spiele = await context.read<SpieleService>().load();
      if (!mounted) return;
      setState(() => _spiele = spiele);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _errorCode = e is ApiException ? e.detail : null;
      });
    }
  }

  List<Spiel> get _treffer => _filter.apply(_spiele ?? const []);

  void _openSwipe(List<Spiel> spiele, int start) {
    if (spiele.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _swipe = spiele;
      _swipeStart = start;
    });
  }

  List<String> get _kategorien {
    final list = {
      for (final s in _spiele ?? const <Spiel>[])
        if (s.kategorie.isNotEmpty) s.kategorie,
    }.toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Formular zum Anlegen ([spiel] leer) oder Bearbeiten öffnen. Nach dem
  /// Speichern die Liste neu laden.
  Future<void> _edit([Spiel? spiel]) async {
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.i18n.t('spiele.edit_saved');
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SpielEditScreen(spiel: spiel, kategorien: _kategorien),
      ),
    );
    if (ok != true || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(saved)));
    setState(() => _swipe = null);
    await _load();
  }

  void _resetFilter() {
    _kinderController.clear();
    _alterController.clear();
    setState(() => _filter = _filter.cleared());
  }

  @override
  Widget build(BuildContext context) {
    final swipe = _swipe;
    if (swipe != null) {
      return PageScaffold(
        title: context.t('spiele.title'),
        leadingIcon: FontAwesomeIcons.arrowLeft,
        leadingTooltip: context.t('spiele.back'),
        onLeading: () => setState(() => _swipe = null),
        fillBody: true,
        body: _SwipeView(
          key: ValueKey(Object.hashAll([_swipeStart, ...swipe])),
          spiele: swipe,
          initialIndex: _swipeStart,
          onEdit: _edit,
        ),
      );
    }

    final treffer = _treffer;
    final canSwipe = _spiele != null && treffer.isNotEmpty;
    return PageScaffold(
      title: context.t('spiele.title'),
      leadingTooltip: context.t('common.close'),
      onLeading: () => context.go(Routes.overview),
      action: canSwipe
          ? HeaderAction(
              key: const Key('spiele-shuffle'),
              icon: FontAwesomeIcons.shuffle,
              size: 20,
              tooltip: context.t('spiele.shuffle'),
              onPressed: () => _openSwipe(
                context.read<SpieleService>().shuffled(treffer),
                0,
              ),
            )
          : null,
      padBody: true,
      body: _buildBody(context, treffer),
    );
  }

  Widget _buildBody(BuildContext context, List<Spiel> treffer) {
    if (_failed) {
      return Column(
        children: [
          Text(context.t('spiele.load_error'), textAlign: TextAlign.center),
          if (_errorCode != null) ...[
            const SizedBox(height: 8),
            SelectableText(
              context.t('spiele.error_code', {'code': _errorCode}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('spiele-retry'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: _load,
            child: Text(context.t('spiele.retry')),
          ),
        ],
      );
    }
    final spiele = _spiele;
    if (spiele == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final addButton = FilledButton.icon(
      key: const Key('spiele-add'),
      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
      onPressed: () => _edit(),
      icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
      label: Text(context.t('spiele.add')),
    );
    if (spiele.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('spiele.none'),
            key: const Key('spiele-none'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          addButton,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('spiele-search'),
          controller: _searchController,
          textInputAction: TextInputAction.search,
          decoration: jublaInputDecoration(
            hint: context.t('spiele.search'),
            suffixIcon: _filter.query.isEmpty
                ? const Icon(Icons.search)
                : IconButton(
                    tooltip: context.t('spiele.search_clear'),
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _filter = _filter.copyWith(query: ''));
                    },
                  ),
          ),
          onChanged: (v) =>
              setState(() => _filter = _filter.copyWith(query: v)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              key: const Key('spiele-filter-toggle'),
              onPressed: () => setState(() => _filterOpen = !_filterOpen),
              icon: FaIcon(
                _filterOpen
                    ? FontAwesomeIcons.chevronUp
                    : FontAwesomeIcons.sliders,
                size: 14,
              ),
              label: Text(context.t('spiele.filter')),
            ),
            if (_filter.isActive)
              IconButton(
                key: const Key('spiele-filter-reset'),
                tooltip: context.t('spiele.filter_reset'),
                onPressed: _resetFilter,
                icon: const FaIcon(
                  FontAwesomeIcons.filterCircleXmark,
                  size: 16,
                ),
              ),
            const Spacer(),
            Text(
              treffer.length == 1
                  ? context.t('spiele.count_one')
                  : context.t('spiele.count', {'count': treffer.length}),
              key: const Key('spiele-count'),
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ],
        ),
        if (_filterOpen) _buildFilter(context, spiele),
        const SizedBox(height: 8),
        if (treffer.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.t('spiele.empty'),
              key: const Key('spiele-empty'),
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          OutlinedButton.icon(
            key: const Key('spiele-swipe'),
            onPressed: () => _openSwipe(treffer, 0),
            icon: const FaIcon(FontAwesomeIcons.handPointer, size: 14),
            label: Text(context.t('spiele.swipe')),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < treffer.length; i++)
            _SpielTile(
              key: Key('spiel-${treffer[i].id}'),
              spiel: treffer[i],
              onTap: () => _openSwipe(treffer, i),
            ),
        ],
        const SizedBox(height: 8),
        addButton,
      ],
    );
  }

  Widget _buildFilter(BuildContext context, List<Spiel> spiele) {
    final kategorien = {
      for (final s in spiele)
        if (s.kategorie.isNotEmpty) s.kategorie,
    }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kategorien.isNotEmpty) ...[
            FormGroup(
              label: context.t('spiele.kategorie'),
              child: DropdownButtonFormField<String?>(
                key: const Key('spiele-kategorie'),
                initialValue: _filter.kategorie,
                isExpanded: true,
                decoration: jublaInputDecoration(),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(context.t('spiele.kategorie_alle')),
                  ),
                  for (final k in kategorien)
                    DropdownMenuItem<String?>(value: k, child: Text(k)),
                ],
                onChanged: (v) => setState(
                  () => _filter = _filter.copyWith(kategorie: () => v),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          FormGroup(
            label: context.t('spiele.ort'),
            child: Wrap(
              spacing: 8,
              children: [
                for (final o in const [SpielOrt.drinnen, SpielOrt.draussen])
                  ChoiceChip(
                    key: Key('spiele-ort-${o.name}'),
                    label: Text(context.t('spiele.ort_${o.name}')),
                    selected: _filter.ort == o,
                    onSelected: (selected) => setState(
                      () => _filter = _filter.copyWith(
                        ort: () => selected ? o : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FormGroup(
                  label: context.t('spiele.kinder'),
                  child: _numberField(
                    const Key('spiele-kinder'),
                    _kinderController,
                    (v) => _filter.copyWith(kinder: () => v),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FormGroup(
                  label: context.t('spiele.alter'),
                  child: _numberField(
                    const Key('spiele-alter'),
                    _alterController,
                    (v) => _filter.copyWith(alter: () => v),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FormGroup(
            label: context.t('spiele.dauer'),
            child: DropdownButtonFormField<int?>(
              key: const Key('spiele-dauer'),
              initialValue: _filter.maxDauer,
              isExpanded: true,
              decoration: jublaInputDecoration(),
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(context.t('spiele.dauer_alle')),
                ),
                for (final d in _dauerOptionen)
                  DropdownMenuItem<int?>(
                    value: d,
                    child: Text(context.t('spiele.dauer_bis', {'min': d})),
                  ),
              ],
              onChanged: (v) =>
                  setState(() => _filter = _filter.copyWith(maxDauer: () => v)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numberField(
    Key key,
    TextEditingController controller,
    SpielFilter Function(int? value) update,
  ) => TextField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ],
    decoration: jublaInputDecoration(),
    onChanged: (v) => setState(() => _filter = update(int.tryParse(v))),
  );
}

/// Kurze Angaben zu einem Spiel, z. B. «Ballspiel · Drinnen · 20 Min.».
List<String> _eckdaten(BuildContext context, Spiel s) => [
  if (s.kategorie.isNotEmpty) s.kategorie,
  if (s.ort != null) context.t('spiele.ort_${s.ort!.name}'),
  if (s.dauer != null) context.t('spiele.minuten', {'min': s.dauer}),
];

String? _range(BuildContext context, String prefix, int? min, int? max) {
  if (min != null && max != null) {
    return context.t('${prefix}_range', {'min': min, 'max': max});
  }
  if (min != null) return context.t('${prefix}_from', {'min': min});
  if (max != null) return context.t('${prefix}_to', {'max': max});
  return null;
}

class _SpielTile extends StatelessWidget {
  const _SpielTile({super.key, required this.spiel, required this.onTap});

  final Spiel spiel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final eckdaten = _eckdaten(context, spiel);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        onTap: onTap,
        title: Text(
          spiel.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: eckdaten.isEmpty ? null : Text(eckdaten.join(' · ')),
        trailing: const FaIcon(
          FontAwesomeIcons.chevronRight,
          size: 14,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

/// Spiele als Karten, nach links oder rechts wischen für das nächste Spiel.
class _SwipeView extends StatefulWidget {
  const _SwipeView({
    super.key,
    required this.spiele,
    required this.onEdit,
    this.initialIndex = 0,
  });

  final List<Spiel> spiele;
  final int initialIndex;
  final ValueChanged<Spiel> onEdit;

  @override
  State<_SwipeView> createState() => _SwipeViewState();
}

class _SwipeViewState extends State<_SwipeView> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int index) => _controller.animateToPage(
    index,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final count = widget.spiele.length;
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            key: const Key('spiele-pageview'),
            controller: _controller,
            itemCount: count,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => _SpielCard(
              spiel: widget.spiele[i],
              onEdit: () => widget.onEdit(widget.spiele[i]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Row(
            children: [
              IconButton(
                key: const Key('spiele-prev'),
                tooltip: context.t('spiele.previous'),
                onPressed: _index > 0 ? () => _go(_index - 1) : null,
                icon: const FaIcon(FontAwesomeIcons.chevronLeft),
              ),
              Expanded(
                child: Text(
                  context.t('spiele.position', {
                    'index': _index + 1,
                    'count': count,
                  }),
                  key: const Key('spiele-position'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
              IconButton(
                key: const Key('spiele-next'),
                tooltip: context.t('spiele.next'),
                onPressed: _index < count - 1 ? () => _go(_index + 1) : null,
                icon: const FaIcon(FontAwesomeIcons.chevronRight),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpielCard extends StatelessWidget {
  const _SpielCard({required this.spiel, required this.onEdit});

  final Spiel spiel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final kinder = _range(
      context,
      'spiele.kinder',
      spiel.kinderMin,
      spiel.kinderMax,
    );
    final alter = _range(
      context,
      'spiele.alter',
      spiel.alterMin,
      spiel.alterMax,
    );
    final details = <(FaIconData, String, String)>[
      if (spiel.kategorie.isNotEmpty)
        (FontAwesomeIcons.tag, context.t('spiele.kategorie'), spiel.kategorie),
      if (spiel.ort != null)
        (
          FontAwesomeIcons.locationDot,
          context.t('spiele.ort'),
          context.t('spiele.ort_${spiel.ort!.name}'),
        ),
      if (kinder != null)
        (FontAwesomeIcons.users, context.t('spiele.kinder'), kinder),
      if (alter != null)
        (FontAwesomeIcons.child, context.t('spiele.alter'), alter),
      if (spiel.dauer != null)
        (
          FontAwesomeIcons.clock,
          context.t('spiele.dauer'),
          context.t('spiele.minuten', {'min': spiel.dauer}),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 8),
      child: Material(
        color: Colors.white,
        elevation: 3,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      spiel.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('spiel-edit-${spiel.id}'),
                    tooltip: context.t('spiele.edit'),
                    onPressed: onEdit,
                    icon: const FaIcon(
                      FontAwesomeIcons.pen,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final (icon, label, value) in details)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: FaIcon(icon, size: 14, color: AppColors.muted),
                      ),
                      Text(
                        '$label: ',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      Expanded(child: Text(value)),
                    ],
                  ),
                ),
              if (spiel.beschreibung.isNotEmpty) ...[
                const Divider(height: 24),
                // Kein SelectableText: das Markieren würde das Wischen schlucken.
                Text(
                  spiel.beschreibung,
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ],
              if (spiel.material.isNotEmpty) ...[
                const Divider(height: 24),
                Text(
                  context.t('spiele.material'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.label,
                  ),
                ),
                const SizedBox(height: 4),
                Text(spiel.material),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
