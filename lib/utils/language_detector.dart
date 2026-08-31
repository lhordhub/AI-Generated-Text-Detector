class _LangSignature {
  const _LangSignature(this.name, this.patterns);

  final String name;
  final List<RegExp> patterns;
}

final List<_LangSignature> _signatures = [
  _LangSignature('Python', [
    RegExp(r'^\s*def\s+\w+\s*\(.*\)\s*:', multiLine: true),
    RegExp(r'^\s*(import|from)\s+\w+', multiLine: true),
    RegExp(r'^\s*elif\b', multiLine: true),
    RegExp(r'\bself\b'),
    RegExp(r'\bprint\('),
    RegExp(r'^\s*class\s+\w+.*:\s*$', multiLine: true),
    RegExp(r'^\s*#.*$', multiLine: true),
  ]),
  _LangSignature('JavaScript', [
    RegExp(r'\bconst\s+\w+\s*='),
    RegExp(r'\blet\s+\w+\s*='),
    RegExp(r'=>'),
    RegExp(r'\bfunction\s*\w*\s*\('),
    RegExp(r'\bconsole\.log\('),
    RegExp(r'\brequire\('),
    RegExp(r'\bdocument\.'),
  ]),
  _LangSignature('TypeScript', [
    RegExp(r':\s*(string|number|boolean|any|void)\b'),
    RegExp(r'\binterface\s+\w+'),
    RegExp(r'\bexport\s+(default\s+)?(class|function|const)'),
    RegExp(r'<\w+>\s*\('),
    RegExp(r'\bimplements\s+\w+'),
  ]),
  _LangSignature('Java', [
    RegExp(r'\bpublic\s+(static\s+)?(void|class|int|String)\b'),
    RegExp(r'\bSystem\.out\.println\('),
    RegExp(r'\bprivate\s+\w+\s+\w+;'),
    RegExp(r'\bnew\s+\w+\(.*\);'),
    RegExp(r'\bimport\s+java\.'),
  ]),
  _LangSignature('Kotlin', [
    RegExp(r'\bfun\s+\w+\s*\('),
    RegExp(r'\bval\s+\w+\s*[:=]'),
    RegExp(r'\bvar\s+\w+\s*[:=]'),
    RegExp(r'\bprintln\('),
    RegExp(r'\bimport\s+kotlin'),
  ]),
  _LangSignature('C++', [
    RegExp(r'#include\s*<\w+>'),
    RegExp(r'\bstd::\w+'),
    RegExp(r'\bcout\s*<<'),
    RegExp(r'\bnamespace\s+\w+'),
    RegExp(r'::\s*\w+\s*\('),
  ]),
  _LangSignature('C', [
    RegExp(r'#include\s*<\w+\.h>'),
    RegExp(r'\bprintf\s*\('),
    RegExp(r'\bscanf\s*\('),
    RegExp(r'\bmalloc\s*\('),
    RegExp(r'^\s*int\s+main\s*\(', multiLine: true),
  ]),
  _LangSignature('C#', [
    RegExp(r'\busing\s+System'),
    RegExp(r'\bConsole\.WriteLine\('),
    RegExp(r'\bnamespace\s+\w+'),
    RegExp(r'\bpublic\s+(static\s+)?(void|class|int|string)\b'),
    RegExp(r'\bGet;\s*set;'),
  ]),
  _LangSignature('Dart', [
    RegExp(r'\bvoid\s+main\s*\('),
    RegExp(r'\bfinal\s+\w+\s*='),
    RegExp(r'\bWidget\s+build\s*\('),
    RegExp(r'\bimport\s+[\x27\x22]package:'),
    RegExp(r'@override'),
  ]),
  _LangSignature('PHP', [
    RegExp(r'<\?php'),
    RegExp(r'\$\w+\s*='),
    RegExp(r'\becho\s+'),
    RegExp(r'->\w+\('),
    RegExp(r'\bfunction\s+\w+\s*\(\s*\$'),
  ]),
  _LangSignature('Go', [
    RegExp(r'\bfunc\s+\w+\s*\('),
    RegExp(r'\bpackage\s+main'),
    RegExp(r'\bfmt\.Println\('),
    RegExp(r':=\s*'),
    RegExp(r'\bimport\s*\('),
  ]),
  _LangSignature('Ruby', [
    RegExp(r'\bdef\s+\w+.*\n.*\bend\b', dotAll: true),
    RegExp(r'\bputs\s+'),
    RegExp(r'\brequire\s+[\x27\x22]'),
    RegExp(r'\bend\s*$', multiLine: true),
    RegExp(r'@\w+\s*='),
  ]),
  _LangSignature('Swift', [
    RegExp(r'\bfunc\s+\w+\s*\('),
    RegExp(r'\bvar\s+\w+\s*:'),
    RegExp(r'\blet\s+\w+\s*:'),
    RegExp(r'\bimport\s+(Foundation|UIKit|SwiftUI)'),
    RegExp(r'\bprint\('),
  ]),
  _LangSignature('Rust', [
    RegExp(r'\bfn\s+\w+\s*\('),
    RegExp(r'\blet\s+mut\s+\w+'),
    RegExp(r'\bprintln!\('),
    RegExp(r'::<'),
    RegExp(r'\buse\s+std::'),
  ]),
  _LangSignature('SQL', [
    RegExp(r'\bSELECT\s+.+\s+FROM\b', caseSensitive: false),
    RegExp(r'\bINSERT\s+INTO\b', caseSensitive: false),
    RegExp(r'\bCREATE\s+TABLE\b', caseSensitive: false),
    RegExp(r'\bWHERE\b', caseSensitive: false),
    RegExp(r'\bJOIN\b', caseSensitive: false),
  ]),
  _LangSignature('HTML', [
    RegExp(r'<!DOCTYPE html>', caseSensitive: false),
    RegExp(r'<html[\s>]'),
    RegExp(r'<div[\s>]'),
    RegExp(r'<\/\w+>'),
    RegExp(r'<head[\s>]'),
  ]),
  _LangSignature('CSS', [
    RegExp(r'[.#]?[\w-]+\s*\{[^}]*:[^}]*;'),
    RegExp(r'@media\s*\('),
    RegExp(r'\bpx\b'),
    RegExp(r'\bcolor\s*:'),
  ]),
];

String? detectLanguage(String code, {int minScore = 2, int minLength = 12}) {
  final trimmed = code.trim();

  if (trimmed.length < minLength) return null;

  String? bestName;
  int bestScore = 0;

  for (final sig in _signatures) {
    int score = 0;

    for (final pattern in sig.patterns) {
      if (pattern.hasMatch(trimmed)) score++;
    }

    if (score > bestScore) {
      bestScore = score;
      bestName = sig.name;
    }
  }

  if (bestScore < minScore) return null;

  return bestName;
}
