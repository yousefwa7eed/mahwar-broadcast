"""Audit: fixed-height ancestor + local vertical padding in button styles."""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), '..', 'lib')
BUTTONS = ('ElevatedButton', 'OutlinedButton', 'TextButton', 'FilledButton',
           'IconButton')
HEIGHT_RE = re.compile(r'\bheight:\s*([0-9]+(?:\.[0-9]+)?)')
PAD_RE = re.compile(
    r'padding:\s*(?:const\s+)?EdgeInsets\.(symmetric|all|only)\s*\(([^)]*)\)')
VERT_RE = re.compile(r'vertical:\s*([0-9]+(?:\.[0-9]+)?)')
TOPBOT_RE = re.compile(r'(?:top|bottom):\s*([0-9]+(?:\.[0-9]+)?)')


def find_calls(src, names):
    """Yield (start_idx, name) for constructor calls like Name( or Name.icon(."""
    for m in re.finditer(r'\b(' + '|'.join(names) + r')(\.icon)?\s*\(', src):
        yield m.start(), m.group(0)


def matching_paren(src, open_idx):
    depth = 0
    i = open_idx
    n = len(src)
    in_str = None
    while i < n:
        c = src[i]
        if in_str:
            if c == '\\':
                i += 2
                continue
            if src.startswith(in_str, i):
                i += len(in_str)
                in_str = None
                continue
        else:
            if c in ('"', "'"):
                in_str = c
            elif src.startswith('//', i):
                j = src.find('\n', i)
                i = n if j == -1 else j
                continue
            elif c == '(':
                depth += 1
            elif c == ')':
                depth -= 1
                if depth == 0:
                    return i
        i += 1
    return n


def line_of(src, idx):
    return src.count('\n', 0, idx) + 1


def main():
    findings = []
    for dirpath, _, files in os.walk(ROOT):
        for fn in files:
            if not fn.endswith('.dart'):
                continue
            path = os.path.join(dirpath, fn)
            src = open(path, encoding='utf-8').read()
            for start, name in find_calls(src, BUTTONS):
                end = matching_paren(src, src.find('(', start))
                body = src[start:end]
                # fixed-height ancestor: the immediate pattern is
                # `SizedBox( width:..., height: NN, child: <Button>(` — so only
                # accept a `height:` that appears BEFORE the last `child:`
                # preceding the button (skips heights inside the button's own
                # subtree like the 20px spinner SizedBox).
                back = src[max(0, start - 160):start]
                cut = back.rfind('child:')
                ancestor = back[:cut] if cut != -1 else back
                hm = None
                for hm in HEIGHT_RE.finditer(ancestor):
                    pass
                height = float(hm.group(1)) if hm else None
                for pm in PAD_RE.finditer(body):
                    kind, args = pm.group(1), pm.group(2)
                    vert = 0.0
                    vm = VERT_RE.search(args)
                    if vm:
                        vert = float(vm.group(1)) * (2 if kind == 'symmetric' else 1)
                    elif kind == 'all':
                        am = re.search(r'([0-9]+(?:\.[0-9]+)?)', args)
                        if am:
                            vert = float(am.group(1)) * 2
                    elif kind == 'only':
                        vert = sum(float(x) for x in TOPBOT_RE.findall(args))
                    if vert > 0:
                        rel = os.path.relpath(path, ROOT)
                        snippet = ' '.join(ancestor.split())[-70:]
                        findings.append((rel, line_of(src, start), name.strip(),
                                         height, vert, snippet))
    print(f'{len(findings)} button styles with vertical padding '
          f'(fixed-height ancestor in brackets):')
    for rel, ln, name, h, v, snippet in sorted(findings):
        htxt = f'H={h:g}' if h else 'no-fixed-H'
        print(f'  {rel}:{ln}  {name}  {htxt}  vpad_total={v:g}  |...{snippet}')


if __name__ == '__main__':
    sys.exit(main())
