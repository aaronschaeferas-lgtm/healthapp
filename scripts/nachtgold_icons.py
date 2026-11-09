# Erzeugt Views/Components/Nachtgold/NGIcon.swift aus den Icon-Pfaden in design/nachtgold/components/bundle.js.
# Aufruf: python3 scripts/nachtgold_icons.py HealthMetricsApp/HealthMetricsApp/Views/Components/Nachtgold/NGIcon.swift
import re, math, json, sys
import os
src=open(os.path.join(os.path.dirname(__file__),'..','design','nachtgold','components','bundle.js')).read()
def grab(name):
    a=src.index('var %s = {'%name); b=src.index('};',a)
    body=src[a:b]
    return dict(re.findall(r"\s*'?([\w-]+)'?: '([^']*)'",body))
STROKE=grab('STROKE'); FILLED=grab('FILLED')
num=re.compile(r'-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?')
def tokens(d):
    for m in re.finditer(r'[MmLlHhVvCcSsQqTtAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?',d):
        yield m.group(0)
def arc_to_cubic(x1,y1,rx,ry,phi,fa,fs,x2,y2):
    if rx==0 or ry==0: return [('L',x2,y2)]
    phi=math.radians(phi); c,s=math.cos(phi),math.sin(phi)
    dx,dy=(x1-x2)/2,(y1-y2)/2
    x1p=c*dx+s*dy; y1p=-s*dx+c*dy
    rx,ry=abs(rx),abs(ry)
    lam=x1p**2/rx**2+y1p**2/ry**2
    if lam>1: rx*=math.sqrt(lam); ry*=math.sqrt(lam)
    num_=rx*rx*ry*ry-rx*rx*y1p*y1p-ry*ry*x1p*x1p
    den=rx*rx*y1p*y1p+ry*ry*x1p*x1p
    co=math.sqrt(max(0,num_/den)) if den else 0
    if fa==fs: co=-co
    cxp=co*rx*y1p/ry; cyp=-co*ry*x1p/rx
    cx=c*cxp-s*cyp+(x1+x2)/2; cy=s*cxp+c*cyp+(y1+y2)/2
    def ang(ux,uy,vx,vy):
        a=math.atan2(ux*vy-uy*vx,ux*vx+uy*vy); return a
    t1=ang(1,0,(x1p-cxp)/rx,(y1p-cyp)/ry)
    dt=ang((x1p-cxp)/rx,(y1p-cyp)/ry,(-x1p-cxp)/rx,(-y1p-cyp)/ry)
    if not fs and dt>0: dt-=2*math.pi
    if fs and dt<0: dt+=2*math.pi
    n=max(1,int(math.ceil(abs(dt)/(math.pi/2)-1e-9)))
    seg=dt/n; out=[]
    k=4/3*math.tan(seg/4)
    for i in range(n):
        a1=t1+i*seg; a2=a1+seg
        def pt(a): 
            x=rx*math.cos(a); y=ry*math.sin(a)
            return (c*x-s*y+cx, s*x+c*y+cy)
        def der(a):
            x=-rx*math.sin(a); y=ry*math.cos(a)
            return (c*x-s*y, s*x+c*y)
        p1=pt(a1);p2=pt(a2);d1=der(a1);d2=der(a2)
        out.append(('C',p1[0]+k*d1[0],p1[1]+k*d1[1],p2[0]-k*d2[0],p2[1]-k*d2[1],p2[0],p2[1]))
    return out
def parse(d):
    t=list(tokens(d)); i=0; cmds=[]; cx=cy=0; sx=sy=0; cmd=None; lastc=None
    def nums(n):
        nonlocal i
        v=[float(x) for x in t[i:i+n]]; i+=n; return v
    while i<len(t):
        if re.match(r'[A-Za-z]',t[i]): cmd=t[i]; i+=1
        elif cmd in ('M','m') : cmd='L' if cmd=='M' else 'l'
        C=cmd.upper(); rel=cmd.islower()
        if C=='Z':
            cmds.append(('Z',)); cx,cy=sx,sy; lastc=None; continue
        if C=='M':
            x,y=nums(2)
            if rel: x+=cx;y+=cy
            cmds.append(('M',x,y)); cx,cy=sx,sy=x,y; lastc=None
            cmd='l' if rel else 'L'; continue
        if C=='L':
            x,y=nums(2)
            if rel:x+=cx;y+=cy
            cmds.append(('L',x,y)); cx,cy=x,y; lastc=None
        elif C=='H':
            x,=nums(1); x=x+cx if rel else x; cmds.append(('L',x,cy)); cx=x; lastc=None
        elif C=='V':
            y,=nums(1); y=y+cy if rel else y; cmds.append(('L',cx,y)); cy=y; lastc=None
        elif C=='C':
            a=nums(6)
            if rel: a=[a[j]+(cx if j%2==0 else cy) for j in range(6)]
            cmds.append(('C',*a)); lastc=(a[2],a[3]); cx,cy=a[4],a[5]
        elif C=='S':
            a=nums(4)
            if rel: a=[a[j]+(cx if j%2==0 else cy) for j in range(4)]
            c1=(2*cx-lastc[0],2*cy-lastc[1]) if lastc else (cx,cy)
            cmds.append(('C',c1[0],c1[1],*a)); lastc=(a[0],a[1]); cx,cy=a[2],a[3]
        elif C=='Q':
            a=nums(4)
            if rel: a=[a[j]+(cx if j%2==0 else cy) for j in range(4)]
            cmds.append(('Q',*a)); cx,cy=a[2],a[3]; lastc=None
        elif C=='A':
            rx,ry,ph,fa,fs,x,y=nums(7)
            if rel:x+=cx;y+=cy
            cmds+=arc_to_cubic(cx,cy,rx,ry,ph,int(fa),int(fs),x,y); cx,cy=x,y; lastc=None
        else: raise Exception(cmd)
    return cmds
