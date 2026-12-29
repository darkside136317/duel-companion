import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../logic/card_search.dart';
import '../../models/card.dart';
import '../../models/game_format.dart';
import '../../widgets/common.dart';

class FilterScreen extends StatefulWidget {
  const FilterScreen({
    super.key,
    required this.initial,
    required this.format,
    required this.count,
  });
  final CardFilter initial;
  final GameFormat format;

  /// How many cards a filter leaves.
  final int Function(CardFilter filter) count;

  @override
  State<FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  static const _frames = {
    'normal': 'Normal',
    'effect': 'Effect',
    'ritual': 'Ritual',
    'fusion': 'Fusion',
    'synchro': 'Synchro',
    'xyz': 'Xyz',
    'pendulum': 'Pendulum',
    'link': 'Link',
  };
  static const _abilities = [
    'Tuner', 'Flip', 'Gemini', 'Spirit', 'Toon', 'Union', //
  ];
  static const _spellTrapTypes = [
    'Normal', 'Continuous', 'Quick-Play', 'Field', 'Equip', 'Ritual', //
    'Counter',
  ];
  static const _attributes = [
    'DARK', 'LIGHT', 'EARTH', 'WATER', 'FIRE', 'WIND', 'DIVINE', //
  ];

  CardKind? _kind;
  final _selectedFrames = <String>{};
  final _selectedAbilities = <String>{};
  final _selectedSpellTrap = <String>{};
  final _selectedAttributes = <String>{};
  final _selectedRaces = <String>{};
  String? _archetype;
  BanStatus? _ban;
  bool _releasedOnly = false;
  late GameFormat _format = widget.format;

