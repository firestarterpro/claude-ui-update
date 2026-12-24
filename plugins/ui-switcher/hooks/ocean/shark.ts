// Shark art drawn by Meta AI, facing right, centred on 0,0.
export const SHARK_DEFS = `
<linearGradient id="shark-body" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#526c7b"/><stop offset="0.42" stop-color="#75909d"/><stop offset="0.74" stop-color="#9db3b9"/><stop offset="1" stop-color="#c3d4d6"/></linearGradient>
<linearGradient id="shark-belly" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#edf2f1"/><stop offset="1" stop-color="#b7c9cd"/></linearGradient>
<linearGradient id="shark-fin" x1="0" y1="0" x2="0.7" y2="1"><stop offset="0" stop-color="#6b8593"/><stop offset="1" stop-color="#3f5766"/></linearGradient>
<radialGradient id="shark-sheen" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffffff" stop-opacity="0.2"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>`

export const SHARK = `
<path d="M94 19 C76 39 50 59 18 71 C31 47 49 29 69 19 C78 15 88 15 94 19 Z" fill="#405968" opacity="0.72"/>
<g class="tail" style="transform-origin:-98px 0px">
<path d="M-74 -13 C-104 -16 -128 -28 -150 -46 C-163 -57 -176 -66 -185 -72 C-178 -49 -166 -24 -152 -5 C-159 13 -163 32 -166 50 C-152 34 -136 20 -117 13 C-102 8 -86 10 -74 12 Z" fill="url(#shark-fin)"/>
<path d="M-150 -46 C-163 -57 -176 -66 -185 -72 C-179 -52 -169 -29 -156 -11 C-164 -24 -158 -38 -150 -46 Z" fill="#ffffff" opacity="0.1"/>
<path d="M-152 -5 C-159 13 -163 32 -166 50 C-156 36 -145 24 -133 16 C-143 10 -149 2 -152 -5 Z" fill="#d7e3e4" opacity="0.28"/>
<path d="M-138 -1 C-124 -3 -110 -3 -98 -1" fill="none" stroke="#2f4654" stroke-width="3" stroke-linecap="round" opacity="0.35"/>
</g>
<path d="M-86 -23 C-80 -37 -72 -45 -63 -48 C-61 -38 -56 -29 -49 -24 C-61 -27 -74 -27 -86 -23 Z" fill="url(#shark-fin)"/>
<path d="M-84 19 C-79 31 -71 40 -61 44 C-59 34 -54 26 -47 21 C-59 24 -72 23 -84 19 Z" fill="#4c6575"/>
<path d="M-18 35 C-28 45 -40 53 -52 58 C-47 47 -43 38 -41 31 C-34 34 -26 35 -18 35 Z" fill="#4c6575"/>
<path d="M-4 -39 C6 -65 17 -84 30 -96 C36 -77 45 -57 59 -41 C39 -47 16 -46 -4 -39 Z" fill="url(#shark-fin)"/>
<path d="M8 -58 C15 -74 22 -86 30 -96 C28 -78 24 -61 18 -47 C14 -50 10 -54 8 -58 Z" fill="#ffffff" opacity="0.12"/>
<path d="M170 0 C161 -13 140 -26 110 -34 C72 -44 22 -47 -24 -42 C-58 -38 -86 -26 -101 -13 C-106 -8 -106 6 -100 12 C-82 25 -48 34 -4 37 C52 40 106 32 141 18 C156 12 166 6 170 0 Z" fill="url(#shark-body)"/>
<ellipse cx="35" cy="-12" rx="105" ry="25" transform="rotate(-3 35 -12)" fill="url(#shark-sheen)"/>
<path d="M150 -15 C118 -32 62 -41 0 -39 C-48 -37 -86 -26 -104 -11 C-82 -22 -45 -29 5 -30 C62 -31 116 -25 150 -15 Z" fill="#ffffff" opacity="0.1"/>
<path d="M169 0 C160 10 140 20 105 28 C55 38 -10 38 -55 30 C-75 26 -90 20 -100 13 C-70 20 -30 20 15 17 C70 13 130 7 169 0 Z" fill="#dfe9e9" opacity="0.38"/>
<path d="M169 1 C158 12 138 22 102 29 C52 38 -12 38 -56 30 C-76 26 -91 20 -100 13 C-68 24 -28 24 18 21 C72 17 132 9 169 1 Z" fill="url(#shark-belly)" opacity="0.96"/>
<path d="M54 -3 C10 -7 -50 -6 -96 -1" fill="none" stroke="#334b59" stroke-width="2" stroke-linecap="round" opacity="0.16"/>
<path d="M158 9 C142 17 124 18 112 14 C126 22 148 20 160 12 Z" fill="#8fa9ae" opacity="0.22"/>
<g fill="none" stroke="#3d5563" stroke-width="2.6" stroke-linecap="round" opacity="0.5">
<path d="M102 -20 C98 -7 98 6 101 17"/><path d="M93 -20 C89 -7 89 6 92 17"/><path d="M84 -19 C80 -7 80 5 83 16"/><path d="M75 -18 C71 -6 71 5 74 15"/><path d="M66 -16 C62 -5 62 4 65 13"/>
</g>
<path d="M121 -17 C128 -20 136 -19 141 -15" fill="none" stroke="#334b59" stroke-width="2" stroke-linecap="round" opacity="0.35"/>
<circle cx="132" cy="-11" r="4.2" fill="#17242b"/>
<circle cx="133.5" cy="-12.5" r="1.1" fill="#ffffff" opacity="0.85"/>
<path d="M150 -1 C153 -3 156 -2 158 1" fill="none" stroke="#334b59" stroke-width="2" stroke-linecap="round" opacity="0.55"/>
<path d="M165 4 C150 11 132 14 115 11 C112 9 110 7 109 4" fill="none" stroke="#334650" stroke-width="2.5" stroke-linecap="round"/>
<path d="M78 17 C54 35 20 59 -16 78 C0 51 16 33 34 24 C50 17 66 14 78 17 Z" fill="url(#shark-fin)"/>
<path d="M70 20 C48 36 20 56 -8 72 C14 50 36 33 54 25 C62 22 67 20 70 20 Z" fill="#ffffff" opacity="0.1"/>`
