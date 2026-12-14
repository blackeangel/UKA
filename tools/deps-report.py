#!/usr/bin/env python3
"""deps-report: which external programs do the UKA scripts run?

    python3 tools/deps-report.py            table for people
    python3 tools/deps-report.py --json     the same data for other programs

It reads the shell code of binary/ (menu, menu.d/*.sh and the worker scripts), takes the first
word of every command (and the command that "xargs" or "find -exec" starts) and sorts it into:

  busybox   "busybox applet ..."                     the applets that come with binary/busybox
  system    an applet name used without "busybox"    comes from the Android system (toybox)
  tool      a program that lives in binary/          the ELF tools (lpmake, simg2img, abr, ...)
  script    another script or python program of UKA

It is a small lexer, not a full shell parser: a "call site" is a command word found in the
text, not a call that runs (one in a branch that never executes counts, a command put
together from variables at run time does not). For these scripts it finds the same command
words as the syntax tree of shfmt (compared once: 2607 of 2607 equal, the commands behind
"xargs" and "-exec" are extra); a new construct in the scripts can still fool it. The point is the trend: when a command is gone from the scripts
its count is zero. docs/DEPENDENCIES.md holds a reading of the numbers.
"""
import collections
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BIN = os.path.join(ROOT, 'binary')

BUILTINS = set("""cd echo printf read set unset export return break continue exit eval exec test [ [[ true false
: . source shift trap wait let local typeset alias unalias type command umask ulimit select case esac if then else
elif fi for while until do done in function time getopts readonly""".split())


def applets():
    path = os.path.join(ROOT, 'tests', 'busybox-applets.txt')
    with open(path, encoding='utf-8') as fh:
        return {w for line in fh if not line.startswith('#') for w in line.split()}


def classify_files():
    elf, scripts = set(), {}
    for name in os.listdir(BIN):
        path = os.path.join(BIN, name)
        if not os.path.isfile(path):
            continue
        with open(path, 'rb') as fh:
            head = fh.read(4)
            fh.seek(0)
            first = fh.readline().decode('utf-8', 'replace').strip()
        if head == b'\x7fELF':
            elf.add(name)
        elif head[:2] == b'#!':
            scripts[name] = first
    return elf, scripts


def matching_paren(s, i):
    """Index of the ")" that closes the "(" before position i (quotes and nesting respected)."""
    depth, quote = 1, None
    while i < len(s):
        c = s[i]
        if quote == "'":
            quote = None if c == "'" else quote
        elif c == '\\':
            i += 1
        elif quote == '"':
            if c == '"':
                quote = None
            elif s.startswith('$(', i):
                i = matching_paren(s, i + 2)
        elif c in '\'"':
            quote = c
        elif c == '(':
            depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(s)


def lex(text):
    """The commands of a shell text as lists of words.

    Quoted text is dropped, but the commands inside $( ) and `...` are kept, also when they sit
    in double quotes, at any depth. Here-document bodies, comments and arithmetic are skipped."""
    commands = []
    words, word = [], []
    quote = None
    heredocs = []          # terminators waiting for the end of the current line
    i, n = 0, len(text)

    def end_word():
        if word:
            words.append(''.join(word))
            word.clear()

    def end_command():
        end_word()
        if words:
            commands.append(list(words))
            words.clear()

    while i < n:
        c = text[i]
        if quote == "'":
            if c == "'":
                quote = None
            i += 1
            continue
        if c == '\\':
            if text[i + 1:i + 2] == '\n':
                i += 2
                continue
            word.append('x')
            i += 2
            continue
        if text.startswith('$((', i):
            word.append('0')
            depth, i = 2, i + 3
            while i < n and depth:
                depth += (text[i] == '(') - (text[i] == ')')
                i += 1
            continue
        if text.startswith('${', i):            # ${name}, ${name:-default}: part of the word
            depth, i = 1, i + 2
            while i < n and depth:
                depth += (text[i] == '{') - (text[i] == '}')
                i += 1
            word.append('0')
            continue
        if text.startswith('$(', i):
            j = matching_paren(text, i + 2)
            commands.extend(lex(text[i + 2:j]))
            word.append('0')
            i = j + 1
            continue
        if c == '`':
            j = text.find('`', i + 1)
            j = n if j < 0 else j
            commands.extend(lex(text[i + 1:j]))
            word.append('0')
            i = j + 1
            continue
        if quote == '"':
            if c == '"':
                quote = None
            else:
                word.append('x')
            i += 1
            continue
        if c in '\'"':
            quote = c
            word.append('x')
            i += 1
            continue
        if c == '#' and not word:
            while i < n and text[i] != '\n':
                i += 1
            continue
        if c == '\n':
            end_command()
            i += 1
            for term in heredocs:       # skip the here-document bodies that began on this line
                while i < n:
                    j = text.find('\n', i)
                    j = n if j < 0 else j
                    line = text[i:j].strip()
                    i = j + 1
                    if line == term:
                        break
            heredocs = []
            continue
        if c in ' \t':
            end_word()
            i += 1
            continue
        m = re.match(r'<<-?\s*[\'"]?(\w+)[\'"]?', text[i:i + 80])
        if m:
            heredocs.append(m.group(1))
            i += m.end()
            continue
        if c in ';&|(){}':
            end_command()
            i += 1
            continue
        word.append(c)
        i += 1
    end_command()
    return commands


