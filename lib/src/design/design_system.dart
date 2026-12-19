import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/index/project_index.dart';

/// Folder or package names that mark an in-house design system (`app_ui`, `ui_kit`, …).
final _designName = RegExp(
  r'^(ui|ui_kit|design|design_system|ds|components)$|_(ui|ui_kit|design_system|ds)$',
);

/// Generic layout/structural widgets that a design-system component may return without
/// claiming exclusive ownership of that primitive across the entire app.
const _layoutPrimitives = {
  'Align', 'Center', 'Column', 'ConstrainedBox', 'Container', 'DecoratedBox', //
  'Expanded', 'Flexible', 'GestureDetector', 'InkWell', 'ListView', 'Material',
  'Padding', 'Row', 'Scaffold', 'SingleChildScrollView', 'SizedBox', 'Stack',
  'Wrap',
};

/// Components listed in the pack's rules block, at most this many.
const _maxListed = 20;

/// The project's design system as the index sees it (ARCHITECTURE §3.12).
class DesignCatalog {
  DesignCatalog(this.system, this.components, this.tokens);

  final DesignSystem system;

  /// Widgets under [DesignSystem.components], sorted by name.
  final List<IndexedSymbol> components;

  /// Token constants and `ThemeExtension` classes under [DesignSystem.tokens], sorted by name.
  final List<IndexedSymbol> tokens;

  /// The catalog for [config]'s design system; null when the project has none.
  static DesignCatalog? of(RitualConfig config, ProjectIndex index) {
    final system = config.ui.designSystem;
    if (system == null) return null;
    bool under(List<String> globs, String file) =>
        globs.any((glob) => Glob(glob).matches(file));
    int byName(IndexedSymbol left, IndexedSymbol right) =>
        left.name.compareTo(right.name);
    return DesignCatalog(
      system,
      [
        for (final symbol in index.symbols)
          if (symbol.kind == SymbolKind.widget &&
              under(system.components, symbol.file))
            symbol,
      ]..sort(byName),
      [
        for (final symbol in index.symbols)
          if (_isToken(symbol) && under(system.tokens, symbol.file)) symbol,
      ]..sort(byName),
    );
  }

  /// Framework widget → the component that wraps it (`FilledButton` → `AppButton`); the first
  /// component by name wins when two wrap the same widget.
  late final Map<String, String> wrapMap = () {
    final names = {for (final component in components) component.name};
    final map = <String, String>{};
    for (final component in components) {
      final wrapped = component.builds;
      if (wrapped != null &&
          !names.contains(wrapped) &&
          !_layoutPrimitives.contains(wrapped)) {
        map.putIfAbsent(wrapped, () => component.name);
      }
    }
    return map;
  }();

  /// The rules an agent follows to build UI with this design system.
  String rules() => [
    '- Build UI with the ${system.package ?? 'in-house'} design system: '
        'its components first, its tokens for colors, spacing and text styles.',
    if (components.isNotEmpty)
      '- Components: ${[for (final component in components.take(_maxListed)) component.builds == null ? component.name : '${component.name} (wraps ${component.builds})'].join(', ')}',
    for (final MapEntry(:key, :value) in wrapMap.entries)
      '- Use $value, not $key directly.',
    if (tokens.isNotEmpty)
      '- Tokens: ${[for (final token in tokens.take(_maxListed)) token.name].join(', ')} '
          '(${{for (final token in tokens) token.file}.join(', ')})',
  ].join('\n');
}

bool _isToken(IndexedSymbol symbol) =>
    symbol.kind == SymbolKind.token || symbol.superclass == 'ThemeExtension';

/// What `ritual init` proposes: an in-house package or `lib/` folder with widgets (it wins, since
/// it usually wraps any third-party system), else a known design-system package; null for none.
DesignSystem? proposeDesignSystem(ProjectProfile profile, ProjectIndex index) {
  final tokenFiles = {
    for (final symbol in index.symbols)
      if (_isToken(symbol)) symbol.file,
  }.toList()..sort();
  final widgetFiles = [
    for (final symbol in index.symbols)
      if (symbol.kind == SymbolKind.widget) symbol.file,
  ];
  if (_inHouseCandidates(profile, widgetFiles).firstOrNull
      case (:final root, :final package)?) {
    return DesignSystem(
      package: package,
      components: ['$root/**'],
      tokens: [
        for (final file in tokenFiles)
          if (pathlib.posix.isWithin(root, file)) file,
      ],
    );
  }
  final known = profile.frameworks[FrameworkCategory.design];
  if (known == null) return null;
  return DesignSystem(package: known.packages.first, tokens: tokenFiles);
}

/// Local packages, then `lib/` folders, whose name marks a design system and that hold widgets.
Iterable<({String root, String? package})> _inHouseCandidates(
  ProjectProfile profile,
  List<String> widgetFiles,
) sync* {
  bool hasWidgets(String root) =>
      widgetFiles.any((file) => pathlib.posix.isWithin(root, file));
  for (final MapEntry(key: name, value: folder)
      in profile.localPackages.entries) {
    final root = pathlib.posix.join(folder, 'lib');
    if ((_designName.hasMatch(name) ||
            _designName.hasMatch(pathlib.posix.basename(folder))) &&
        hasWidgets(root)) {
      yield (root: root, package: name);
    }
  }
  final folders = {
    for (final file in widgetFiles)
      if (pathlib.posix.split(file) case ['lib', final folder, _, ...]) folder,
  }.toList()..sort();
  for (final folder in folders.where(_designName.hasMatch)) {
    yield (root: 'lib/$folder', package: null);
  }
}
