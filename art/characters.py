INK="#2B2140"
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n{body}\n</svg>\n'
def save(n,b): open(n+'.svg','w').write(svg(b))

# 주인공 그림은 player.py에서 만든다.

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