  final _levelMin = TextEditingController();
  final _levelMax = TextEditingController();
  final _atkMin = TextEditingController();
  final _atkMax = TextEditingController();
  final _defMin = TextEditingController();
  final _defMax = TextEditingController();
  final _archetypeText = TextEditingController();
  final _archetypeFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _read(widget.initial);
    if (widget.initial.activeCount > 0) _format = widget.initial.format;
  }

  void _read(CardFilter f) {
    void fill<T>(Set<T> target, Set<T> values) => target
      ..clear()
      ..addAll(values);
    _kind = f.kind;
    fill(_selectedFrames, f.frames);
    fill(_selectedAbilities, f.abilities);
    fill(_selectedSpellTrap, f.spellTrapTypes);
    fill(_selectedAttributes, f.attributes);
    fill(_selectedRaces, f.races);
    _archetype = f.archetype;
    _archetypeText.text = f.archetype ?? '';
    _ban = f.banStatus;
    _releasedOnly = f.releasedOnly;
    _levelMin.text = '${f.level.min ?? ''}';
    _levelMax.text = '${f.level.max ?? ''}';
    _atkMin.text = '${f.atk.min ?? ''}';
    _atkMax.text = '${f.atk.max ?? ''}';
    _defMin.text = '${f.def.min ?? ''}';
    _defMax.text = '${f.def.max ?? ''}';
  }

  @override
  void dispose() {
    for (final c in [
      _levelMin, _levelMax, _atkMin, _atkMax, _defMin, _defMax, //
      _archetypeText,
    ]) {
      c.dispose();
    }
    _archetypeFocus.dispose();
    super.dispose();
  }

  IntRange _range(TextEditingController min, TextEditingController max) =>
      IntRange(int.tryParse(min.text), int.tryParse(max.text));

  CardFilter get _filter => CardFilter(
    kind: _kind,
    // Hidden sections must not keep filtering.
    frames: _showMonster ? {..._selectedFrames} : const {},
    abilities: _showMonster ? {..._selectedAbilities} : const {},
    attributes: _showMonster ? {..._selectedAttributes} : const {},
    races: _showMonster ? {..._selectedRaces} : const {},
    level: _showMonster ? _range(_levelMin, _levelMax) : const IntRange(),
    atk: _showMonster ? _range(_atkMin, _atkMax) : const IntRange(),
    def: _showMonster ? _range(_defMin, _defMax) : const IntRange(),
    spellTrapTypes: _showSpellTrap ? {..._selectedSpellTrap} : const {},
    archetype: _archetype,
    banStatus: _ban,
    releasedOnly: _releasedOnly,
    format: _format,
  );

  bool get _showMonster => _kind == null || _kind == CardKind.monster;
  bool get _showSpellTrap => _kind == CardKind.spell || _kind == CardKind.trap;

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleSmall),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  Widget _chips(Map<String, String> options, Set<String> selected) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final MapEntry(:key, :value) in options.entries)
        FilterChip(
          label: Text(value),
          selected: selected.contains(key),
          showCheckmark: false,
          onSelected: (on) =>
              setState(() => on ? selected.add(key) : selected.remove(key)),
        ),
    ],
  );

  Widget _rangeFields(TextEditingController min, TextEditingController max) {
    Widget field(TextEditingController c, String label) => Expanded(
      child: TextField(
        controller: c,
        onChanged: (_) => setState(() {}),
        keyboardType: TextInputType.number,
        // The number keyboard of an iPhone has no key that closes it.
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
        decoration: InputDecoration(labelText: label),
      ),
    );
    return Row(
      children: [
        field(min, context.l10n.from),
        const SizedBox(width: 12),
        field(max, context.l10n.to),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.read<CardRepository>();
    final filter = _filter;
    final count = widget.count(filter);
    Map<String, String> same(Iterable<String> v) => {for (final x in v) x: x};

    return Scaffold(
      appBar: AppBar(
        title: Text(l.filters),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              _read(const CardFilter());
              _format = widget.format;
            }),
            child: Text(l.clear),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(
            l.cardKind,
            Wrap(
              spacing: 8,
              children: [
                for (final (kind, label) in [
                  (null, l.all),
                  (CardKind.monster, l.monster),
                  (CardKind.spell, l.spell),
                  (CardKind.trap, l.trap),
                ])
                  ChoiceChip(
                    label: Text(label),
                    showCheckmark: false,
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
          ),
          if (_showSpellTrap)
            _section(
              l.spellTrapType,
              _chips(
                same(
                  _spellTrapTypes.where(
                    (t) => _kind == CardKind.spell
                        ? t != 'Counter'
                        : const {'Normal', 'Continuous', 'Counter'}.contains(t),
                  ),
                ),
                _selectedSpellTrap,
              ),
            ),
          if (_showMonster) ...[
            _section(l.monsterFrame, _chips(_frames, _selectedFrames)),
            _section(
              l.attribute,
              _chips(same(_attributes), _selectedAttributes),
            ),
            _section(l.levelRange, _rangeFields(_levelMin, _levelMax)),
            _section('ATK', _rangeFields(_atkMin, _atkMax)),
            _section('DEF', _rangeFields(_defMin, _defMax)),
            _section(l.ability, _chips(same(_abilities), _selectedAbilities)),
          ],
          _section(
            l.archetype,
            RawAutocomplete<String>(
              textEditingController: _archetypeText,
              focusNode: _archetypeFocus,
              optionsBuilder: (value) {
                final q = value.text.toLowerCase();
                if (q.isEmpty || value.text == _archetype) return const [];
                return repo.archetypes
                    .where((a) => a.toLowerCase().contains(q))
                    .take(30);
              },
              onSelected: (value) {
                _archetypeFocus.unfocus();
                setState(() => _archetype = value);
              },
              fieldViewBuilder: (context, controller, focus, _) => TextField(
                controller: controller,
                focusNode: focus,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (text) {
                  // Only a name picked from the list counts as a filter.
                  final match = repo.archetypes
                      .where((a) => a.toLowerCase() == text.toLowerCase())
                      .firstOrNull;
                  if (match != _archetype) setState(() => _archetype = match);
                },
                decoration: InputDecoration(
                  suffixIcon: _archetype == null
                      ? null
                      : const Icon(Icons.check),
                ),
              ),
              optionsViewBuilder: (context, onSelected, options) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: 220,
                      maxWidth: math.min(
                        MediaQuery.sizeOf(context).width - 32,
                        408,
                      ),
                    ),
                    child: ListView(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      children: [
                        for (final o in options)
                          ListTile(
                            dense: true,
                            title: Text(o),
                            onTap: () => onSelected(o),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          _section(
            l.banStatus,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<GameFormat>(
                  segments: [
                    for (final f in GameFormat.values)
                      ButtonSegment(value: f, label: Text(f.label)),
                  ],
                  selected: {_format},
                  onSelectionChanged: (s) => setState(() => _format = s.first),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final status in [null, ...BanStatus.values])
                      ChoiceChip(
                        label: Text(
                          status == null ? l.all : banLabel(l, status),
                        ),
                        showCheckmark: false,
                        selected: _ban == status,
                        onSelected: (_) => setState(() => _ban = status),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.releasedOnly(_format.label)),
                  value: _releasedOnly,
                  onChanged: (v) => setState(() => _releasedOnly = v),
                ),
              ],
            ),
          ),
          if (_showMonster)
            _section(l.monsterRace, _chips(same(repo.races), _selectedRaces)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          onPressed: () => Navigator.pop(context, filter),
          // With no exact match, the search still looks for close names.
          child: Text(count == 0 ? l.apply : l.applyCount(count)),
        ),
      ),
    );
  }
}
