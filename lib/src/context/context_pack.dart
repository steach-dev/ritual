import 'dart:io';

import 'package:glob/glob.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/gates/quality_checks.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/skills/skill.dart';

/// Pack sections in priority order. Trimming drops blocks from the end, so the last
/// section goes first and the goal is never dropped.
enum PackSection {
  goal('Goal'),
  rules('Project rules'),
  files('Related files'),
  signatures('APIs those files use'),
  reuse('Existing symbols to reuse before writing new ones');

  const PackSection(this.heading);
  final String heading;
}

typedef PackBlock = ({PackSection section, String text});

/// A deterministic, budgeted markdown context for an agent stage (ARCHITECTURE §3.6).
class ContextPack {
  const ContextPack({
    required this.blocks,
    required this.omitted,
    required this.budgetTokens,
  });

  final List<PackBlock> blocks;

  /// Blocks dropped to fit [budgetTokens].
  final int omitted;
  final int budgetTokens;

  int get tokens => estimateTokens(toMarkdown());

  String toMarkdown() {
    final out = StringBuffer('# Ritual context pack\n');
    PackSection? current;
    for (final block in blocks) {
      if (block.section != current) {
        current = block.section;
        out.write('\n## ${current.heading}\n\n');
      } else {
        out.writeln();
      }
      out.writeln(block.text);
    }
    if (omitted > 0) {
      out.write('\n_$omitted item(s) omitted to fit ~$budgetTokens tokens._\n');
    }
    return out.toString();
  }
}

/// shortcut: chars/4 heuristic, replace with the runner's count endpoint if eval shows
/// >15% budget error.
int estimateTokens(String text) => (text.length / 4).ceil();

const defaultBudgetTokens = 12000;
const _maxFiles = 8;
const _maxFileLines = 300;
const _maxReuse = 15;
const _maxRuleLines = 30;
const _stopWords = {
  'the', 'and', 'for', 'with', 'add', 'adds', 'when', 'from', 'into', 'that', //
  'this', 'should', 'make', 'makes', 'use', 'uses', 'new', 'can', 'are', 'not',
  'all', 'its', 'our', 'your', 'their', 'have', 'has', 'was', 'were', 'will',
};
final _nonWord = RegExp('[^a-z0-9]+');

/// Words of a free-text [goal] that can name files or symbols (plural `s` also stripped).
Set<String> goalWords(String goal) => {
  for (final word in goal.toLowerCase().split(_nonWord))
    if (word.length >= 3 && !_stopWords.contains(word)) ...[
      word,
      if (word.length > 4 && word.endsWith('s'))
        word.substring(0, word.length - 1),
    ],
};

/// The project's decisions as rules an agent can follow, at most [_maxRuleLines] lines.
String conventions(RitualConfig config) => [
  '- Never edit generated files: ${config.generatedGlobs.join(', ')}',
  for (final layer in config.layers)
    '- Layer `${layer.name}` (${layer.paths.join(', ')}) may import: '
        '${layer.mayImport.isEmpty ? 'no other layer' : layer.mayImport.join(', ')}',
  for (final rule in config.rules)
    '- Rule `${rule.id}` (${rule.paths.join(', ')}): ${rule.message}',
  if (config.requireTestsForNewPublicApi) '- New public API needs tests.',
  for (final MapEntry(:key, :value) in config.frameworkOverrides.entries)
    '- New ${key.name} code uses ${value.id}.',
].take(_maxRuleLines).join('\n');

/// Compact, budgeted (~450 tokens) project guardrails injected directly at `SessionStart`
/// so the agent knows layers, design system, custom rules, and skill pitfalls before line 1.
String sessionGuardrailsBrief(
  OpenProject project,
  List<Skill> matchedSkills, {
  int budgetTokens = 500,
}) {
  final catalog = DesignCatalog.of(project.config, project.index);
  final autoChecks = [
    if (project.config.enforcement.levelFor(EnforcedCheck.testTampering) !=
        EnforcementLevel.off)
      'no test deleting/skipping',
    if (project.profile.usesFlutter && project.config.ui.autoSweep)
      'G8 responsive/a11y widget sweep',
    if (project.profile.usesFlutter) 'controller disposal & build() hygiene',
    if (usesLocalization(project.root, project.profile))
      'AppLocalizations strings (no hardcoded UI text)',
  ];
  final sections = [
    'Ritual is active in this project (ritual.yaml, enforce: '
        '${project.config.enforcement.preset.id}).',
    conventions(project.config),
    ?catalog?.rules(),
    if (autoChecks.isNotEmpty) '- Enforced on stop: ${autoChecks.join('; ')}.',
    if (matchedSkills.isNotEmpty)
      'Matching skills (call `ritual_skills` for full idioms):\n'
          '${[for (final skill in matchedSkills) '- ${skill.name}: ${skill.prevents}'].join('\n')}',
    'Call `ritual_similar` before creating new classes/widgets, and `ritual_verify` '
        'before finishing.',
  ];
  final kept = <String>[];
  for (final section in sections) {
    final candidate = [...kept, section].join('\n');
    if (kept.isNotEmpty && estimateTokens(candidate) > budgetTokens) break;
    kept.add(section);
  }
  return kept.join('\n');
}

