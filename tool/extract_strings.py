"""Lists every sentence the app shows, for translation.

Run from the repository root:  python3 tool/extract_strings.py
Writes assets/i18n/strings.json: [{"text": "...", "files": ["lib/..."]}, ...], the same shape as the
website's /i18n/strings.json, so the website's Settings > Translations can list the app's
sentences beside its own. Sentences built at run time ('$count orders') cannot be looked up and
are left out.
"""
import json, os, re

# String literals in the places the app's text comes from.
CALLS = r"(?:\bText|\btr|\btrn|\bSnackBar\(content:\s*Text)\(\s*"
NAMED = r"\b(?:label|title|subtitle|message|description|hint|eyebrow|labelText|hintText|helperText|tooltip|errorText|counterText|subject|text)\s*:\s*(?:trn?\()?"
LIT = r"'((?:[^'\\\n]|\\.)*)'|\"((?:[^\"\\\n]|\\.)*)\""
# Small helpers that take their sentence as a plain argument.
HELPERS = r"\b(?:SectionTitle|TagChip|EyebrowPill|SwashText|InlineError|_NavItem|_label|_field|orderField|fieldDecoration|fieldLabel|stepHeader|_section|_row|row|_kv|_spec|_stat|stat|_fact|_note|_legend|_small|_banner|_confirm|_quoted|_inputDecoration|_upload|_item|_tile|_chip|_title)\((?:[^'\"()]{0,60},\s*)?"
PATTERNS = [re.compile(CALLS + LIT), re.compile(NAMED + LIT), re.compile(HELPERS + LIT),
            # A directory category: its code, then the name shown.
            re.compile(r"\bDirectoryCategory\(\s*'[A-Z_]+',\s*" + LIT),
            # Labels of fact rows written as maps: {'Type': ..., if (x) 'Address': ...}.
            re.compile(r"(?:[{,]|\)|^)\s*'([A-Z][A-Za-z][^'\\\n]*)'\s*:\s*(?!')", re.M)]
# Ternaries and returns that pick between sentences: `? 'A' : 'B'`, `return 'A';`, `=> 'A'`.
EXTRA = [re.compile(r"[?:]\s*" + LIT), re.compile(r"\breturn\s+" + LIT + r"\s*;"), re.compile(r"=>\s*" + LIT + r"\s*[,;)]")]

# A value inside a sentence: `${expression}` or `$name`. It becomes a numbered slot, `{1}`,
# and the app matches the sentence with any value there (lib/core/i18n/i18n.dart).
VALUE = re.compile(r"\$\{(?:[^{}]|\{[^{}]*\})*\}|\$[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*")

def as_pattern(s):
    n = [0]
    def slot(_):
        n[0] += 1
        return '{%d}' % n[0]
    return VALUE.sub(slot, s)

def is_sentence(s):
    if not s or '$' in s or len(s) < 2:
        return False
    if not re.search(r"[A-Za-z]{2}", s):
        return False
    # Codes and keys: UPPER_SNAKE, paths, urls, file names, identifiers.
    if re.fullmatch(r"[A-Z0-9_]+", s) or re.match(r"(https?:|/|assets/|package:|[a-z]+[A-Z]\w*$)", s):
        return False
    if re.fullmatch(r"[a-z_.-]+", s) and ' ' not in s:
        return False
    return True

# Not text the reader is shown as a sentence: country names and dial codes, configuration.
SKIP = {'lib/core/network/api_client.dart', 'lib/core/data/country_codes.dart', 'lib/core/config/google_config.dart', 'lib/core/network/api_config.dart',
        # The shipped words of the Expo's dates: the server writes them in both languages.
        'lib/core/i18n/expo_dates.dart'}

found = {}
for d, _, files in os.walk('lib'):
    for f in sorted(files):
        if not f.endswith('.dart'):
            continue
        path = os.path.join(d, f)
        if path in SKIP:
            continue
        src = open(path, encoding='utf-8').read()
        src = re.sub(r"^\s*(//|import ).*$", "", src, flags=re.M)
        for pat in PATTERNS + EXTRA:
            for m in pat.finditer(src):
                text = (m.group(1) if m.group(1) is not None else m.group(2))
                text = text.replace("\\'", "'").replace('\\"', '"').replace('\\n', '\n')
                if '$' in text:
                    text = as_pattern(text)
                    fixed = re.sub(r"\{\d+\}", "", text)
                    # Only sentences: words of their own, not a URL, a path, a key or a lone value.
                    if '$' in text or not re.search(r"[A-Za-z]{3,}", fixed) or re.search(r"https?:|/api/|\{\d+\}/|attr\.|mailto:|receipt-", text):
                        continue
                    if not re.search(r"[A-Za-z]{3,}", fixed):
                        continue
                    found.setdefault(text.strip(), set()).add(path)
                    continue
                if is_sentence(text):
                    found.setdefault(text.strip(), set()).add(path)

out = [{"text": t, "files": sorted(fs)} for t, fs in sorted(found.items())]
os.makedirs('assets/i18n', exist_ok=True)
with open('assets/i18n/strings.json', 'w', encoding='utf-8') as fh:
    json.dump(out, fh, ensure_ascii=False, indent=1)
print(len(out), 'sentences')
