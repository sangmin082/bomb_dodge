# 주인공: 안전모를 쓴 동글동글한 네 발 친구. 점 눈에 활짝 웃는 입, 짧은 다리. 오른쪽을 본다.
INK="#2B2140"; BODY="#4CC9F0"; DARK="#2F9FCC"; BELLY="#D9F6FF"
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n{body}\n</svg>\n'
def save(n,b): open(n+'.svg','w').write(svg(b))

def hat(cx, cy, tilt=0, k=0.62):
    # (cx, cy)는 챙의 가운데
    return f'''<g transform="translate({cx} {cy}) rotate({tilt}) scale({k}) translate(-128 -105)">
<path d="M50 104 C50 56 88 24 128 24 C168 24 206 56 206 104Z" fill="#FFC93C" stroke="{INK}" stroke-width="14" stroke-linejoin="round"/>
<path d="M113 28 h30 v74 h-30Z" fill="#FFE08A" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>
<path d="M70 70 C76 54 88 44 100 40" fill="none" stroke="#fff" stroke-width="12" stroke-linecap="round" opacity=".75"/>
<rect x="32" y="92" width="192" height="28" rx="14" fill="#FFB020" stroke="{INK}" stroke-width="14"/>
</g>'''

def leg(x, y, rot, far=False):
    c = DARK if far else BODY
    return f'<rect x="{x-14}" y="{y-8}" width="28" height="42" rx="14" transform="rotate({rot} {x} {y})" fill="{c}" stroke="{INK}" stroke-width="9"/>'

def critter(legs, eyes='dot', mouth='grin', hat_tilt=8, lift=0, lean=0, extras='', hat_dx=0, hat_dy=0):
    nb, nf, fb, ff = legs   # 가까운 뒷다리, 가까운 앞다리, 먼 뒷다리, 먼 앞다리의 각도
    hy = 196
    p = []
    # 꼬리: 동그란 방울
    p.append(f'<circle cx="26" cy="150" r="15" fill="{BODY}" stroke="{INK}" stroke-width="9"/>')
    # 먼 다리
    p.append(leg(92, hy, fb, True) + leg(176, hy, ff, True))
    # 엉덩이와 큰 머리(몸통과 하나로 이어진다)
    p.append(f'<ellipse cx="84" cy="162" rx="58" ry="50" fill="{BODY}" stroke="{INK}" stroke-width="10"/>')
    p.append(f'<circle cx="152" cy="136" r="80" fill="{BODY}" stroke="{INK}" stroke-width="10"/>')
    p.append(f'<ellipse cx="96" cy="166" rx="46" ry="40" fill="{BODY}"/>')
    p.append(f'<path d="M40 176 C56 204 110 212 150 208 C110 204 64 196 40 176Z" fill="{DARK}" opacity=".55"/>')
    # 가까운 다리
    p.append(leg(66, hy, nb) + leg(150, hy, nf))
    # 볼
    p.append(f'<ellipse cx="112" cy="150" rx="13" ry="8" fill="#FF9EB5"/><ellipse cx="216" cy="152" rx="10" ry="7" fill="#FF9EB5"/>')
    # 눈
    if eyes == 'dot':
        p.append(f'<circle cx="126" cy="124" r="11" fill="{INK}"/><circle cx="206" cy="128" r="11" fill="{INK}"/>')
        p.append(f'<circle cx="130" cy="120" r="3.5" fill="#fff"/><circle cx="210" cy="124" r="3.5" fill="#fff"/>')
    elif eyes == 'cross':
        for x, y in ((126, 124), (206, 128)):
            p.append(f'<path d="M{x-10} {y-10} L{x+10} {y+10} M{x+10} {y-10} L{x-10} {y+10}" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>')
    else:
        for x, y in ((126, 128), (206, 132)):
            p.append(f'<path d="M{x-13} {y} Q{x} {y-18} {x+13} {y}" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>')
    # 입
    if mouth == 'grin':
        p.append(f'<path d="M132 152 Q168 164 204 154 C204 190 180 206 164 204 C146 202 132 184 132 152Z" fill="#7A2E4A" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>')
        p.append(f'<path d="M146 186 C154 172 176 172 186 188 C178 200 158 202 146 186Z" fill="#FF8FA8"/>')
    elif mouth == 'wavy':
        p.append(f'<path d="M140 168 q8 -11 16 0 q8 11 16 0 q8 -11 16 0" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>')
    else:
        p.append(f'<path d="M126 148 Q168 162 210 150 C212 198 186 214 166 212 C144 210 124 190 126 148Z" fill="#7A2E4A" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>')
        p.append(f'<path d="M144 190 C154 174 180 174 192 192 C182 206 158 208 144 190Z" fill="#FF8FA8"/>')
    p.append(hat(156 + hat_dx, 74 + hat_dy, hat_tilt))
    inner = '\n'.join(p)
    return f'<g transform="translate(0 {-lift}) rotate({lean} 128 210)">\n{inner}\n</g>\n{extras}'

star = lambda x,y,s=1: f'<path transform="translate({x} {y}) scale({s})" d="M0 -14 l4 10 l10 4 l-10 4 l-4 10 l-4 -10 l-10 -4 l10 -4Z" fill="#FFD23F" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'
soot = f'<ellipse cx="80" cy="170" rx="16" ry="9" fill="{INK}" opacity=".35"/><ellipse cx="176" cy="108" rx="12" ry="7" fill="{INK}" opacity=".3"/><ellipse cx="60" cy="140" rx="9" ry="5" fill="{INK}" opacity=".3"/>'

save('player',       critter((0, 0, 0, 0)))
save('player_walk1', critter((30, -32, -28, 28), lift=5, lean=-3))
save('player_walk2', critter((-28, 28, 30, -32), lift=0, lean=2))
save('player_hurt',  critter((16, -16, -12, 12), eyes='cross', mouth='wavy', hat_tilt=-20, hat_dx=-16, hat_dy=-4, extras=soot + star(236, 50) + star(40, 70, .7)))
save('player_happy', critter((36, -44, 22, -54), eyes='smile', mouth='big', lift=12, lean=-12, extras=star(30, 50, .8) + star(238, 36)))