/// Packs the context for [goal] in [project], trimmed to about [budgetTokens].
ContextPack buildPack(
  OpenProject project,
  String goal, {
  int budgetTokens = defaultBudgetTokens,
  List<String> skills = const [],
}) {
  final words = goalWords(goal);
  final generated = [
    for (final glob in project.config.generatedGlobs) Glob(glob),
  ];
  final bySymbolFile = <String, List<IndexedSymbol>>{};
  for (final symbol in project.index.symbols) {
    (bySymbolFile[symbol.file] ??= []).add(symbol);
  }
  final files = _relatedFiles(
    project.index,
    words,
    bySymbolFile,
    (path) => generated.any((glob) => glob.matches(path)),
  );
  return _trim([
    (section: PackSection.goal, text: goal.trim()),
    (section: PackSection.rules, text: conventions(project.config)),
    if (DesignCatalog.of(project.config, project.index) case final catalog?)
      (section: PackSection.rules, text: catalog.rules()),
    for (final skill in skills) (section: PackSection.rules, text: skill),
    for (final doc in agentDocs)
      if (File('${project.root.path}/$doc') case final file
          when file.existsSync())
        (
          section: PackSection.rules,
          text: 'From $doc:\n\n${file.readAsStringSync().trim()}',
        ),
    for (final path in files)
      (
        section: PackSection.files,
        text: '### $path\n\n```dart\n${_readExcerpt(project.root, path)}\n```',
      ),
    ..._signatures(project.index, files, bySymbolFile),
    ..._reuse(project.index, words, files),
  ], budgetTokens);
}

String _readExcerpt(Directory root, String path) {
  final raw = File('${root.path}/$path').readAsStringSync().trimRight();
  final lines = raw.split('\n');
  if (lines.length <= _maxFileLines) return raw;
  final kept = lines.take(_maxFileLines).join('\n');
  final omitted = lines.length - _maxFileLines;
  return '$kept\n// ... ($omitted more lines omitted)';
}

/// Non-generated files whose path or symbol names share words with the goal, best first.
List<String> _relatedFiles(
  ProjectIndex index,
  Set<String> words,
  Map<String, List<IndexedSymbol>> bySymbolFile,
  bool Function(String path) isGenerated,
) {
  int score(String path) =>
      path.toLowerCase().split(_nonWord).toSet().intersection(words).length +
      [
        for (final symbol in bySymbolFile[path] ?? const <IndexedSymbol>[])
          nameWords(symbol.name).intersection(words).length,
      ].fold(0, (sum, hits) => sum + hits);
  final scored =
      [
        for (final path in index.files.keys)
          if (!isGenerated(path)) (path: path, score: score(path)),
      ].where((file) => file.score > 0).toList()..sort(
        (left, right) => switch (right.score.compareTo(left.score)) {
          0 => left.path.compareTo(right.path),
          final order => order,
        },
      );
  return [for (final file in scored.take(_maxFiles)) file.path];
}

/// Signatures of the symbols in files that [files] depend on directly (one hop).
List<PackBlock> _signatures(
  ProjectIndex index,
  List<String> files,
  Map<String, List<IndexedSymbol>> bySymbolFile,
) {
  final dependencies =
      {for (final path in files) ...?index.files[path]?.dependencies}
          .where(
            (path) => !files.contains(path) && bySymbolFile.containsKey(path),
          )
          .toList()
        ..sort();
  return [
    for (final path in dependencies)
      (
        section: PackSection.signatures,
        text: '`$path`\n${bySymbolFile[path]!.map(_symbolLine).join('\n')}',
      ),
  ];
}

/// Symbols outside [files] that share words with the goal: what the agent should reuse.
List<PackBlock> _reuse(
  ProjectIndex index,
  Set<String> words,
  List<String> files,
) {
  final scored =
      [
        for (final symbol in index.symbols)
          if (!files.contains(symbol.file))
            (
              symbol: symbol,
              score: nameWords(symbol.name).intersection(words).length,
            ),
      ].where((match) => match.score > 0).toList()..sort(
        (left, right) => switch (right.score.compareTo(left.score)) {
          0 => left.symbol.location.compareTo(right.symbol.location),
          final order => order,
        },
      );
  return [
    for (final match in scored.take(_maxReuse))
      (
        section: PackSection.reuse,
        text: '${_symbolLine(match.symbol)} (${match.symbol.location})',
      ),
  ];
}

String _symbolLine(IndexedSymbol symbol) =>
    '- `${symbol.signature}`${symbol.doc == null ? '' : ' — ${symbol.doc}'}';

ContextPack _trim(List<PackBlock> blocks, int budgetTokens) {
  final kept = [...blocks];
  var pack = ContextPack(blocks: kept, omitted: 0, budgetTokens: budgetTokens);
  while (kept.length > 1 && pack.tokens > budgetTokens) {
    kept.removeLast();
    pack = ContextPack(
      blocks: [...kept],
      omitted: blocks.length - kept.length,
      budgetTokens: budgetTokens,
    );
  }
  return pack;
}
