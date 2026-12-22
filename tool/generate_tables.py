import unicodedata, json

forms = {'isolated':{}, 'final':{}, 'initial':{}, 'medial':{}}
lig = {}
for cp in list(range(0xFB50,0xFE00))+list(range(0xFE70,0xFF00)):
    ch = chr(cp)
    d = unicodedata.decomposition(ch)
    if not d: continue
    parts = d.split()
    if parts[0].startswith('<'):
        tag = parts[0][1:-1]
        base = parts[1:]
        if tag in forms and len(base)==1:
            forms[tag][int(base[0],16)] = cp
        elif tag in ('isolated','final') and len(base)==2:
            lig[(int(base[0],16), int(base[1],16), tag)] = cp

def page(name):
    m = {}
    for b in range(256):
        try:
            ch = bytes([b]).decode(name)
        except Exception:
            continue
        if len(ch)==1 and ord(ch) > 0x1F:
            m[ord(ch)] = b
    return m

def dart_map(name, m, per=6):
    items = sorted(m.items())
    lines = [f'const Map<int, int> {name} = {{']
    row = []
    for k,v in items:
        row.append(f'0x{k:04X}: 0x{v:02X}')
        if len(row)==per:
            lines.append('  ' + ', '.join(row) + ',')
            row=[]
    if row: lines.append('  ' + ', '.join(row) + ',')
    lines.append('};')
    return '\n'.join(lines)

out = []
out.append('// GENERATED FILE - do not edit by hand.')
out.append('//')
out.append('// Arabic presentation forms are derived from the Unicode character')
out.append('// database (compatibility decompositions of the U+FB50-U+FDFF and')
out.append('// U+FE70-U+FEFF blocks). Code page tables are derived from the Unicode')
out.append('// Consortium mappings as shipped with Python\'s cp1256/cp864/cp437 codecs.')
out.append('// Regenerate with tool/generate_tables.py.')
out.append('')
out.append('/// Base letter -> its isolated presentation form.')
out.append(dart_map('isolatedForms', forms['isolated']))
out.append('')
out.append('/// Base letter -> its final presentation form.')
out.append(dart_map('finalForms', forms['final']))
out.append('')
out.append('/// Base letter -> its initial presentation form.')
out.append(dart_map('initialForms', forms['initial']))
out.append('')
out.append('/// Base letter -> its medial presentation form.')
out.append(dart_map('medialForms', forms['medial']))
out.append('')
lam_iso = {k[1]:v for k,v in lig.items() if k[0]==0x0644 and k[2]=='isolated'}
lam_fin = {k[1]:v for k,v in lig.items() if k[0]==0x0644 and k[2]=='final'}
out.append('/// Alef variant -> the isolated lam-alef ligature for it.')
out.append(dart_map('lamAlefIsolated', lam_iso))
out.append('')
out.append('/// Alef variant -> the final lam-alef ligature for it.')
out.append(dart_map('lamAlefFinal', lam_fin))
out.append('')
out.append(dart_map('cp437Table', page('cp437')))
out.append('')
out.append(dart_map('cp1256Table', page('cp1256')))
out.append('')
out.append(dart_map('cp864Table', page('cp864')))
open('/workspace/repos/escpos_receipt/lib/src/tables.dart','w').write('\n'.join(out)+'\n')

print('isolated forms:', len(forms['isolated']), 'final:', len(forms['final']), 'initial:', len(forms['initial']), 'medial:', len(forms['medial']))
print('lam-alef ligatures:', len(lig))
print('cp1256 entries:', len(page('cp1256')), 'cp864 entries:', len(page('cp864')))
print('sample: seen initial =', hex(forms['initial'].get(0x0633,0)), 'meem medial =', hex(forms['medial'].get(0x0645,0)))
print('sample: cp864 for seen =', hex(page('cp864').get(0x0633,0)), 'cp1256 for seen =', hex(page('cp1256').get(0x0633,0)))
print('lamAlef isolated for alef:', {hex(k):hex(v) for k,v in lam_iso.items()})
