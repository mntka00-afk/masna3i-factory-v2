import io

p = '/workspace/ar/printing_v1.js'
s = open(p, encoding='utf-8').read()
lines = s.split('\n')
idx = [i for i, l in enumerate(lines) if 'inv-head' in l]
assert len(idx) == 1, idx
i = idx[0]
line = lines[i]

a = "factoryBlock + '<div class=\"inv-title\">"
b = "factoryBlock + chioutBlock + '<div class=\"inv-title\">"
assert a in line
line = line.replace(a, b)

c = "' + waBlock + '</div>' + chioutBlock + '</header>'"
d = "'</div>' + waBlock + '</header>'"
assert c in line, line[-200:]
line = line.replace(c, d)

lines[i] = line
open(p, 'w', encoding='utf-8').write('\n'.join(lines))
print('reordered ok')
print(lines[i][:260])