def f(v):
    s=('%.3f'%v).rstrip('0').rstrip('.')
    return '0' if s in('-0','') else s
def swift(cmds):
    out=[]
    for c in cmds:
        if c[0]=='M': out.append(f'p.move(to: P({f(c[1])}, {f(c[2])}))')
        elif c[0]=='L': out.append(f'p.addLine(to: P({f(c[1])}, {f(c[2])}))')
        elif c[0]=='C': out.append(f'p.addCurve(to: P({f(c[5])}, {f(c[6])}), control1: P({f(c[1])}, {f(c[2])}), control2: P({f(c[3])}, {f(c[4])}))')
        elif c[0]=='Q': out.append(f'p.addQuadCurve(to: P({f(c[3])}, {f(c[4])}), control: P({f(c[1])}, {f(c[2])}))')
        elif c[0]=='Z': out.append('p.closeSubpath()')
    return out
def svgback(cmds):
    o=[]
    for c in cmds:
        o.append(c[0]+' '+' '.join(f(x) for x in c[1:]))
    return ' '.join(o)
def camel(n): 
    parts=n.split('-'); return parts[0]+''.join(x.capitalize() for x in parts[1:])
allp={**{k:(v,False) for k,v in STROKE.items()},**{k:(v,True) for k,v in FILLED.items()}}
names=list(allp)
lines=[]
lines.append('import SwiftUI\n')
lines.append('// Nachtgold-Icons (README „Ikonografie“): eigene Strich-Icons im 24er-Raster, Strich 1,9, runde Enden;')
lines.append('// Play, Pause, Stop, heart-fill und star-fill gefüllt. Pfade 1:1 aus `design/nachtgold/components/bundle.js`')
lines.append('// (`STROKE`/`FILLED`), Bögen als Bézierkurven. Erzeugt per Skript – nicht von Hand ändern, sondern neu erzeugen.')
lines.append('// AyriAI hat kein Icon, sondern den `NGAiOrb`. Keine Emoji.\n')
lines.append('enum NGIconName: String, CaseIterable, Identifiable {')
KEYWORDS={'repeat','switch','case','default','in','is','as','for','while','if','else','return','true','false'}
lines.append('    case '+', '.join(('`'+camel(n)+'`') if camel(n) in KEYWORDS else camel(n) for n in names))
lines.append('\n    var id: String { rawValue }\n')
lines.append('    /// Gefüllt statt gezeichnet.')
lines.append('    var isFilled: Bool {\n        switch self {\n        case '+', '.join('.'+camel(n) for n in names if allp[n][1])+': return true\n        default: return false\n        }\n    }\n}\n')
lines.append('/// Pfad eines Icons im 24-pt-Raster, auf das Zielrechteck skaliert.')
lines.append('struct NGIconShape: Shape {\n    let name: NGIconName\n')
lines.append('    func path(in rect: CGRect) -> Path {')
lines.append('        let scale = min(rect.width, rect.height) / 24')
lines.append('        let offset = CGPoint(x: rect.midX - 12 * scale, y: rect.midY - 12 * scale)')
lines.append('        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint {\n            CGPoint(x: offset.x + x * scale, y: offset.y + y * scale)\n        }')
lines.append('        var p = Path()\n        switch name {')
for n in names:
    lines.append(f'        case .{camel(n)}:')
    for st in swift(parse(allp[n][0])): lines.append('            '+st)
lines.append('        }\n        return p\n    }\n}\n')
lines.append('''/// Ein Icon in Textfarbe (`foregroundStyle`). `label` macht es für VoiceOver sichtbar, sonst ist es dekorativ.
struct NGIcon: View {
    let name: NGIconName
    var size: CGFloat = 22
    var strokeWidth: CGFloat = 1.9
    var label: String?

    var body: some View {
        Group {
            if name.isFilled {
                NGIconShape(name: name).fill(style: FillStyle(eoFill: false))
            } else {
                NGIconShape(name: name)
                    .stroke(style: StrokeStyle(lineWidth: strokeWidth * size / 24, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(label == nil)
        .accessibilityLabel(label ?? "")
    }
}
''')
open(sys.argv[1] if len(sys.argv)>1 else 'NGIcon.swift','w').write('\n'.join(lines))
print(len(names))
