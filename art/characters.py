INK="#2B2140"
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n{body}\n</svg>\n'
def save(n,b): open(n+'.svg','w').write(svg(b))

def hat(tilt=0, cx=128):
    return f'''<g transform="rotate({tilt} {cx} 104)">
<path d="M{cx-78} 104 C{cx-78} 56 {cx-40} 24 {cx} 24 C{cx+40} 24 {cx+78} 56 {cx+78} 104Z" fill="#FFC93C" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
<path d="M{cx-15} 26 h30 v76 h-30Z" fill="#FFE08A" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>
<path d="M{cx-58} 70 C{cx-52} 54 {cx-40} 44 {cx-28} 40" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" opacity=".75"/>
<rect x="{cx-96}" y="92" width="192" height="26" rx="13" fill="#FFB020" stroke="{INK}" stroke-width="10"/>
</g>'''

def body(lean=0):
    return f'''<g transform="rotate({lean} 128 230)">
<path d="M44 152 C44 98 82 70 128 70 C174 70 212 98 212 152 C212 202 178 228 128 228 C78 228 44 202 44 152Z" fill="#4CC9F0" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>
<path d="M62 176 C74 204 102 216 128 216 C158 216 184 204 194 176 C176 196 80 196 62 176Z" fill="#35B3DE"/>
<ellipse cx="128" cy="190" rx="34" ry="22" fill="#BFEFFF" opacity=".55"/>
</g>'''

def foot(x,y,rot=0): return f'<ellipse cx="{x}" cy="{y}" rx="28" ry="15" transform="rotate({rot} {x} {y})" fill="#2F9FCC" stroke="{INK}" stroke-width="9"/>'
def hand(x,y): return f'<circle cx="{x}" cy="{y}" r="17" fill="#4CC9F0" stroke="{INK}" stroke-width="9"/>'
def eye(x,y,dx=3,dy=3):
    return f'<ellipse cx="{x}" cy="{y}" rx="19" ry="23" fill="#fff" stroke="{INK}" stroke-width="7"/><circle cx="{x+dx}" cy="{y+dy}" r="10.5" fill="{INK}"/><circle cx="{x+dx+4}" cy="{y+dy-5}" r="4" fill="#fff"/>'
def cheeks(dx=0): return f'<ellipse cx="{74+dx}" cy="170" rx="13" ry="8" fill="#FF9EB5"/><ellipse cx="{182+dx}" cy="170" rx="13" ry="8" fill="#FF9EB5"/>'

# 서 있는 모습 (정면)
save('player', foot(92,228)+foot(164,228)+body()+hand(40,172)+hand(216,172)+cheeks()+eye(98,146)+eye(158,146)
     +f'<path d="M112 182 Q128 198 144 182" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'+hat())
# 걷는 모습 두 장 (오른쪽을 본다)
def walk(a):
    f1 = foot(96,226,-18)+foot(176,222,14) if a else foot(84,222,14)+foot(166,228,-10)
    h1 = hand(48,178)+hand(214,158) if a else hand(44,160)+hand(220,180)
    return (f1+body(4)+h1+cheeks(10)+eye(112,146,7,3)+eye(170,146,7,3)
            +f'<path d="M132 184 Q146 196 160 184" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'
            +hat(5,134))
save('player_walk1', walk(True)); save('player_walk2', walk(False))
# 맞은 모습: 빙글빙글 눈, 그을음, 비뚤어진 헬멧
spiral=lambda x,y: f'<ellipse cx="{x}" cy="{y}" rx="19" ry="23" fill="#fff" stroke="{INK}" stroke-width="7"/><path d="M{x} {y} m0 0 a4 4 0 1 1 6 -4 a9 9 0 1 1 -14 6 a14 14 0 1 1 20 -12" fill="none" stroke="{INK}" stroke-width="4.5" stroke-linecap="round"/>'
save('player_hurt', foot(88,228,8)+foot(168,228,-8)+body()+hand(36,150)+hand(220,150)
     +'<ellipse cx="70" cy="196" rx="16" ry="9" fill="#2B2140" opacity=".35"/><ellipse cx="190" cy="120" rx="14" ry="8" fill="#2B2140" opacity=".35"/><ellipse cx="170" cy="206" rx="11" ry="6" fill="#2B2140" opacity=".3"/>'
     +spiral(98,148)+spiral(158,148)
     +f'<path d="M106 190 q7 -10 14 0 q7 10 14 0 q7 -10 14 0" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>'
     +hat(-16,120)
     +f'<path d="M206 40 l5 12 l12 5 l-12 5 l-5 12 l-5 -12 l-12 -5 l12 -5Z" fill="#FFD23F" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>'
     +f'<path d="M36 70 l3 8 l8 3 l-8 3 l-3 8 l-3 -8 l-8 -3 l8 -3Z" fill="#FFD23F" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>')
# 기뻐하는 모습: 웃는 눈, 만세
smile=lambda x,y: f'<path d="M{x-16} {y+6} Q{x} {y-18} {x+16} {y+6}" fill="none" stroke="{INK}" stroke-width="8" stroke-linecap="round"/>'
save('player_happy', foot(92,228)+foot(164,228)+body()+cheeks()
     +smile(98,148)+smile(158,148)
     +f'<path d="M106 176 Q128 214 150 176Z" fill="#7A2E4A" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/><path d="M116 194 Q128 204 140 194 Q128 188 116 194Z" fill="#FF7A9A"/>'
     +hat()+hand(24,74)+hand(232,74))

