# Grober Klammer-Check für alle Swift-Dateien (kein Compiler in der Cloud-Umgebung).
# Aufruf aus dem Repo-Wurzelverzeichnis: python3 scripts/check_braces.py
import sys,re,glob
def check(path):
    s=open(path).read()
    i=0; n=len(s); stack=[]; line=1
    pairs={')':'(',']':'[','}':'{'}
    while i<n:
        c=s[i]
        if c=='\n': line+=1
        if s.startswith('//',i):
            j=s.find('\n',i); i = n if j<0 else j; continue
        if s.startswith('/*',i):
            j=s.find('*/',i); line+=s[i:j].count('\n'); i=j+2; continue
        if s.startswith('"""',i):
            j=s.find('"""',i+3); line+=s[i:j].count('\n'); i=j+3; continue
        if c=='"':
            # string with interpolation handling
            j=i+1; depth=0
            while j<n:
                if s[j]=='\\' and j+1<n and s[j+1]=='(':
                    # interpolation: find matching paren
                    k=j+2; d=1
                    while k<n and d>0:
                        if s[k]=='(': d+=1
                        elif s[k]==')': d-=1
                        elif s[k]=='"':
                            # nested string inside interpolation
                            k+=1
                            while k<n and s[k]!='"':
                                if s[k]=='\\': k+=1
                                k+=1
                        k+=1
                    j=k; continue
                if s[j]=='\\': j+=2; continue
                if s[j]=='"': break
                if s[j]=='\n': print(f"{path}:{line}: newline in string"); break
                j+=1
            i=j+1; continue
        if c in '([{': stack.append((c,line))
        elif c in ')]}':
            if not stack or stack[-1][0]!=pairs[c]:
                print(f"{path}:{line}: unmatched {c} (stack top {stack[-1] if stack else None})"); return False
            stack.pop()
        i+=1
    if stack: print(f"{path}: unclosed {stack[-3:]}"); return False
    return True
ok=True
for p in sorted(glob.glob('**/*.swift',recursive=True)):
    ok = check(p) and ok
print("ALL OK" if ok else "PROBLEMS")
