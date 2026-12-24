export interface MathEvaluationResult {
  expression: string;
  result: string;
}

type Token =
  | { type: 'number'; value: number }
  | { type: 'operator'; value: '+' | '-' | '*' | '/' | '%' | '^' }
  | { type: 'paren'; value: '(' | ')' };

function tokenize(input: string): Token[] | null {
  const tokens: Token[] = [];
  let index = 0;

  while (index < input.length) {
    const ch = input[index];
    if (/\s/.test(ch)) {
      index += 1;
    } else if (/[0-9.]/.test(ch)) {
      const start = index;
      while (index < input.length && /[0-9.]/.test(input[index])) {
        index += 1;
      }
      if (index < input.length && /[eE]/.test(input[index])) {
        index += 1;
        if (index < input.length && /[+-]/.test(input[index])) {
          index += 1;
        }
        while (index < input.length && /[0-9]/.test(input[index])) {
          index += 1;
        }
      }
      const raw = input.slice(start, index);
      const value = Number(raw);
      if (raw === '.' || !Number.isFinite(value)) {
        return null;
      }
      tokens.push({ type: 'number', value });
    } else if (ch === '+' || ch === '-' || ch === '%' || ch === '^') {
      tokens.push({ type: 'operator', value: ch });
      index += 1;
    } else if (ch === '*' || ch === '×') {
      tokens.push({ type: 'operator', value: '*' });
      index += 1;
    } else if (ch === '/' || ch === '÷') {
      tokens.push({ type: 'operator', value: '/' });
      index += 1;
    } else if (ch === '(' || ch === ')') {
      tokens.push({ type: 'paren', value: ch });
      index += 1;
    } else {
      return null;
    }
  }

  return tokens;
}

function formatNumber(value: number): string {
  if (!Number.isFinite(value)) {
    return '';
  }
  const normalized =
    Math.abs(value) < 1e-12 ? 0 : Number(value.toPrecision(12));
  if (Number.isInteger(normalized)) {
    return String(normalized);
  }
  return normalized.toString();
}

export function evaluateMathExpression(
  rawInput: string,
): MathEvaluationResult | null {
  const trimmed = rawInput.trim().replace(/=\s*$/, '').trim();
  if (!trimmed) {
    return null;
  }

  const tokens = tokenize(trimmed);
  if (!tokens || tokens.length === 0) {
    return null;
  }

  const hasOperator = tokens.some((token) => token.type === 'operator');
  if (!hasOperator) {
    return null;
  }

  let cursor = 0;

  const peek = () => tokens[cursor];
  const consume = () => {
    const token = tokens[cursor];
    cursor += 1;
    return token;
  };

  let parseExpression: () => number | null;

  const parsePrimary = (): number | null => {
    const token = peek();
    if (!token) {
      return null;
    }

    if (token.type === 'number') {
      consume();
      return token.value;
    }

    if (token.type === 'paren' && token.value === '(') {
      consume();
      const inner = parseExpression();
      const closing = consume();
      if (
        inner === null ||
        closing?.type !== 'paren' ||
        closing.value !== ')'
      ) {
        return null;
      }
      return inner;
    }

    return null;
  };

  let parseUnary: () => number | null;

  const parsePower = (): number | null => {
    const base = parsePrimary();
    if (base === null) {
      return null;
    }
    const token = peek();
    if (token?.type === 'operator' && token.value === '^') {
      consume();
      const exponent = parseUnary();
      if (exponent === null) {
        return null;
      }
      return base ** exponent;
    }
    return base;
  };

  parseUnary = (): number | null => {
    const token = peek();
    if (
      token?.type === 'operator' &&
      (token.value === '+' || token.value === '-')
    ) {
      consume();
      const operand = parseUnary();
      if (operand === null) {
        return null;
      }
      return token.value === '-' ? -operand : operand;
    }
    return parsePower();
  };

  const parseMultiplicative = (): number | null => {
    let left = parseUnary();
    if (left === null) {
      return null;
    }

    while (peek()?.type === 'operator') {
      const op = peek() as Extract<Token, { type: 'operator' }>;
      if (op.value !== '*' && op.value !== '/' && op.value !== '%') {
        break;
      }
      consume();
      const right = parseUnary();
      if (right === null) {
        return null;
      }
      if ((op.value === '/' || op.value === '%') && right === 0) {
        return null;
      }
      if (op.value === '*') {
        left *= right;
      } else if (op.value === '/') {
        left /= right;
      } else {
        left %= right;
      }
    }

    return left;
  };

  parseExpression = (): number | null => {
    let left = parseMultiplicative();
    if (left === null) {
      return null;
    }

    while (peek()?.type === 'operator') {
      const op = peek() as Extract<Token, { type: 'operator' }>;
      if (op.value !== '+' && op.value !== '-') {
        break;
      }
      consume();
      const right = parseMultiplicative();
      if (right === null) {
        return null;
      }
      left = op.value === '+' ? left + right : left - right;
    }

    return left;
  };

  const value = parseExpression();
  if (value === null || cursor !== tokens.length || !Number.isFinite(value)) {
    return null;
  }

  const formatted = formatNumber(value);
  if (!formatted) {
    return null;
  }

  return {
    expression: trimmed,
    result: formatted,
  };
}
