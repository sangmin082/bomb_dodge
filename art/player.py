# 주인공: 안전모를 쓴 작은 네 발 도마뱀. 오른쪽을 본다.
INK="#2B2140"; BODY="#4CC9F0"; DARK="#2F9FCC"; BELLY="#D9F6FF"
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n{body}\n</svg>\n'
def save(n,b): open(n+'.svg','w').write(svg(b))

def hat(cx, cy, tilt=0, k=0.56):
    # 원본 안전모(가로 192)를 줄여 머리 위에 얹는다. (cx, cy)는 챙의 가운데.
    return f'''<g transform="translate({cx} {cy}) rotate({tilt}) scale({k}) translate(-128 -105)">
<path d="M50 104 C50 56 88 24 128 24 C168 24 206 56 206 104Z" fill="#FFC93C" stroke="{INK}" stroke-width="15" stroke-linejoin="round"/>
<path d="M113 28 h30 v74 h-30Z" fill="#FFE08A" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
<path d="M70 70 C76 54 88 44 100 40" fill="none" stroke="#fff" stroke-width="12" stroke-linecap="round" opacity=".75"/>
<rect x="32" y="92" width="192" height="28" rx="14" fill="#FFB020" stroke="{INK}" stroke-width="15"/>
</g>'''

def leg(x, y, rot, far=False):
    c = DARK if far else BODY
    return f'''<g transform="rotate({rot} {x} {y})">
<rect x="{x-13}" y="{y-6}" width="26" height="46" rx="13" fill="{c}" stroke="{INK}" stroke-width="9"/>
<ellipse cx="{x+5}" cy="{y+40}" rx="19" ry="11" fill="{c}" stroke="{INK}" stroke-width="9"/>
</g>'''

def critter(legs, eye='open', mouth='smile', hat_tilt=6, lift=0, lean=0, extras='', hat_dx=0, hat_dy=0):
    nb, nf, fb, ff = legs   # 가까운 뒷다리, 가까운 앞다리, 먼 뒷다리, 먼 앞다리의 각도
    hy = 184
    parts = []
    # 꼬리
    parts.append(f'<path d="M72 168 C40 178 14 158 22 122 C24 112 34 106 42 112" fill="none" stroke="{INK}" stroke-width="34" stroke-linecap="round"/>')
    parts.append(f'<path d="M72 168 C40 178 14 158 22 122 C24 112 34 106 42 112" fill="none" stroke="{BODY}" stroke-width="16" stroke-linecap="round"/>')
    # 먼 다리
    parts.append(leg(96, hy, fb, True) + leg(160, hy, ff, True))
    # 몸통
    parts.append(f'<ellipse cx="118" cy="162" rx="66" ry="42" fill="{BODY}" stroke="{INK}" stroke-width="10"/>')
    parts.append(f'<path d="M66 176 C84 200 150 202 172 178 C150 190 88 190 66 176Z" fill="{BELLY}"/>')
    parts.append(f'<circle cx="92" cy="140" r="9" fill="{DARK}"/><circle cx="118" cy="132" r="7" fill="{DARK}"/><circle cx="72" cy="158" r="6" fill="{DARK}"/>')
    # 가까운 다리
    parts.append(leg(76, hy, nb) + leg(140, hy, nf))
    # 머리: 주둥이 + 둥근 머리
    parts.append(f'<ellipse cx="222" cy="146" rx="26" ry="21" fill="{BODY}" stroke="{INK}" stroke-width="10"/>')
    parts.append(f'<circle cx="182" cy="128" r="52" fill="{BODY}" stroke="{INK}" stroke-width="10"/>')
    parts.append(f'<ellipse cx="216" cy="146" rx="24" ry="16" fill="{BODY}"/>')
    parts.append(f'<path d="M150 150 C160 172 196 176 214 164 C196 168 164 164 150 150Z" fill="{BELLY}"/>')
    parts.append(f'<circle cx="238" cy="138" r="3.5" fill="{INK}"/>')
    parts.append(f'<ellipse cx="170" cy="152" rx="12" ry="7" fill="#FF9EB5"/>')
    if eye == 'open':
        parts.append(f'<ellipse cx="196" cy="122" rx="18" ry="22" fill="#fff" stroke="{INK}" stroke-width="7"/><circle cx="202" cy="125" r="10.5" fill="{INK}"/><circle cx="206" cy="120" r="4" fill="#fff"/>')
    elif eye == 'spiral':
        parts.append(f'<ellipse cx="196" cy="122" rx="18" ry="22" fill="#fff" stroke="{INK}" stroke-width="7"/><path d="M196 122 a4 4 0 1 1 6 -4 a9 9 0 1 1 -14 6 a14 14 0 1 1 20 -12" fill="none" stroke="{INK}" stroke-width="4.5" stroke-linecap="round"/>')
    else:
        parts.append(f'<path d="M180 128 Q196 104 212 128" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>')
    if mouth == 'smile':
        parts.append(f'<path d="M214 156 Q228 164 240 154" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>')
    elif mouth == 'wavy':
        parts.append(f'<path d="M208 158 q5 -7 10 0 q5 7 10 0 q5 -7 10 0" fill="none" stroke="{INK}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>')
    else:
        parts.append(f'<path d="M210 152 Q226 180 242 152Z" fill="#7A2E4A" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>')
    parts.append(hat(180 + hat_dx, 88 + hat_dy, hat_tilt))
    inner = '\n'.join(parts)
    return f'<g transform="translate(0 {-lift}) rotate({lean} 128 200)">\n{inner}\n</g>\n{extras}'

shadow = lambda w=80, o=.0: ''
star = lambda x,y,s=1: f'<path transform="translate({x} {y}) scale({s})" d="M0 -14 l4 10 l10 4 l-10 4 l-4 10 l-4 -10 l-10 -4 l10 -4Z" fill="#FFD23F" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'
soot = f'<ellipse cx="100" cy="176" rx="15" ry="8" fill="{INK}" opacity=".35"/><ellipse cx="150" cy="138" rx="11" ry="6" fill="{INK}" opacity=".35"/><ellipse cx="60" cy="150" rx="9" ry="5" fill="{INK}" opacity=".3"/>'

save('player',       critter((0, 0, 0, 0)))
save('player_walk1', critter((28, -30, -26, 26), lift=4, lean=-3))
save('player_walk2', critter((-26, 26, 28, -30), lift=0, lean=2))
save('player_hurt',  critter((14, -14, -10, 10), eye='spiral', mouth='wavy', hat_tilt=-22, hat_dx=-14, hat_dy=-6, extras=soot + star(236, 60) + star(120, 70, .7)))
save('player_happy', critter((34, -40, 20, -52), eye='smile', mouth='open', lift=14, lean=-14, extras=star(40, 60, .8) + star(232, 40)))