XARGS_WITH_ARG = {'-n', '-I', '-P', '-d', '-L', '-s', '-E', '-a'}


def scan():
    busy = applets()
    elf, scripts = classify_files()
    pyfiles = {f for f in os.listdir(BIN) if f.endswith('.py')}
    sources = [os.path.join(BIN, 'menu')]
    sources += sorted(os.path.join(BIN, 'menu.d', f) for f in os.listdir(os.path.join(BIN, 'menu.d')) if f.endswith('.sh'))
    sources += [os.path.join(BIN, f) for f in sorted(scripts)
                if f != 'menu' and 'python' not in scripts[f] and f != 'python31']
    texts, funcs = {}, set()
    for path in sources:
        with open(path, encoding='utf-8', errors='replace') as fh:
            texts[path] = fh.read()
        funcs |= set(re.findall(r'^\s*([A-Za-z_][A-Za-z_0-9]*)\s*\(\)', texts[path], re.M))

    uses = collections.defaultdict(lambda: collections.defaultdict(list))   # kind -> name -> [file, file, ...]

    def record(words, base):
        while words and (re.match(r'^[A-Za-z_][A-Za-z_0-9]*=', words[0]) or words[0] in ('!', 'then', 'do', 'else', 'elif', 'if', 'while', 'until')):
            words = words[1:]
        if not words:
            return
        cmd, via = words[0].rsplit('/', 1)[-1], None     # $UKA_BIN/lpmake, ./pack.sh, "$dir"/busybox
        if cmd == 'busybox' and len(words) > 1:
            via, cmd, words = cmd, words[1], words[1:]
        if '/' in cmd:
            cmd = cmd.rsplit('/', 1)[1]
        if cmd in ('', 'x', '0') or re.match(r'^[\d$<>-]', cmd):
            return
        if cmd in BUILTINS and via != 'busybox':
            return
        if cmd in funcs:
            return
        if not re.match(r'^[A-Za-z_\[][\w.+\[-]*$', cmd):
            return
        if via == 'busybox':
            kind = 'busybox' if cmd in busy else 'busybox-unknown'
        elif cmd in elf:
            kind = 'tool'
        elif cmd in scripts or cmd in pyfiles:
            kind = 'script'
        elif cmd in busy:
            kind = 'system'
        else:
            return   # a word of a message, a generated file name, ...
        uses[kind][cmd].append(base)
        # a command that starts another command: xargs CMD ..., find ... -exec CMD ... ;
        if cmd == 'xargs':
            i = 1
            while i < len(words) and words[i].startswith('-'):
                i += 2 if words[i] in XARGS_WITH_ARG else 1
            record(words[i:], base)
        elif cmd == 'find':
            for i, w in enumerate(words):
                if w in ('-exec', '-execdir', '-ok', '-okdir'):
                    j = i + 1
                    while j < len(words) and words[j] not in (';', '\\;', '+'):
                        j += 1
                    record(words[i + 1:j], base)

    for path, text in texts.items():
        base = os.path.relpath(path, BIN)
        for words in lex(text):
            record(words, base)
    return uses, sorted(elf)


def short(name):
    return name.replace('menu.d/', '').replace('.sh', '')


def table(title, rows, note=''):
    total = sum(len(v) for v in rows.values())
    print('%s: %d names, %d call sites%s' % (title, len(rows), total, note))
    for name, where in sorted(rows.items(), key=lambda kv: (-len(kv[1]), kv[0])):
        per_file = collections.Counter(where)
        top = ', '.join('%s(%d)' % (short(f), n) for f, n in per_file.most_common(3))
        print('  %-16s %4d  in %2d files  %s' % (name, len(where), len(per_file), top))
    print()


def main():
    uses, elf = scan()
    if '--json' in sys.argv[1:]:
        out = {k: {n: sorted(v) for n, v in d.items()} for k, d in uses.items()}
        out['bundled-elf'] = elf
        json.dump(out, sys.stdout, indent=1, sort_keys=True)
        print()
        return
    table('busybox applets run as "busybox NAME"', uses['busybox'])
    table('system commands run by plain name (Android toybox)', uses['system'])
    table('bundled tools run by name', uses['tool'])
    table('other UKA scripts and python programs run by name', uses['script'])
    unused = [t for t in elf if t not in uses['tool'] and t != 'busybox']
    print('bundled ELF files with no command-position call (used through a variable, a path or a text): %s'
          % ', '.join(unused))
    if uses['busybox-unknown']:
        print('\nWARNING: busybox applets that the bundled busybox does not have: %s' % ', '.join(sorted(uses['busybox-unknown'])))


if __name__ == '__main__':
    main()
