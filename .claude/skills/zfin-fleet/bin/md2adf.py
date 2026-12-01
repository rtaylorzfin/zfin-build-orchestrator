"""Turn a small Markdown file into ADF (Atlassian Document Format) JSON for Jira.

The opposite of adf2md.py. Jira descriptions and comments must be ADF, so write the text as
Markdown and convert it:

    python3 md2adf.py ticket.md > description.json

Supports: #-headings, paragraphs, `- ` and `1. ` lists (continuation lines indented 3 spaces),
``` code fences (optional language), inline `code` and **bold**. No tables or links; keep the
Markdown to that subset. See docs/jira.md for how to build a create/comment payload around it.
"""
import json,re,sys
def inline(s):
    out=[]
    for part in re.split(r'(`[^`]+`|\*\*[^*]+\*\*)',s):
        if not part: continue
        if part.startswith('`'): out.append({"type":"text","text":part[1:-1],"marks":[{"type":"code"}]})
        elif part.startswith('**'): out.append({"type":"text","text":part[2:-2],"marks":[{"type":"strong"}]})
        else: out.append({"type":"text","text":part})
    return out
def convert(md):
    lines=md.split('\n'); i=0; doc=[]
    while i<len(lines):
        l=lines[i]
        if l.startswith('```'):
            lang=l[3:].strip(); i+=1; buf=[]
            while not lines[i].startswith('```'): buf.append(lines[i]); i+=1
            i+=1; node={"type":"codeBlock","content":[{"type":"text","text":'\n'.join(buf)}]}
            if lang: node["attrs"]={"language":lang}
            doc.append(node); continue
        m=re.match(r'^(#{1,4}) (.*)',l)
        if m: doc.append({"type":"heading","attrs":{"level":len(m.group(1))},"content":inline(m.group(2))}); i+=1; continue
        if re.match(r'^(- |\d+\. )',l):
            ordered=bool(re.match(r'^\d+\. ',l)); items=[]
            while i<len(lines) and re.match(r'^(- |\d+\. |   )',lines[i]) and lines[i].strip():
                if re.match(r'^(- |\d+\. )',lines[i]):
                    items.append(re.sub(r'^(- |\d+\. )','',lines[i]))
                else: items[-1]+=' '+lines[i].strip()
                i+=1
            doc.append({"type":"orderedList" if ordered else "bulletList","content":[{"type":"listItem","content":[{"type":"paragraph","content":inline(t)}]} for t in items]}); continue
        if not l.strip(): i+=1; continue
        buf=[l]; i+=1
        while i<len(lines) and lines[i].strip() and not re.match(r'^(#|- |\d+\. |```)',lines[i]): buf.append(lines[i]); i+=1
        doc.append({"type":"paragraph","content":inline(' '.join(buf))})
    return {"type":"doc","version":1,"content":doc}
if __name__=='__main__':
    print(json.dumps(convert(open(sys.argv[1]).read())))
