import re
text = open('mcgraw_full.txt', encoding='utf-8').read()
matches = re.finditer(r'\n\s*(\d+)\.\s+(.*?)\n\s*\(A\)\s+', text, re.DOTALL)
count = 0
for m in matches:
    print(repr(m.group(0)[:100]))
    count += 1
    if count > 3: break
