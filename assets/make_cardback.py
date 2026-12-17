# Draws the default card back, an original design. Prints a web page; a 672 x 936 screenshot of it,
# saved as a JPEG, is assets/cardback.jpg.
import math
W,H=672,936; cx,cy=W/2,H/2
def star(n,R,r,rot=0):
    return " ".join(f"{cx+(R if i%2==0 else r)*math.sin(math.pi*i/n+rot):.1f},{cy-(R if i%2==0 else r)*math.cos(math.pi*i/n+rot):.1f}" for i in range(2*n))
g="#d8a75a"; s=[]
for i in range(-14,30):  # lattice
    x=i*48
    s.append(f'<path d="M{x} 0L{x+H*.6:.0f} {H}M{x+H*.6-240:.0f} 0L{x-240} {H}" stroke="#2c5a50" stroke-width="1.6" fill="none"/>')
rays="".join(f'<line x1="{cx+150*math.sin(a):.1f}" y1="{cy-150*math.cos(a):.1f}" x2="{cx+(206 if k%2 else 226)*math.sin(a):.1f}" y2="{cy-(206 if k%2 else 226)*math.cos(a):.1f}" stroke="{g}" stroke-width="{3 if k%2 else 5}" stroke-linecap="round"/>' for k in range(32) for a in [2*math.pi*k/32])
corners="".join(f'<g transform="translate({x},{y}) scale({a},{b})"><path d="M0 92Q0 0 92 0M0 60Q0 0 60 0" fill="none" stroke="{g}" stroke-width="4"/><circle cx="18" cy="18" r="7" fill="{g}"/></g>' for x,y,a,b in((62,62,1,1),(W-62,62,-1,1),(62,H-62,1,-1),(W-62,H-62,-1,-1)))
print(f'''<!doctype html><style>*{{margin:0}}body{{width:{W}px;height:{H}px;overflow:hidden}}</style><svg width="{W}" height="{H}">
<defs><radialGradient id="b" cx="50%" cy="50%" r="72%"><stop offset="0" stop-color="#2b6d5e"/><stop offset=".55" stop-color="#17423a"/><stop offset="1" stop-color="#0b211e"/></radialGradient>
<radialGradient id="c"><stop offset="0" stop-color="#ffcf7a"/><stop offset=".5" stop-color="#c8662a"/><stop offset="1" stop-color="#4a1c12"/></radialGradient>
<clipPath id="k"><rect x="42" y="42" width="{W-84}" height="{H-84}" rx="20"/></clipPath></defs>
<rect width="{W}" height="{H}" fill="#14100d"/><rect x="42" y="42" width="{W-84}" height="{H-84}" rx="20" fill="url(#b)"/>
<g clip-path="url(#k)">{"".join(s)}</g>
<rect x="42" y="42" width="{W-84}" height="{H-84}" rx="20" fill="none" stroke="{g}" stroke-width="5"/><rect x="54" y="54" width="{W-108}" height="{H-108}" rx="13" fill="none" stroke="{g}" stroke-width="1.5"/>
{corners}<circle cx="{cx}" cy="{cy}" r="240" fill="#0f2c27" stroke="{g}" stroke-width="4"/>{rays}
<circle cx="{cx}" cy="{cy}" r="142" fill="#0b211e" stroke="{g}" stroke-width="4"/>
<polygon points="{star(8,128,52,math.pi/8)}" fill="#8a5a2c"/><polygon points="{star(8,132,58)}" fill="{g}"/><circle cx="{cx}" cy="{cy}" r="46" fill="url(#c)" stroke="#14100d" stroke-width="5"/></svg>''')
