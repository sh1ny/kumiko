import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

typedef StyleViolation = ({String rule, int line, int column});

List<StyleViolation> findRawStyles(String source, {required String path}) {
  final parsed = parseString(content: source, path: path);
  final guard = _StyleGuard(parsed.lineInfo);
  parsed.unit.accept(guard);
  return guard.violations;
}

const _colors = {
  'Color',
  'HSLColor',
  'HSVColor',
  'MaterialColor',
  'MaterialAccentColor',
};
const _swatches = {'Colors', 'CupertinoColors'};
const _fonts = {'FontWeight', 'FontStyle'};
const _radii = {'Radius', 'BorderRadius', 'BorderRadiusDirectional'};
const _insets = {'EdgeInsets', 'EdgeInsetsDirectional'};
const _sizes = {
  'SizedBox',
  'Size',
  'BoxConstraints',
  'Container',
  'LimitedBox',
  'ConstrainedBox',
  'BorderSide',
};
const _constructors = {
  ..._colors,
  ..._radii,
  ..._insets,
  ..._sizes,
  'TextStyle',
};
const _dimensions = {
  'width',
  'height',
  'dimension',
  'minWidth',
  'maxWidth',
  'minHeight',
  'maxHeight',
};
const _typeProps = {
  'fontFamily',
  'fontFamilyFallback',
  'fontSize',
  'fontStyle',
  'fontWeight',
  'letterSpacing',
  'wordSpacing',
  'lineHeight',
};
const _gaps = {
  'padding',
  'contentPadding',
  'margin',
  'spacing',
  'runSpacing',
  'gap',
  'strokeWidth',
  'thickness',
  'iconSize',
  'size',
};
const _colorProps = {
  'color',
  'backgroundColor',
  'foregroundColor',
  'shadowColor',
  'fillColor',
  'cursorColor',
  'surfaceTintColor',
};

class _StyleGuard extends RecursiveAstVisitor<void> {
  _StyleGuard(this.lines);

  final LineInfo lines;
  final violations = <StyleViolation>[];

  void _report(AstNode node, String rule) {
    final point = lines.getLocation(node.offset);
    violations.add((
      rule: rule,
      line: point.lineNumber,
      column: point.columnNumber,
    ));
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _call(node, node.constructorName.type.name.lexeme, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _call(node, _callType(node), node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (_swatches.contains(node.prefix.name)) _report(node, 'colour');
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (_swatches.contains(_tail(node.realTarget))) _report(node, 'colour');
    super.visitPropertyAccess(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    final type = _callType(node.parent?.parent);
    final value = node.argumentExpression;
    if (_typeProps.contains(name) ||
        (type == 'TextStyle' && name == 'height')) {
      if (_literal(value) ||
          _someValue(value, (expr) => _fonts.contains(_owner(expr)))) {
        _report(node, 'typography');
      }
    } else if (_gaps.contains(name) ||
        name == 'radius' ||
        name == 'borderRadius') {
      if (_literal(value)) {
        _report(node, _gaps.contains(name) ? 'spacing' : 'radius');
      } else if (_layoutValue(value)) {
        _report(node, 'structural geometry');
      }
    } else if (_colorProps.contains(name) && value is DotShorthandInvocation) {
      _report(node, 'colour');
    }
    super.visitNamedArgument(node);
  }

  void _call(AstNode node, String? type, ArgumentList args) {
    if (_colors.contains(type)) {
      _report(node, 'colour');
    } else if (_insets.contains(type) || _radii.contains(type)) {
      for (final argument in args.arguments) {
        final value = argument.argumentExpression;
        if (_literal(value)) {
          _report(argument, _insets.contains(type) ? 'spacing' : 'radius');
        } else if (_layoutValue(value)) {
          _report(argument, 'structural geometry');
        }
      }
    } else if (_sizes.contains(type)) {
      for (final argument in args.arguments) {
        if (argument is NamedArgument &&
            !_dimensions.contains(argument.name.lexeme)) {
          continue;
        }
        final value = argument.argumentExpression;
        if (_literal(value)) {
          _report(argument, 'size');
        } else if (_layoutValue(value) &&
            !_hasSizedContent(node, type!, args)) {
          _report(argument, 'structural geometry');
        }
      }
    }
  }
}

// Layout constants size child-bearing views and constraints. A gap uses a
// spacing role even if it happens to be the same number. Button hit areas are
// layout too; they come through Size in a button style's bounds.
bool _hasSizedContent(AstNode node, String type, ArgumentList args) {
  if (type == 'Size') {
    final argument = node.parent;
    return argument is NamedArgument &&
        const {
          'minimumSize',
          'maximumSize',
          'fixedSize',
        }.contains(argument.name.lexeme);
  }
  final items = type == 'BoxConstraints' ? node.parent?.parent : args;
  return items is ArgumentList &&
      items.arguments.any(
        (argument) =>
            argument is NamedArgument &&
            argument.name.lexeme == 'child' &&
            argument.argumentExpression is! NullLiteral,
      );
}

String? _callType(AstNode? node) => switch (node) {
  InstanceCreationExpression(:final constructorName) =>
    constructorName.type.name.lexeme,
  MethodInvocation(:final methodName, :final realTarget) =>
    _constructors.contains(methodName.name)
        ? methodName.name
        : _tail(realTarget),
  _ => null,
};

String? _tail(Expression? value) => switch (value) {
  PrefixedIdentifier(:final identifier) => identifier.name,
  PropertyAccess(:final propertyName) => propertyName.name,
  SimpleIdentifier(:final name) => name,
  _ => null,
};

String? _owner(Expression value) => switch (value) {
  PrefixedIdentifier(:final prefix) => prefix.name,
  PropertyAccess(:final realTarget) => _tail(realTarget),
  _ => null,
};

bool _layoutValue(Expression value) =>
    _someValue(value, (expr) => _owner(expr) == 'LayoutGeometry');

bool _literal(Expression value) => _someValue(
  value,
  (expr) =>
      expr is IntegerLiteral || expr is DoubleLiteral || expr is StringLiteral,
);

// Inspect the value branches of an expression, not a condition or other
// control logic. Don't descend into arbitrary widget builds or callback bodies.
bool _someValue(Expression value, bool Function(Expression) matches) {
  if (matches(value)) return true;
  bool scan(Expression child) => _someValue(child, matches);
  return switch (value) {
    ParenthesizedExpression(:final expression) => scan(expression),
    ConditionalExpression(:final thenExpression, :final elseExpression) =>
      scan(thenExpression) || scan(elseExpression),
    BinaryExpression(:final leftOperand, :final rightOperand) =>
      scan(leftOperand) || scan(rightOperand),
    PrefixExpression(:final operand) => scan(operand),
    ListLiteral(:final elements) => elements.whereType<Expression>().any(scan),
    DotShorthandInvocation(:final argumentList) => argumentList.arguments.any(
      (arg) => scan(arg.argumentExpression),
    ),
    _ => false,
  };
}