# --- 세계마다 하나씩, 길 밖을 꾸미는 그림 ---
def o(w=9): return f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'
shadow='<ellipse cx="128" cy="226" rx="78" ry="16" fill="#2B2140" opacity=".22"/>'
save('decor_0', shadow+f'''<path d="M40 214 C22 170 50 138 82 146 C80 104 132 82 160 118 C196 104 236 144 216 190 C226 204 220 216 210 218Z" fill="#3E9A45" {o()}/>
<path d="M70 196 C64 174 78 162 94 166" fill="none" stroke="#7FD16B" stroke-width="9" stroke-linecap="round"/>
<circle cx="150" cy="150" r="13" fill="#FF7A9A" {o(6)}/><circle cx="150" cy="150" r="4" fill="#FFD23F"/>
<circle cx="104" cy="186" r="11" fill="#fff" {o(6)}/><circle cx="104" cy="186" r="3.5" fill="#FFD23F"/>
<circle cx="188" cy="186" r="10" fill="#FFD23F" {o(6)}/>''')
save('decor_1', shadow+f'''<path d="M104 222 V70 C104 36 152 36 152 70 V222Z" fill="#4FA35A" {o()}/>
<path d="M104 150 H74 C56 150 50 136 50 122 V104 C50 86 78 86 78 104 V118 H104Z" fill="#4FA35A" {o()}/>
<path d="M152 178 H184 C202 178 208 164 208 150 V124 C208 106 180 106 180 124 V146 H152Z" fill="#4FA35A" {o()}/>
<path d="M120 76 V200" stroke="#8ED08A" stroke-width="7" stroke-linecap="round" fill="none"/>
<circle cx="128" cy="44" r="13" fill="#FF7A9A" {o(6)}/>''')
save('decor_2', shadow+f'''<rect x="116" y="188" width="24" height="36" fill="#8A5A3C" {o()}/>
<path d="M128 26 L190 108 H160 L206 164 H172 L214 208 H42 L84 164 H50 L96 108 H66Z" fill="#3F8F74" {o()}/>
<path d="M128 26 L154 62 Q128 78 102 62Z" fill="#fff" {o(7)}/>
<path d="M84 110 Q110 126 128 112 Q150 128 172 110 L160 108 H96Z" fill="#fff"/>
<path d="M66 166 Q98 184 128 168 Q160 186 190 166 L172 164 H84Z" fill="#fff"/>''')
save('decor_3', shadow+f'''<path d="M36 220 L62 140 L104 108 L132 60 L170 112 L206 138 L224 220Z" fill="#5A4442" {o()}/>
<path d="M132 60 L150 120 L118 150 L140 220 H100 L92 160 L104 108Z" fill="#6E5552"/>
<path d="M150 220 L156 176 L176 160 L186 220Z" fill="#FF7A1A" {o(6)}/>
<path d="M70 220 L76 186 L92 196 L88 220Z" fill="#FFB020" {o(6)}/>
<path d="M120 112 L134 84" stroke="#9A807C" stroke-width="7" stroke-linecap="round" fill="none"/>''')
save('decor_4', shadow+f'''<rect x="118" y="86" width="20" height="138" rx="6" fill="#4A5278" {o()}/>
<rect x="100" y="210" width="56" height="16" rx="8" fill="#3A4166" {o()}/>
<circle cx="128" cy="62" r="54" fill="#FFE08A" opacity=".28"/>
<path d="M92 86 L102 36 H154 L164 86Z" fill="#FFD23F" {o()}/>
<path d="M96 36 H160 L150 20 H106Z" fill="#3A4166" {o()}/>
<path d="M112 46 V76" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".8" fill="none"/>''')
save('decor_5', f'''<ellipse cx="128" cy="140" rx="112" ry="26" transform="rotate(-18 128 140)" fill="none" stroke="{INK}" stroke-width="20"/>
<ellipse cx="128" cy="140" rx="112" ry="26" transform="rotate(-18 128 140)" fill="none" stroke="#FFD23F" stroke-width="9"/>
<circle cx="128" cy="140" r="70" fill="#B58CFF" {o()}/>
<path d="M70 120 C92 104 150 100 190 112" fill="none" stroke="#D6C2FF" stroke-width="11" stroke-linecap="round"/>
<path d="M68 160 C100 174 160 172 192 156" fill="none" stroke="#8A5FE0" stroke-width="11" stroke-linecap="round"/>
<path d="M22 176 A112 26 -18 0 0 234 104" fill="none" stroke="{INK}" stroke-width="20" stroke-linecap="round"/>
<path d="M22 176 A112 26 -18 0 0 234 104" fill="none" stroke="#FFD23F" stroke-width="9" stroke-linecap="round"/>
<path d="M212 38 l5 11 l11 5 l-11 5 l-5 11 l-5 -11 l-11 -5 l11 -5Z" fill="#fff" {o(4)}/>''')
