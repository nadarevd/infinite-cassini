// Theme generators for Meadow nameplates, copied verbatim from the approved
// web prototype (nameplates-v3/index.html: the <script> helpers and themes).
// Each theme's art(R) returns SVG markup ({defs, body}) for a 200 x 56 art
// box; R is the prototype's seeded RNG, so the output is deterministic.
// Do not edit the art here without the owner's approval: change the
// prototype, then copy it again. export-scenes.mjs turns the SVG into scenes.

// ---------- helpers ----------
function rng(seed){return function(){seed|=0;seed=seed+0x6D2B79F5|0;var t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
const f=n=>Math.round(n*10)/10;
let uid=0;
function A(cls,vars,extra){ // animated attrs
  let s=Object.entries(vars||{}).map(([k,v])=>`--${k}:${v}`).join(';');
  return `class="a ${cls}" style="animation-name:${cls.split(' ')[0]};${s};${extra||''}"`;
}
function lin(id,stops,x2,y2){x2=x2??0;y2=y2??1;return `<linearGradient id="${id}" x1="0" y1="0" x2="${x2}" y2="${y2}">${stops.map(([o,c,op])=>`<stop offset="${o}" stop-color="${c}"${op!=null?` stop-opacity="${op}"`:''}/>`).join('')}</linearGradient>`}
function rad(id,c,op){return `<radialGradient id="${id}"><stop offset="0" stop-color="${c}" stop-opacity="${op??1}"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`}
function star4(x,y,r,c){return `<path d="M${f(x)} ${f(y-r)}Q${f(x)} ${f(y)} ${f(x+r)} ${f(y)}Q${f(x)} ${f(y)} ${f(x)} ${f(y+r)}Q${f(x)} ${f(y)} ${f(x-r)} ${f(y)}Q${f(x)} ${f(y)} ${f(x)} ${f(y-r)}Z" fill="${c}"/>`}
function cloud(x,y,s,c,op){ // cumulus from circles
  return `<g fill="${c}" opacity="${op??1}"><ellipse cx="${f(x)}" cy="${f(y)}" rx="${f(14*s)}" ry="${f(5*s)}"/><circle cx="${f(x-5*s)}" cy="${f(y-3*s)}" r="${f(5.5*s)}"/><circle cx="${f(x+3*s)}" cy="${f(y-5*s)}" r="${f(7*s)}"/><circle cx="${f(x+10*s)}" cy="${f(y-2*s)}" r="${f(4.5*s)}"/></g>`;
}
function stars(R,n,c,ymax,x0){let o='';for(let i=0;i<n;i++){const x=(x0||30)+R()*(200-(x0||30)),y=2+R()*(ymax||30),r=R()<.2?1:.5;o+=`<g ${A('twinkle',{d:(2+R()*4).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s'})}><circle cx="${f(x)}" cy="${f(y)}" r="${r}" fill="${c}"/></g>`}return o}
function bigStars(R,n,c){let o='';for(let i=0;i<n;i++){o+=`<g ${A('twinkle',{d:(3+R()*3).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s'})}>${star4(60+R()*135,4+R()*24,2+R()*1.5,c)}</g>`}return o}
function windows(R,x,w,top,bot,c,density){let o='';for(let yy=top+3;yy<bot-2;yy+=3.6){for(let xx=x+1.4;xx<x+w-1.6;xx+=2.8){if(R()<(density||.35)){const tw=R()<.25;o+=tw?`<g ${A('blink',{d:(3+R()*5).toFixed(1)+'s',dl:(-R()*8).toFixed(1)+'s'})}><rect x="${f(xx)}" y="${f(yy)}" width="1.2" height="1.4" fill="${c}"/></g>`:`<rect x="${f(xx)}" y="${f(yy)}" width="1.2" height="1.4" fill="${c}" opacity="${(.55+R()*.45).toFixed(2)}"/>`}}}return o}
function plane(y,dur){return `<g ${A('fly',{d:dur+'s',w:240})}><g ${A('blink',{d:'1s'})}><circle cx="214" cy="${y}" r=".8" fill="#ff5a5a"/></g><circle cx="216" cy="${y}" r=".5" fill="#ffffff"/></g>`}
function water(y,c1,c2,R,n){let o=`<rect x="0" y="${y}" width="200" height="${56-y}" fill="url(#wat)"/>`;for(let i=0;i<n;i++){o+=`<g ${A('shimmer',{d:(2+R()*3).toFixed(1)+'s',dl:(-R()*5).toFixed(1)+'s'})}><rect x="${f(50+R()*145)}" y="${f(y+2+R()*(54-y-2))}" width="${f(4+R()*8)}" height=".6" rx=".3" fill="${c2}"/></g>`}return o}

// ---------- themes ----------
// each theme: {id,name,group,base,sub,loop,motion,art(R)->{defs,body}}
const T=[];
function add(o){T.push(o)}

// NATURE
add({id:'clouds',name:'Clouds',group:'Nature',base:'#14141c',loop:8,motion:'Three cumulus layers drift left at parallax speeds (back 50px/8s, mid 100px/8s, front 200px/8s, linear, seamless tiling). Sun glow breathes.',
art:R=>{let back='',mid='',front='';for(let k=0;k<2;k++){back+=cloud(30+k*50,22,0.8,'#ffffff',.55)+cloud(55+k*50,30,.6,'#ffe9dc',.5);}
for(let k=0;k<3;k++){mid+=cloud(70+k*100,36,1.1,'#ffffff',.85)}
for(let k=0;k<2;k++){front+=cloud(120+k*200,50,1.6,'#fff6ef',1)+cloud(190+k*200,46,1.2,'#ffffff',.95)}
return {defs:lin('sky',[[0,'#8ec5ef'],[.6,'#cfe0f0'],[1,'#ffcfae']])+rad('sun','#fff1d6',.9),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'8s',lo:.6})}><circle cx="168" cy="20" r="26" fill="url(#sun)"/></g>
<g ${A('drift',{d:'8s',w:50})}>${back}${back.replace(/cx="(\d+(\.\d)?)"/g,(m,a)=>`cx="${f(+a+100)}"`)}</g>
<g ${A('drift',{d:'8s',w:100})}>${mid}</g><g ${A('drift',{d:'8s',w:200})}>${front}</g>`}}});

add({id:'rain',name:'Rain',group:'Nature',base:'#111219',loop:6,motion:'22 diagonal streaks fall at 0.7-1.1s linear, staggered. 5 ripples expand and fade on the ground line. Lit window glow breathes on a 6s ease.',
art:R=>{let s='';for(let i=0;i<22;i++){const x=20+R()*200;s+=`<g ${A('fall',{d:(.7+R()*.4).toFixed(2)+'s',dl:(-R()*2).toFixed(2)+'s',dx:-14,dy:66})}><line x1="${f(x)}" y1="-8" x2="${f(x-2)}" y2="0" stroke="#b8d0f0" stroke-width=".65" stroke-linecap="round" opacity=".85"/></g>`}
let rp='';for(let i=0;i<5;i++){rp+=`<g ${A('ripple',{d:(1.2+R()*.8).toFixed(1)+'s',dl:(-R()*2).toFixed(1)+'s'})}><ellipse cx="${f(70+R()*125)}" cy="${f(51+R()*4)}" rx="5" ry="1.2" fill="none" stroke="#b9d0ef" stroke-width=".5"/></g>`}
return {defs:lin('sky',[[0,'#1c2433'],[1,'#33405a']])+rad('win','#ffc46b',.8),
body:`<rect width="200" height="56" fill="url(#sky)"/>
<path d="M120 56V22h18v-6h14v6h20v34z" fill="#151b28"/><path d="M60 56V34h20v-4h16v26z" fill="#1a2232"/>
<g ${A('pulse',{d:'6s',lo:.7})}><circle cx="148" cy="31" r="16" fill="url(#win)"/></g>
<rect x="144" y="27" width="8" height="8" rx=".5" fill="#ffd28a"/><path d="M148 27v8M144 31h8" stroke="#8a5a20" stroke-width=".6"/>
<rect x="0" y="49" width="200" height="7" fill="#202a3c"/>${rp}${s}`}}});

add({id:'meadow',name:'Meadow',group:'Nature',base:'#121418',loop:6,motion:'Six flower types (daisy, poppy, tulip, lavender, cornflower, dandelion clock) in three depth rows sway from the stem base at different speeds (2.8-6s, ease-in-out). A wind stream of curved gust lines and swept seeds and petals passes right to left (2.4-4s). Two small clouds drift (6s seamless).',
art:R=>{
const stem=(x,y,c)=>`<path d="M${f(x)} 56Q${f(x+1.2)} ${f((56+y)/2)} ${f(x)} ${f(y)}" stroke="${c}" stroke-width=".7" fill="none"/>`;
const F={
 daisy:(x,y,s)=>[0,45,90,135,180,225,270,315].map(a=>`<ellipse cx="${f(x+1.6*s*Math.cos(a*Math.PI/180))}" cy="${f(y+1.6*s*Math.sin(a*Math.PI/180))}" rx="${f(1.1*s)}" ry="${f(.55*s)}" transform="rotate(${a} ${f(x+1.6*s*Math.cos(a*Math.PI/180))} ${f(y+1.6*s*Math.sin(a*Math.PI/180))})" fill="#ffffff"/>`).join('')+`<circle cx="${f(x)}" cy="${f(y)}" r="${f(.9*s)}" fill="#ffc83d"/>`,
 poppy:(x,y,s)=>`<circle cx="${f(x-.9*s)}" cy="${f(y)}" r="${f(1.5*s)}" fill="#ff4b3a"/><circle cx="${f(x+.9*s)}" cy="${f(y)}" r="${f(1.5*s)}" fill="#ff5d45"/><circle cx="${f(x)}" cy="${f(y-.9*s)}" r="${f(1.5*s)}" fill="#ff6a50"/><circle cx="${f(x)}" cy="${f(y+.2*s)}" r="${f(.6*s)}" fill="#2a1418"/>`,
 tulip:(x,y,s)=>`<path d="M${f(x-1.5*s)} ${f(y-1.2*s)}L${f(x-.7*s)} ${f(y-.2*s)}L${f(x)} ${f(y-1.6*s)}L${f(x+.7*s)} ${f(y-.2*s)}L${f(x+1.5*s)} ${f(y-1.2*s)}Q${f(x+1.6*s)} ${f(y+1.8*s)} ${f(x)} ${f(y+1.8*s)}Q${f(x-1.6*s)} ${f(y+1.8*s)} ${f(x-1.5*s)} ${f(y-1.2*s)}z" fill="#ff7fb0"/>`,
 lavender:(x,y,s)=>[0,1,2,3,4,5].map(i=>`<ellipse cx="${f(x+(i%2?.5:-.5)*s)}" cy="${f(y+i*1.1*s)}" rx="${f(.6*s)}" ry="${f(.8*s)}" fill="${i<2?'#c9a7ff':'#9b6bff'}"/>`).join(''),
 corn:(x,y,s)=>[0,60,120,180,240,300].map(a=>`<circle cx="${f(x+1.3*s*Math.cos(a*Math.PI/180))}" cy="${f(y+1.3*s*Math.sin(a*Math.PI/180))}" r="${f(.8*s)}" fill="#4f8dff"/>`).join('')+`<circle cx="${f(x)}" cy="${f(y)}" r="${f(.7*s)}" fill="#2a4fc0"/>`,
 dandelion:(x,y,s)=>`<circle cx="${f(x)}" cy="${f(y)}" r="${f(2*s)}" fill="#ffffff" opacity=".35"/>`+[0,30,60,90,120,150].map(a=>`<path d="M${f(x-2*s*Math.cos(a*Math.PI/180))} ${f(y-2*s*Math.sin(a*Math.PI/180))}L${f(x+2*s*Math.cos(a*Math.PI/180))} ${f(y+2*s*Math.sin(a*Math.PI/180))}" stroke="#ffffff" stroke-width=".3"/>`).join('')+`<circle cx="${f(x)}" cy="${f(y)}" r="${f(.5*s)}" fill="#e8e0c8"/>`
};
const types=['daisy','poppy','tulip','lavender','corn','dandelion'];
const row=(n,x0,yTop,yVar,s,stemC,speed)=>{let o='';for(let i=0;i<n;i++){const x=x0+i*(200-x0)/n+R()*6,y=yTop+R()*yVar,ty=types[Math.floor(R()*6)];o+=`<g ${A('sway ob',{d:(speed+R()*1.6).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s',s:(3+R()*3).toFixed(1)+'deg'})}>${stem(x,y,stemC)}${F[ty](x,y,s)}</g>`}return o};
let gust='';for(let i=0;i<4;i++){const y=14+R()*26,x=150+R()*50;gust+=`<g ${A('gust',{d:(2.4+R()*1.6).toFixed(1)+'s',dl:(-R()*4).toFixed(1)+'s'})}><path d="M${f(x)} ${f(y)}q-10 -4 -20 0t-20 0" stroke="#ffffff" stroke-width=".6" fill="none" stroke-linecap="round" opacity=".75"/>${i%2?`<ellipse cx="${f(x-26)}" cy="${f(y+2)}" rx="1" ry=".5" fill="#ffb3cf"/>`:`<circle cx="${f(x-24)}" cy="${f(y-1)}" r=".7" fill="#ffffff"/><path d="M${f(x-24)} ${f(y-1)}l1.4 1.4" stroke="#ffffff" stroke-width=".3"/>`}</g>`}
return {defs:lin('sky',[[0,'#3d8ef0'],[.6,'#8fd0ff'],[1,'#ffe6b0']]),
body:`<rect width="200" height="56" fill="url(#sky)"/>
<g ${A('drift',{d:'6s',w:100})}>${[0,100,200].map(o=>cloud(90+o,12,.7,'#ffffff',.95)+cloud(140+o,20,.5,'#ffffff',.85)).join('')}</g>
<path d="M0 38Q50 30 100 35T200 31V56H0z" fill="#8ed46a"/><path d="M0 44Q60 37 120 42T200 39V56H0z" fill="#5cbb52"/>
${row(16,40,36,4,.7,'#4a9a40',4.4)}
<path d="M0 50Q70 45 130 49T200 47V56H0z" fill="#3e9a44"/>
${row(12,40,40,6,1,'#2f7a3f',3.6)}${row(8,50,42,6,1.4,'#256a34',2.8)}${gust}`}}});

// WEATHER
const streak=(x,y,w,h,id)=>`<path d="M${f(x)} ${f(y)}C${f(x+w*.25)} ${f(y-h)} ${f(x+w*.7)} ${f(y-h*1.1)} ${f(x+w)} ${f(y-h*.2)}C${f(x+w*.7)} ${f(y+h*.35)} ${f(x+w*.3)} ${f(y+h*.3)} ${f(x)} ${f(y)}z" fill="url(#${id})"/>`;
add({id:'sunset',name:'Sunset',group:'Weather',base:'#16121c',loop:6,motion:'Tapered cloud streaks in three layers, lit from below in sunset colours, drift left at parallax speeds (50/100px per 6s, seamless). Sun glow breathes (6s ease). Sea shimmer lines stretch and fade, staggered 2-5s.',
art:R=>{const layer=(n,y0,yv,w,h,id,op)=>{let o='';for(let k=0;k<n;k++){const x=k*(100/n)+R()*20,y=y0+R()*yv;o+=`<g opacity="${op}">${streak(x,y,w*(.8+R()*.5),h,id)}${streak(x+100,y,w*(.8+R()*.5),h,id)}${streak(x+200,y,w*(.8+R()*.5),h,id)}</g>`}return o};
return {defs:lin('sky',[[0,'#2b1b4a'],[.5,'#c94a7a'],[1,'#ffb35c']])+rad('sun','#ffd27a',.9)+lin('wat',[[0,'#7a2f5e'],[1,'#2a1838']])+lin('cl1',[[0,'#4a2a6a'],[.6,'#d2588a'],[1,'#ffb07a']])+lin('cl2',[[0,'#7a3a7a'],[.55,'#ff7a8a'],[1,'#ffd08a']]),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'6s',lo:.7})}><circle cx="150" cy="40" r="30" fill="url(#sun)"/></g><circle cx="150" cy="40" r="10" fill="#ffd98f"/>
<g ${A('drift',{d:'6s',w:100})}>${layer(2,10,4,50,3,'cl1',.7)}</g>
<g ${A('drift',{d:'6s',w:100})}>${layer(2,20,6,42,3.4,'cl2',.95)}</g>
<g ${A('drift',{d:'3s',w:100})}>${layer(2,31,3,34,2.4,'cl2',.9)}</g>
${water(40,'','#ffd27a',R,12)}`}}});

add({id:'snowfall',name:'Snowfall',group:'Weather',base:'#10131c',loop:6,motion:'26 flakes fall with slight drift (4-7s linear, staggered). Pines are still. Moon glow breathes.',
art:R=>{let s='';for(let i=0;i<26;i++){const r=.5+R()*.9;s+=`<g ${A('fall',{d:(4+R()*3).toFixed(1)+'s',dl:(-R()*7).toFixed(1)+'s',dx:(-6-R()*8).toFixed(0),dy:64})}><circle cx="${f(30+R()*175)}" cy="-3" r="${f(r)}" fill="#ffffff" opacity="${(.6+R()*.4).toFixed(2)}"/></g>`}
const pine=(x,h,c)=>`<path d="M${x} ${56-h}l${f(h*.3)} ${f(h*.45)}h-${f(h*.12)}l${f(h*.18)} ${f(h*.35)}h-${f(h*.72)}l${f(h*.18)} -${f(h*.35)}h-${f(h*.12)}z" fill="${c}"/>`;
return {defs:lin('sky',[[0,'#1a2440'],[1,'#41588a']])+rad('moon','#e6efff',.6),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'6s',lo:.6})}><circle cx="172" cy="14" r="14" fill="url(#moon)"/></g><circle cx="172" cy="14" r="5" fill="#f2f6ff"/>
<path d="M0 46Q50 36 100 42T200 38V56H0z" fill="#c9d8f2"/>${pine(110,22,'#22324f')}${pine(124,16,'#2a3d5e')}${pine(160,26,'#1c2a44')}${pine(186,18,'#22324f')}
<path d="M0 52Q60 46 120 50T200 48V56H0z" fill="#eef3ff"/>${s}`}}});

add({id:'thunder',name:'Thunderstorm',group:'Weather',base:'#121220',loop:6,motion:'Heavy flat-bottomed storm deck drifts left (100px per 6s, seamless). Once per loop at 62-70%: a branched bolt runs from the cloud base to the ridge with a double flicker, the cloud underside lights up and the sky flashes. Rain curtain falls continuously.',
art:R=>{let s='';for(let i=0;i<20;i++){const x=40+R()*180;s+=`<g ${A('fall',{d:(.6+R()*.3).toFixed(2)+'s',dl:(-R()*1).toFixed(2)+'s',dx:-8,dy:40})}><line x1="${f(x)}" y1="26" x2="${f(x-1.2)}" y2="32" stroke="#9aa6d8" stroke-width=".5" opacity=".55"/></g>`}
const deck=(x,top,base,w,c)=>{let d=`M${x} ${base}`;const n=6;for(let i=0;i<=n;i++){const xx=x+i*w/n;d+=`Q${f(xx-w/n/2)} ${f(top-2-((i*7+x)%4))} ${f(xx)} ${f(top+1)}`}return `<path d="${d}L${x+w} ${base}z" fill="${c}"/>`};
const decks=c=>[0,100,200].map(o=>deck(o-10,9,27,112,c)).join('');
return {defs:lin('sky',[[0,'#1c1a34'],[1,'#3a3460']])+lin('cb',[[0,'#7a74b4'],[.6,'#4a4478'],[1,'#2a2648']])+lin('cb2',[[0,'#5a5490'],[1,'#1e1b38']])+rad('und','#e8e4ff',.9),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('flash',{d:'6s'})}><rect width="200" height="56" fill="#cfd6ff" opacity=".45"/></g>
<g ${A('drift',{d:'6s',w:100})}>${decks('url(#cb)')}</g>
<g ${A('flash',{d:'6s'})}><ellipse cx="146" cy="27" rx="30" ry="6" fill="url(#und)"/><path d="M146 27l-4 7 3 1-5 7 2 0-3 6M143 34l-6 4M141 42l5 3" stroke="#fff6c8" stroke-width="3.4" fill="none" opacity=".35" stroke-linejoin="round"/><path d="M146 27l-4 7 3 1-5 7 2 0-3 6M143 34l-6 4M141 42l5 3" stroke="#fffbe6" stroke-width="1.3" fill="none" stroke-linejoin="round"/></g>
${s}<path d="M0 50L30 47L60 49L90 45L120 48L150 46L180 49L200 47V56H0z" fill="#16142a"/>`}}});

add({id:'aurora',name:'Aurora',group:'Weather',base:'#0d1418',loop:5,motion:'Two continuous ribbons of light (green, fainter violet) flow and fold: each ribbon is a soft band, brightest at its lower edge and fading upward, that drifts sideways while its shape sways and stretches (5s ease-in-out). Snowy peaks are still; the lake reflection shimmers. Stars twinkle.',
art:R=>{const band=(y,amp,h,ph)=>{let top='',bot='';const pts=[];for(let x=-100;x<=300;x+=10){pts.push([x,y+Math.sin(x*Math.PI/50+ph)*amp+Math.sin(x*Math.PI/25+ph*2)*amp*.35])}
bot=pts.map(([x,yy],i)=>(i?'L':'M')+x+' '+f(yy)).join('');top=pts.slice().reverse().map(([x,yy])=>'L'+x+' '+f(yy-h-Math.sin(x*3*Math.PI/50+ph)*h*.25)).join('');return bot+top+'z'};
const peaks=(pts,c)=>`<path d="M0 56V${pts[0][1]}${pts.map(([x,y])=>`L${x} ${y}`).join('')}L200 ${pts[pts.length-1][1]}V56z" fill="${c}"/>`;
return {defs:lin('sky',[[0,'#03101a'],[1,'#0b2a3a']])+lin('rg',[[0,'#39ff9e',0],[.55,'#39ff9e',.35],[.92,'#7dffc4',.9],[1,'#d8fff0',.95]])+lin('rv',[[0,'#c07bff',0],[.6,'#c07bff',.3],[1,'#f0c8ff',.7]])+lin('lake',[[0,'#0c2a36'],[1,'#061620']])+lin('edge',[[0,'#ffffff',0],[.5,'#e8fff4',.9],[1,'#ffffff',0]],1,0),
body:`<rect width="200" height="56" fill="url(#sky)"/>${stars(R,16,'#dff6ff',30,40)}
<g ${A('drift',{d:'10s',w:100})}><g ${A('curtain',{d:'5s',dl:'-2.5s',x:-5,k:-4})}><path d="${band(18,3,12,1.3)}" fill="url(#rv)"/></g></g>
<g ${A('drift',{d:'7s',w:100})}><g ${A('curtain',{d:'5s',x:6,k:5})}><path d="${band(30,5,20,0)}" fill="url(#rg)"/></g></g>
${peaks([[40,40],[62,28],[76,36],[96,22],[116,34],[134,26],[156,38],[178,24],[200,34]],'#16283a')}
<path d="M62 28l-5 5 3 -0.5 2 2 2 -2 3 1zM96 22l-6 6 3 -1 3 2 3 -2 3 1zM134 26l-5 5 3 -1 2 2 3 -2 2 1zM178 24l-6 6 3 -1 3 2 3 -2 3 1z" fill="#eaf8ff"/>
<path d="M40 40L62 28L76 36L96 22L116 34L134 26L156 38L178 24L200 34" stroke="#1f5a44" stroke-width=".5" fill="none" opacity=".6"/>
${peaks([[40,46],[70,38],[92,44],[120,36],[146,44],[170,38],[200,45]],'#0a1724')}
<path d="M70 38l-4 4 2.5 -.5 1.5 1.5 1.5 -1.5 2.5 .5zM120 36l-4 4 2.5 -.5 1.5 1.5 1.5 -1.5 2.5 .5zM170 38l-4 4 2.5 -.5 1.5 1.5 1.5 -1.5 2.5 .5z" fill="#cfe8f4"/>
<rect x="0" y="47" width="200" height="9" fill="url(#lake)"/>
${[0,1,2,3,4,5,6,7].map(i=>`<g ${A('shimmer',{d:(2+R()*2).toFixed(1)+'s',dl:(-R()*4).toFixed(1)+'s'})}><rect x="${f(70+i*15+R()*6)}" y="${f(48.5+R()*5)}" width="${f(5+R()*8)}" height=".7" fill="${i%3?'#39ff9e':'#d07bff'}" opacity=".55"/></g>`).join('')}`}}});

add({id:'nightstars',name:'Night Stars',group:'Weather',base:'#0d0f1c',loop:6,motion:'22 dot stars and 3 four-point stars twinkle on random 2-6s cycles. One shooting star crosses at 80% of the 6s loop. Moon glow breathes.',
art:R=>({defs:lin('sky',[[0,'#0a1440'],[1,'#26408f']])+rad('moon','#fff3c8',.55),
body:`<rect width="200" height="56" fill="url(#sky)"/>${stars(R,22,'#ffffff',50,30)}${bigStars(R,3,'#fff6d8')}
<g ${A('pulse',{d:'6s',lo:.6})}><circle cx="166" cy="20" r="16" fill="url(#moon)"/></g><path d="M166 13a7 7 0 1 0 6 11a6 6 0 1 1 -6 -11z" fill="#fff3c8"/>
<g ${A('shoot',{d:'6s'})}><path d="M190 4l-16 6" stroke="#ffffff" stroke-width=".8" stroke-linecap="round" opacity=".9"/></g>`})});

add({id:'golden',name:'Golden Hour',group:'Weather',base:'#17130f',loop:6,motion:'Low evening sun glow breathes over hazy rolling hills (6s ease). Backlit tall grass and wildflowers sway (3-5s). Three birds glide left with a slow wing beat. Warm dust motes float up.',
art:R=>{let g='';for(let i=0;i<26;i++){const x=40+i*6.2+R()*3,h=10+R()*10;g+=`<g ${A('sway ob',{d:(3+R()*2).toFixed(1)+'s',dl:(-R()*5).toFixed(1)+'s',s:'4deg'})}><path d="M${f(x)} 56Q${f(x-1)} ${f(56-h/2)} ${f(x+1.5)} ${f(56-h)}" stroke="#3a3a14" stroke-width=".9" fill="none"/><path d="M${f(x+.3)} ${f(56-h*.6)}Q${f(x)} ${f(56-h*.8)} ${f(x+1.5)} ${f(56-h)}" stroke="#ffd36a" stroke-width=".4" fill="none"/>${R()<.45?`<circle cx="${f(x+1.5)}" cy="${f(56-h)}" r="1.1" fill="${['#fff3b0','#ff9d6b','#ffffff','#f7c6ff'][i%4]}"/>`:''}</g>`}
let m='';for(let i=0;i<10;i++){m+=`<g ${A('rise',{d:(4+R()*3).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s',dx:(R()*8-4).toFixed(0),dy:-16})}><circle cx="${f(80+R()*115)}" cy="${f(24+R()*20)}" r=".6" fill="#fff0c0"/></g>`}
const bird=(x,y)=>`<g ${A('fly',{d:'6s',w:120})}><g ${A('bob',{d:'1.2s',b:1})}><path d="M${x} ${y}q1.6 -1.6 3 0q1.4 -1.6 3 0" stroke="#4a2a1a" stroke-width=".6" fill="none"/><path d="M${x+120} ${y}q1.6 -1.6 3 0q1.4 -1.6 3 0" stroke="#4a2a1a" stroke-width=".6" fill="none"/></g></g>`;
return {defs:lin('sky',[[0,'#d8705a'],[.5,'#ffa860'],[1,'#ffd890']])+rad('sun','#fff2c0',1)+lin('haze',[[0,'#ffe6b0',0],[1,'#ffe6b0',.7]]),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'6s',lo:.75})}><circle cx="164" cy="34" r="34" fill="url(#sun)"/></g><circle cx="164" cy="34" r="9" fill="#ffe6a0" opacity=".6"/><circle cx="164" cy="34" r="6.5" fill="#fffbe8"/>
${bird(110,14)}${bird(124,10)}${bird(136,17)}
<path d="M0 38Q40 32 80 36T160 33T200 35V56H0z" fill="#9aa35a"/><rect x="0" y="30" width="200" height="12" fill="url(#haze)"/>
<path d="M0 44Q50 36 100 41T200 39V56H0z" fill="#5f7d33"/><path d="M90 41Q60 46 20 46L20 48Q70 48 100 42z" fill="#4a6428" opacity=".7"/>
<path d="M0 50Q70 43 140 48T200 46V56H0z" fill="#3b5a22"/>
<path d="M100 41Q150 38 200 39" stroke="#ffd36a" stroke-width=".6" fill="none" opacity=".8"/><path d="M140 48Q170 45 200 46" stroke="#ffd36a" stroke-width=".6" fill="none" opacity=".8"/>
${g}${m}`}}});
add({id:'fog',name:'Fog',group:'Weather',base:'#121419',loop:8,motion:'Three fog bands drift left at parallax speeds (8s linear, seamless) between three tree-line depths.',
art:R=>{const band=(y,op,w)=>[0,100,200].map(o=>`<ellipse cx="${60+o}" cy="${y}" rx="${w}" ry="5" fill="url(#fogg)" opacity="${op}"/>`).join('');
const trees=(y,c,step,seed)=>{let d=`M0 56V${y}`;for(let x=0;x<=200;x+=step){d+=`L${x+step/2} ${f(y-4-((x*seed)%7))}L${x+step} ${y}`}return `<path d="${d}V56z" fill="${c}"/>`};
return {defs:lin('sky',[[0,'#2c3442'],[1,'#68758a']])+rad('fogg','#e8eef6',.55),
body:`<rect width="200" height="56" fill="url(#sky)"/>${trees(34,'#4e596c',8,3)}<g ${A('drift',{d:'8s',w:100})}>${band(34,.8,60)}</g>${trees(42,'#3a4456',7,5)}<g ${A('drift',{d:'8s',w:100,dl:'-4s'})}>${band(44,.7,50)}</g>${trees(50,'#262e3c',6,2)}<g ${A('drift',{d:'4s',w:100})}>${band(53,.6,46)}</g>`}}});

// FANTASY (promoted from the technique studies; original Meadow art)
add({id:'sakura',name:'Sakura Branch',group:'Fantasy',base:'#160f1a',loop:6,motion:'A blossoming branch reaches in from a tree at the right edge and sways about 1.5° (6s ease-in-out). Twelve petals fall on staggered diagonal paths with rotation (3-5s linear). Blossom glow and moon breathe.',
art:R=>{const bloom=(x,y,r,c)=>[0,72,144,216,288].map(a=>`<ellipse cx="${f(x+r*.75*Math.cos(a*Math.PI/180))}" cy="${f(y+r*.75*Math.sin(a*Math.PI/180))}" rx="${f(r*.62)}" ry="${f(r*.46)}" transform="rotate(${a} ${f(x+r*.75*Math.cos(a*Math.PI/180))} ${f(y+r*.75*Math.sin(a*Math.PI/180))})" fill="${c}"/>`).join('')+`<circle cx="${f(x)}" cy="${f(y)}" r="${f(r*.32)}" fill="#ff5f9e"/>`;
const pts=[[188,14],[176,10],[164,16],[150,12],[138,19],[126,15],[114,22],[172,22],[156,24],[194,24],[142,8],[104,18],[130,26],[182,30],[196,32],[188,24],[168,8],[198,12],[180,36],[160,30]];
let bl='';pts.forEach(([x,y],i)=>{bl+=bloom(x+R()*3,y+R()*3,2.4+R()*1.6,['#ffd3e4','#ffb3cf','#ffc6dc','#ffe6ef'][i%4])});
let p='';for(let i=0;i<12;i++){p+=`<g ${A('fall',{d:(3+R()*2).toFixed(1)+'s',dl:(-R()*5).toFixed(1)+'s',dx:-(30+R()*20).toFixed(0),dy:56,r:(R()>.5?'':'-')+'320deg'})}><ellipse cx="${f(100+R()*95)}" cy="${f(4+R()*20)}" rx="1.8" ry="1" fill="#ffc6dc"/></g>`}
return {defs:lin('sky',[[0,'#2a1236'],[1,'#5a2a5e']])+rad('bl','#ff7ab8',.55)+rad('moon','#ffe6f0',.5),
body:`<rect width="200" height="56" fill="url(#sky)"/><circle cx="120" cy="20" r="16" fill="url(#moon)"/><circle cx="120" cy="20" r="5" fill="#ffe9f2" opacity=".9"/>
<g ${A('pulse',{d:'6s',lo:.6})}><circle cx="160" cy="18" r="34" fill="url(#bl)"/></g>
<path d="M176 56Q184 46 186 36Q188 28 196 22L200 22V56z" fill="#5a2a44"/><path d="M184 56Q188 46 190 38" stroke="#7a3a5a" stroke-width=".8" fill="none"/>
<g ${A('sway',{d:'6s',s:'1.5deg'},'transform-origin:198px 26px;transform-box:view-box')}>
<path d="M198 26Q180 18 160 18T120 22T96 20" stroke="#5a2a44" stroke-width="2.6" fill="none" stroke-linecap="round"/><path d="M168 18Q160 10 146 9M150 18Q144 24 132 27M184 22Q182 28 176 30M120 22Q112 16 104 17" stroke="#5a2a44" stroke-width="1.4" fill="none" stroke-linecap="round"/>
${bl}</g>${p}`}}});

add({id:'ember',name:'Ember',group:'Fantasy',base:'#150b0c',loop:6,motion:'Four flame layers (deep red, orange, amber, gold core) lick up from the bottom edge, each tongue scaling and skewing from its base on its own 0.6-1.4s cycle; back layers slower. Sparks rise and fade (1.5-3s). Base glow breathes.',
art:R=>{const layer=(c,h,op,d,n)=>{let o='';for(let i=0;i<n;i++){const x=60+i*(140/n)+R()*5,hh=h*(.6+R()*.6),w=5+R()*3;const tip=R()*4-2;o+=`<g ${A('flame ob',{d:(d+R()*.4).toFixed(2)+'s',dl:(-R()*1.5).toFixed(2)+'s'})}><path d="M${f(x-w)} 57C${f(x-w*1.1)} ${f(57-hh*.45)} ${f(x-w*.2)} ${f(57-hh*.6)} ${f(x+tip)} ${f(57-hh)}C${f(x+w*.5)} ${f(57-hh*.65)} ${f(x+w*1.1)} ${f(57-hh*.4)} ${f(x+w)} 57z" fill="${c}" opacity="${op}"/></g>`}return o};
let sp='';for(let i=0;i<12;i++){sp+=`<g ${A('rise',{d:(1.5+R()*1.5).toFixed(1)+'s',dl:(-R()*3).toFixed(1)+'s',dx:(R()*10-5).toFixed(0),dy:-(20+R()*14).toFixed(0)})}><circle cx="${f(80+R()*115)}" cy="${f(34+R()*14)}" r="${f(.5+R()*.5)}" fill="#ffd86a"/></g>`}
return {defs:lin('sky',[[0,'#1c0a10'],[1,'#4a1014']])+lin('fl',[[0,'#ff3d2e',.2],[1,'#ff6a2a',.7]])+rad('gl','#ff7a2a',.7),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'3s',lo:.7})}><ellipse cx="135" cy="58" rx="80" ry="30" fill="url(#gl)"/></g>
${layer('#c41e2a',44,.9,1.2,10)}${layer('#ff5a1f',32,.95,.9,12)}${layer('#ffa21f',20,.95,.7,12)}${layer('#ffe27a',10,.95,.6,10)}${sp}`}}});

add({id:'starfield',name:'Starfield',group:'Fantasy',base:'#0b0d1e',loop:6,motion:'Dense star field gathers toward the art side: 55 dot stars and 8 four-point stars twinkle on random 2-6s cycles; a soft teal and violet nebula glow breathes (6s).',
art:R=>{let st='';for(let i=0;i<55;i++){const x=200-Math.pow(R(),1.8)*150,y=2+R()*52,r=R()<.25?1:.55;st+=`<g ${A('twinkle',{d:(2+R()*4).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s'})}><circle cx="${f(x)}" cy="${f(y)}" r="${r}" fill="${R()<.2?'#bfe6ff':'#ffffff'}"/></g>`}
let bs='';for(let i=0;i<8;i++){bs+=`<g ${A('twinkle',{d:(3+R()*3).toFixed(1)+'s',dl:(-R()*6).toFixed(1)+'s'})}>${star4(110+R()*86,5+R()*44,2.2+R()*1.8,i%3?'#ffffff':'#d9c8ff')}</g>`}
return {defs:lin('sky',[[0,'#060a28'],[1,'#3a5fd0']],1,0)+rad('nb1','#38e0d0',.45)+rad('nb2','#a070ff',.5),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'6s',lo:.6})}><ellipse cx="160" cy="22" rx="46" ry="22" fill="url(#nb2)"/><ellipse cx="185" cy="40" rx="34" ry="18" fill="url(#nb1)"/></g>${st}${bs}`}}});

// CITIES: each city's signature landmark is the hero, lit, with its own light behaviour
function city(o){add(Object.assign({group:'Cities',loop:8},o,{motion:(o.motion||'')+' Background windows blink on 3-8s random cycles; a plane light crosses every 8s.'}))}
function skyline(R,buildings,g,cFront,cWin,dens){let o='';for(const [x,w,h] of buildings){o+=`<rect x="${x}" y="${g-h}" width="${w}" height="${h}" fill="${cFront}"/>`+windows(R,x,w,g-h,g,cWin,dens??.22)}return o}
function back(R,n,g,c,maxh){let d='';for(let i=0;i<n;i++){const x=40+R()*160,w=5+R()*8,h=6+R()*(maxh||18);d+=`<rect x="${f(x)}" y="${f(g-h)}" width="${f(w)}" height="${f(h)}" fill="${c}"/>`}return d}
function citySky(top,mid,bot,glow){return lin('sky',[[0,top],[.65,mid],[1,bot]])+rad('glow',glow,.6)}
function cityBase(R,g,winC,starsN){return `<rect width="200" height="56" fill="url(#sky)"/>${stars(R,starsN??12,'#ffffff',g-26,40)}`}
const cyc=(d,c1,c2,c3,c4,dl)=>A('cyc',{d,c1,c2,c3,c4,dl:dl||'0s'});
const palm=(x,g,h,c)=>`<g fill="none" stroke="${c}" stroke-linecap="round"><path d="M${x} ${g}q2 -${h/2} 0 -${h}" stroke-width="1.2"/><g ${A('sway',{d:'4s',s:'4deg'},`transform-origin:${x}px ${g-h}px;transform-box:view-box`)}><path d="M${x} ${g-h}q-5 -2 -9 3M${x} ${g-h}q5 -2 9 3M${x} ${g-h}q-3 -4 -7 -3M${x} ${g-h}q3 -4 7 -3M${x} ${g-h}q0 -3 1 -6" stroke-width="1"/></g></g>`;
const beacon=(x,y,d)=>`<g ${A('blink',{d:d||'2s'})}><circle cx="${x}" cy="${y}" r=".9" fill="#ff4d4d"/></g>`;

city({id:'toronto',name:'Toronto',base:'#12101c',motion:'CN Tower hero: shaft, main pod band and SkyPod lit in colours that cycle red, white, purple, teal (8s, smooth); halo glow follows the colour; antenna beacon blinks. Rogers Centre dome lit edge.',
art:R=>{const g=46,x=150;return {defs:citySky('#1b1546','#5a2f7a','#c0508a','#ff9ad0')+lin('wat',[[0,'#3a1f4a'],[1,'#140f22']])+lin('cn',[[0,'#b8b0cc'],[.5,'#f2eef8'],[1,'#b8b0cc']],1,0),
body:cityBase(R,g)+plane(10,8)+back(R,12,g,'#2a1f4c',14)+
skyline(R,[[92,7,14],[100,8,19],[163,7,20],[171,6,26],[178,9,17],[188,7,22],[196,6,15]],g,'#140f2c','#ffd38a')+
`<path d="M104 ${g}a13 7 0 0 1 26 0z" fill="#221b40"/><path d="M106 ${g-.5}a11 5.6 0 0 1 22 0" stroke="#9a8ad0" stroke-width=".6" fill="none"/>
<g ${cyc('8s','#ff3b5c','#ffffff','#a35cff','#2ee6d6')}><circle cx="${x}" cy="21" r="13" opacity=".16"/><circle cx="${x}" cy="21" r="7" opacity=".22"/></g>
<path d="M${x-3.6} ${g}L${x-1.2} 22h2.4L${x+3.6} ${g}z" fill="url(#cn)"/>
<g ${cyc('8s','#ff3b5c','#ffffff','#a35cff','#2ee6d6')}><rect x="${x-.35}" y="24" width=".7" height="${g-24}"/></g>
<path d="M${x-7} 20.5h14l-2.4 3h-9.2z" fill="#e8e2f2"/><ellipse cx="${x}" cy="20.5" rx="7" ry="2.2" fill="#f4f0fa"/>
<g ${cyc('8s','#ff3b5c','#ffffff','#a35cff','#2ee6d6')}><rect x="${x-7}" y="21.2" width="14" height="1.2" rx=".6"/></g>
<rect x="${x-.8}" y="11" width="1.6" height="9" fill="#e8e2f2"/><ellipse cx="${x}" cy="12" rx="2.2" ry="1.2" fill="#f4f0fa"/>
<g ${cyc('8s','#ff3b5c','#ffffff','#a35cff','#2ee6d6','-2s')}><rect x="${x-2.2}" y="12" width="4.4" height=".7"/></g>
<rect x="${x-.3}" y="2" width=".6" height="9" fill="#d6d0e4"/>${beacon(x,2)}`+water(g,'','#ff9ad0',R,10)}}});

city({id:'chicago',name:'Chicago',base:'#0e111c',motion:'Willis Tower hero: stepped black tubes with lit blue edge lines and bright window bands; crown strip glows (4s pulse); twin antenna beacons blink alternately.',
art:R=>{const g=56;const tubes=[[128,6,36],[134,6,48],[140,6,44],[146,6,30],[131,6,40]];return {defs:citySky('#0c1838','#1f3f78','#3d6fb8','#7fb2ff')+rad('wg','#8fb8ff',.5),
body:cityBase(R,g,0,14)+plane(9,8)+back(R,14,g,'#1d3060',16)+skyline(R,[[92,8,18],[101,7,24],[110,9,20],[160,8,24],[169,7,28],[178,9,20],[188,7,24],[196,6,16]],g,'#0d1630','#ffe2a0')+
`<g ${A('pulse',{d:'4s',lo:.6})}><ellipse cx="138" cy="16" rx="22" ry="16" fill="url(#wg)"/></g>
<g fill="#05070f">${tubes.map(([x,w,h])=>`<rect x="${x}" y="${g-h}" width="${w}" height="${h}"/>`).join('')}</g>
${tubes.map(([x,w,h])=>`<rect x="${x}" y="${g-h}" width=".5" height="${h}" fill="#6f9cff" opacity=".8"/>`).join('')}
${windows(R,128,24,12,56,'#fff0c0',.5)}
<g ${A('pulse',{d:'4s',lo:.4})}><rect x="134" y="8" width="6" height="1" fill="#e8f0ff"/><rect x="140" y="12" width="6" height="1" fill="#e8f0ff"/></g>
<rect x="135.6" y="0" width=".7" height="8" fill="#dfe6f2"/><rect x="138.2" y="0" width=".7" height="8" fill="#dfe6f2"/>${beacon(135.95,.8,'2s')}<g ${A('blink',{d:'2s',dl:'-1s'})}><circle cx="138.55" cy=".8" r=".9" fill="#ff4d4d"/></g>`}}});

city({id:'newyork',name:'New York',base:'#14111a',motion:'Empire State hero: tiered crown lit in cycling colours (red, white, blue, violet; 8s) with a glowing spire; Chrysler art deco crown arches and triangle windows glow (4s pulse).',
art:R=>{const g=56,ex=118,cx=150;const arches=[0,1,2,3].map(k=>`<path d="M${cx-4+k} ${f(28-k*3.4)}a${4-k} ${4-k} 0 0 1 ${2*(4-k)} 0" stroke="#e8eef6" stroke-width=".8" fill="none"/>${[-1,1].map(sd=>`<path d="M${f(cx+sd*(2.6-k*.7))} ${f(27-k*3.4)}l${f(sd*.6)} -1.4l${f(sd*.6)} 1.4z" fill="#ffe6b8"/>`).join('')}`).join('');
return {defs:citySky('#13183c','#6a3f7a','#f08a5d','#ffb37a')+rad('eg','#ffffff',.45)+rad('cg','#ffe6b8',.5),
body:cityBase(R,g,0,10)+plane(8,8)+back(R,14,g,'#30285a',20)+skyline(R,[[86,8,18],[95,7,24],[103,8,20],[130,7,22],[160,9,20],[172,8,30],[181,7,24],[190,8,28]],g,'#130f24','#ffd9a0')+
`<g ${cyc('8s','#ff4060','#ffffff','#4a7dff','#b45cff')}><circle cx="${ex}" cy="17" r="12" opacity=".2"/></g>
<g fill="#1c1830"><rect x="${ex-7}" y="34" width="14" height="22"/><rect x="${ex-5}" y="27" width="10" height="7"/><rect x="${ex-3.5}" y="21" width="7" height="6"/><rect x="${ex-2}" y="16" width="4" height="5"/></g>
${windows(R,ex-7,14,34,56,'#ffd9a0',.45)}
<g ${cyc('8s','#ff4060','#ffffff','#4a7dff','#b45cff')}><rect x="${ex-5}" y="27" width="10" height="1.2"/><rect x="${ex-3.5}" y="21" width="7" height="1.4"/><rect x="${ex-2}" y="16" width="4" height="5" opacity=".85"/></g>
<rect x="${ex-.4}" y="6" width=".8" height="10" fill="#f4f0ff"/><g ${A('pulse',{d:'2s',lo:.5})}><circle cx="${ex}" cy="9" r="2.4" fill="url(#eg)"/></g>
<g ${A('pulse',{d:'4s',lo:.5})}><circle cx="${cx}" cy="22" r="11" fill="url(#cg)"/></g>
<rect x="${cx-4.5}" y="28" width="9" height="28" fill="#1c1830"/>${windows(R,cx-4.5,9,28,56,'#ffd9a0',.4)}
<path d="M${cx-4} 28V${f(28-3.4*3)}L${cx} 9L${cx+4} ${f(28-3.4*3)}V28z" fill="#2c2840"/>${arches}<path d="M${cx-.3} 9h.6l-.3 -5z" fill="#e8eef6"/>`}}});

city({id:'baltimore',name:'Baltimore',base:'#0e1518',motion:'Inner Harbor hero: the tall ship bobs at the pier (4s ease) with string lights along its rigging twinkling; a red rooftop sign glow (no text) pulses (3s).',
art:R=>{const g=44;const masts=[[72,12],[86,10],[100,15]];let lights='';masts.forEach(([mx,top])=>{for(let i=0;i<6;i++){const t=i/5;lights+=`<g ${A('twinkle',{d:(1.5+R()*2).toFixed(1)+'s',dl:(-R()*3).toFixed(1)+'s'})}><circle cx="${f(mx+(mx<86?-10:10)*t)}" cy="${f(top+(46-top)*t*.85)}" r=".45" fill="#ffe6a0"/></g>`}});
return {defs:citySky('#0e2a3a','#1f6a78','#5fc0b8','#a0fff0')+lin('wat',[[0,'#164a54'],[1,'#0a1e26']])+rad('dom','#ff3a3a',.7),
body:cityBase(R,g,0,10)+plane(8,8)+back(R,12,g,'#1d4a58',14)+
skyline(R,[[120,7,24],[128,8,18],[147,9,22],[180,8,26],[189,8,18]],g,'#0a1a22','#fff0b8')+
`<rect x="156" y="${g-14}" width="22" height="14" fill="#0a1a22"/>${windows(R,156,22,g-14,g,'#fff0b8',.3)}
<g ${A('pulse',{d:'3s',lo:.55})}><ellipse cx="167" cy="${g-17}" rx="18" ry="7" fill="url(#dom)"/><rect x="157" y="${g-19}" width="20" height="3.6" rx="1.2" fill="#ff4a3a"/></g><rect x="158" y="${g-15.4}" width=".6" height="1.4" fill="#5a1a1a"/><rect x="175.4" y="${g-15.4}" width=".6" height="1.4" fill="#5a1a1a"/>`+
water(g,'','#a0fff0',R,10)+
`<g ${A('bob',{d:'4s',b:1})}><path d="M58 46h50l-4 5.5h-42z" fill="#120d14"/><rect x="60" y="47.2" width="46" height=".9" fill="#efe6d0"/>${[64,70,76,82,88,94,100].map(x=>`<rect x="${x}" y="47.3" width="1.2" height=".7" fill="#120d14"/>`).join('')}
<path d="M108 46l8 -4" stroke="#120d14" stroke-width=".8"/>
${masts.map(([x,top])=>`<rect x="${x-.35}" y="${top}" width=".7" height="${46-top}" fill="#120d14"/>${[0,1,2].map(k=>`<rect x="${x-5+k}" y="${top+3+k*7}" width="${10-2*k}" height=".6" fill="#120d14"/><rect x="${x-4.5+k}" y="${top+3.6+k*7}" width="${9-2*k}" height="1.1" rx=".5" fill="#efe6d0"/>`).join('')}`).join('')}
<path d="M58 46L72 12M72 12L86 10M86 10L100 15M100 15L116 42" stroke="#120d14" stroke-width=".35" fill="none"/>${lights}</g>`}}});

city({id:'montreal',name:'Montreal',base:'#110f1c',motion:'Olympic Stadium hero: inclined tower edge lights cycle white to blue (6s), top beacon blinks; Biosphere lattice dome glows cyan and a glint travels (pulse 4s).',
art:R=>{const g=46;return {defs:citySky('#1d1640','#4a3f98','#9a8fe8','#d0c8ff')+lin('wat',[[0,'#2a2460'],[1,'#120f26']])+rad('bio','#7fe6ff',.55)+lin('con',[[0,'#f0eefa'],[1,'#a8a2c8']]),
body:cityBase(R,g,0,14)+plane(9,8)+`<path d="M30 ${g}Q80 20 130 ${g}z" fill="#2c2660"/>`+back(R,10,g,'#3a3478',12)+skyline(R,[[86,8,16],[95,7,22],[104,8,18]],g,'#120f28','#ffe7b0')+
`<path d="M114 ${g}C118 36 150 34 166 ${g}z" fill="url(#con)"/><path d="M118 ${g-2}C124 39 148 38 162 ${g-2}" stroke="#7a72b0" stroke-width=".5" fill="none"/>
<path d="M158 ${g-2}L162.5 ${g-2}L149 9L145.6 10.4z" fill="#e6e2f4"/>
<g ${cyc('6s','#ffffff','#6fb8ff','#ffffff','#6fb8ff')}><path d="M161.6 ${g-2}L148.4 9.4L149 9L162.5 ${g-2}z"/></g>
<path d="M146 10.6L136 37M148 12L128 38M150 14L122 40" stroke="#b8b2d8" stroke-width=".3"/>${beacon(147.3,9.2,'2s')}
<g ${A('pulse',{d:'4s',lo:.6})}><circle cx="186" cy="${g-8}" r="14" fill="url(#bio)"/></g>
<g fill="none" stroke="#9af0ff" stroke-width=".55"><circle cx="186" cy="${g-8}" r="8"/><ellipse cx="186" cy="${g-8}" rx="8" ry="3"/><ellipse cx="186" cy="${g-8}" rx="3" ry="8"/><ellipse cx="186" cy="${g-8}" rx="6" ry="8"/><path d="M178 ${g-8}h16M179 ${g-12}h14M179 ${g-4}h14"/></g>
<g ${A('twinkle',{d:'4s'})}>${star4(181,g-13,2,'#ffffff')}</g>`+water(g,'','#d0c8ff',R,10)}}});

city({id:'vancouver',name:'Vancouver',base:'#0d1418',motion:'Harbour Centre hero: the lookout disc ring glows and its colour cycles warm white to amber (6s), antenna beacon blinks; Canada Place sails glow at the waterline (pulse 5s) with lit masts.',
art:R=>{const g=46;return {defs:citySky('#0d2236','#2f6f8f','#7fd0d8','#c0fff8')+lin('wat',[[0,'#1d4f66'],[1,'#0a1c26']])+rad('hc','#ffe6a8',.55)+lin('sail',[[0,'#ffffff'],[1,'#b8d4e0']]),
body:cityBase(R,g,0,12)+plane(8,8)+`<path d="M30 ${g}L70 14L90 26L110 10L150 30L170 20L200 34V${g}z" fill="#24506a"/><path d="M64 19L70 14L76 18L72 20zM104 15L110 10L116 15L111 16z" fill="#e8f6ff"/>`+back(R,10,g,'#1b3d52',14)+
skyline(R,[[96,7,18],[105,8,22],[114,7,16],[122,8,24]],g,'#0a1a24','#ffe6a8')+
`<g ${A('pulse',{d:'6s',lo:.5})}><circle cx="140" cy="13" r="12" fill="url(#hc)"/></g>
<rect x="138" y="14" width="4" height="${g-14}" fill="#a8b8c4"/><rect x="138" y="14" width="1" height="${g-14}" fill="#dfe8ee"/>
<path d="M132 12.6h16l-1.6 2.6h-12.8z" fill="#dfe8ee"/><g ${cyc('6s','#fff6dc','#ffc860','#fff6dc','#ffc860')}><rect x="133" y="13.4" width="14" height="1" rx=".5"/></g>
<rect x="139.7" y="6" width=".6" height="6.6" fill="#cfdce4"/>${beacon(140,6)}
<rect x="152" y="${g-4}" width="44" height="4" fill="#0e2230"/>
${[[156,13],[163,15],[170,16],[177,15],[184,13],[190,11]].map(([x,h])=>`<path d="M${x-3.4} ${g-4}L${x} ${g-4-h}L${x+3.4} ${g-4}z" fill="url(#sail)"/><rect x="${x-.2}" y="${g-6-h}" width=".4" height="2.4" fill="#cfdce4"/>`).join('')}
<g ${A('pulse',{d:'5s',lo:.3})}><rect x="152" y="${g-5}" width="44" height="1" fill="#fff0c0"/></g>`+water(g,'','#c0fff8',R,10)}}});

city({id:'seattle',name:'Seattle',base:'#13111a',motion:'Space Needle hero: the halo ring under the saucer glows and breathes (4s), saucer rim lights chase as a pulse, spire beacon blinks; Mount Rainier catches alpenglow.',
art:R=>{const g=56,x=150;return {defs:citySky('#101a3a','#6a4c8a','#e37c6a','#ffc0a8')+rad('sn','#ffd38a',.6)+lin('mtn',[[0,'#f4eaff'],[.35,'#a890c8'],[1,'#5a4a82']]),
body:cityBase(R,g,0,10)+plane(8,8)+`<path d="M40 56L104 16L112 13L120 16L200 52V56z" fill="url(#mtn)" opacity=".9"/>`+back(R,12,g,'#3a2f5a',14)+
skyline(R,[[118,8,24],[127,7,30],[163,7,26],[171,9,22],[181,7,28],[190,8,20],[98,7,16]],g,'#120f20','#ffd38a')+
`<g ${A('pulse',{d:'4s',lo:.55})}><ellipse cx="${x}" cy="22" rx="20" ry="11" fill="url(#sn)"/></g>
<path d="M${x-6} 56L${x-1.6} 34L${x-3.4} 24h1.4L${x} 33L${x+2} 24h1.4L${x+1.6} 34L${x+6} 56h-1.4L${x} 37L${x-4.6} 56z" fill="#ece6f6"/>
<rect x="${x-2.6}" y="40" width="5.2" height=".7" fill="#ece6f6"/>
<path d="M${x-12} 21.6h24l-3 2.4h-18z" fill="#f6f2fc"/><path d="M${x-9.5} 24h19l-1.6 1.2h-15.8z" fill="#c8bedc"/>
<g ${A('pulse',{d:'4s',lo:.4})}><ellipse cx="${x}" cy="25.6" rx="8" ry="1" fill="#ffd38a"/></g>
<g ${A('pulse',{d:'2s',lo:.3})}><rect x="${x-12}" y="22.2" width="24" height=".7" fill="#fff2c8"/></g>
<path d="M${x-6} 21.6Q${x} 16 ${x+6} 21.6z" fill="#ece6f6"/><rect x="${x-.3}" y="8" width=".6" height="10" fill="#ece6f6"/>${beacon(x,8)}`}}});

city({id:'sanfrancisco',name:'San Francisco',base:'#15111a',motion:'Golden Gate hero: tower and deck lights glow warm (pulse 4s) while a fog bank drifts across (8s seamless). Transamerica Pyramid: lit spire tip beacon blinks and its wings glow.',
art:R=>{const g=44;return {defs:citySky('#2a1f45','#a4507a','#ff9a6b','#ffd0a8')+lin('wat',[[0,'#5a2f5a'],[1,'#1a1028']])+rad('fogg','#ffe8e0',.5)+lin('ta',[[0,'#f6ece0'],[1,'#c8b8a8']],1,0)+rad('tg','#ffe0b0',.5),
body:cityBase(R,g,0,8)+plane(8,8)+back(R,8,g,'#4a3060',14)+
`<g fill="#e5482f"><rect x="78" y="10" width="2.4" height="${g-10}"/><rect x="118" y="10" width="2.4" height="${g-10}"/><rect x="76.5" y="16" width="5.4" height="1"/><rect x="116.5" y="16" width="5.4" height="1"/><rect x="76.5" y="24" width="5.4" height="1"/><rect x="116.5" y="24" width="5.4" height="1"/><rect x="40" y="32" width="120" height="1.4"/></g>
<path d="M40 30Q60 26 79 11Q99 34 119 11Q138 26 160 30" stroke="#e5482f" stroke-width=".8" fill="none"/>
<g ${A('pulse',{d:'4s',lo:.4})}>${[48,56,64,72,86,94,102,110,126,134,142,150].map(x=>`<circle cx="${x}" cy="32.7" r=".55" fill="#ffd9a0"/>`).join('')}<circle cx="79.2" cy="10" r="1" fill="#ff4d4d"/><circle cx="119.2" cy="10" r="1" fill="#ff4d4d"/></g>`+
skyline(R,[[160,7,18],[180,7,22],[188,6,26],[194,6,16]],g,'#160f22','#ffe0b0')+
`<g ${A('pulse',{d:'4s',lo:.5})}><circle cx="173" cy="16" r="10" fill="url(#tg)"/></g><path d="M168.6 ${g}L173 6L177.4 ${g}z" fill="url(#ta)"/><path d="M168.8 24h2.2v4h-2.6zM177.2 24h-2.2v4h2.6z" fill="#dccbb8"/>
<g ${A('pulse',{d:'3s',lo:.3})}><path d="M169 25h1.6M175.4 25h1.6" stroke="#ffe0b0" stroke-width=".6"/></g>${beacon(173,6)}`+water(g,'','#ffd0a8',R,10)+
`<g ${A('drift',{d:'8s',w:100})}>${[0,100,200].map(o=>`<ellipse cx="${50+o}" cy="34" rx="40" ry="5" fill="url(#fogg)"/>`).join('')}</g>`}}});

city({id:'boston',name:'Boston',base:'#0e121c',motion:'Zakim Bridge hero: inverted-Y towers and cable fans glow Zakim blue (pulse 4s); 200 Clarendon (Hancock) glass tower with a light band sliding down its facade (8s).',
art:R=>{const g=46;return {defs:citySky('#0f1c33','#2a4f86','#6f9fd8','#c0dcff')+lin('wat',[[0,'#1f3e66'],[1,'#0a1426']])+lin('glass',[[0,'#a8ccff'],[.5,'#5a86d0'],[1,'#2a4a86']],1,0)+rad('zg','#5aa8ff',.55),
body:cityBase(R,g,0,12)+plane(9,8)+back(R,12,g,'#22406a',14)+skyline(R,[[160,8,22],[169,7,26],[178,8,18],[188,7,24],[196,5,14],[126,8,26]],g,'#0b1428','#ffe6b0')+
`<path d="M144 ${g}V8L153 5V${g}z" fill="url(#glass)"/><path d="M144 8L153 5" stroke="#e8f2ff" stroke-width=".5"/>
<g ${A('slide',{d:'8s'})}><path d="M144 12L153 9V12L144 15z" fill="#e8f2ff" opacity=".55"/></g>
<g ${A('pulse',{d:'4s',lo:.5})}><ellipse cx="88" cy="32" rx="40" ry="14" fill="url(#zg)"/></g>
<g stroke="#bfe0ff" stroke-width=".45"><path d="M70.5 ${g}L73 24L75.5 ${g}M100.5 ${g}L103 22L105.5 ${g}" stroke-width=".9"/>${[0,1,2,3,4,5,6].map(i=>`<path d="M73 ${24+i*2}L${52+i*3} 40M73 ${24+i*2}L${86+i*1.4} 40M103 ${22+i*2}L${90+i*1.4} 40M103 ${22+i*2}L${124-i*2.4} 40"/>`).join('')}</g><rect x="46" y="40" width="82" height="1" fill="#d8ecff"/>
<g ${A('pulse',{d:'4s',lo:.3})}><circle cx="73" cy="24" r="1" fill="#8fd0ff"/><circle cx="103" cy="22" r="1" fill="#8fd0ff"/></g>`+water(g,'','#c0dcff',R,10)}}});

city({id:'losangeles',name:'Los Angeles',base:'#16101a',motion:'U.S. Bank Tower hero: tiered glass crown glows and cycles warm white, amber, coral (6s); palms sway (4s); Hollywood-style hills with a ridge beacon; sun haze breathes.',
art:R=>{const g=56,x=150;return {defs:citySky('#2a1450','#c04a78','#ff9a5c','#ffd28a')+rad('ub','#ffe2b0',.6)+lin('hill',[[0,'#6a3070'],[1,'#3a1a48']]),
body:`<rect width="200" height="56" fill="url(#sky)"/><g ${A('pulse',{d:'6s',lo:.6})}><circle cx="110" cy="46" r="26" fill="url(#glow)"/></g>`+plane(9,8)+
`<path d="M30 56Q50 30 74 34Q90 26 104 36Q126 30 150 40T200 36V56z" fill="url(#hill)"/><rect x="88.7" y="23" width=".6" height="6" fill="#3a1a48"/>${beacon(89,23,'2.5s')}
<path d="M58 34l1 -1.4M66 33l1 -1M80 31.5l1 -1" stroke="#ffd9e8" stroke-width=".4"/>`+back(R,8,g,'#4a2050',12)+
skyline(R,[[136,8,24],[162,7,30],[170,8,22],[180,6,18]],g,'#1a0f22','#ffd9a0')+
`<g ${A('pulse',{d:'6s',lo:.6})}><circle cx="${x}" cy="12" r="12" fill="url(#ub)"/></g>
<rect x="${x-5}" y="16" width="10" height="40" rx="2.4" fill="#22142c"/><rect x="${x+1.5}" y="16" width="1" height="40" fill="#5a3a6a"/>${windows(R,x-5,10,17,56,'#ffd9a0',.4)}
<g ${cyc('6s','#fff4dc','#ffc06a','#ff8a6a','#fff4dc')}><rect x="${x-4.4}" y="12.4" width="8.8" height="3.2" rx="1.4"/><rect x="${x-3.4}" y="9.6" width="6.8" height="2.4" rx="1"/><rect x="${x-2.2}" y="7.6" width="4.4" height="1.6" rx=".8"/></g>`+
palm(100,56,24,'#1a0f22')+palm(118,56,30,'#1a0f22')+palm(192,56,26,'#1a0f22')}}});

city({id:'miami',name:'Miami',base:'#150f1c',motion:'Art deco hotel hero: pastel facade with eyebrow ledges and a central fin; neon outline cycles pink, teal, violet (6s). Towers behind carry neon edge lines pulsing teal and pink (3-4s). Bay shimmer, palms sway.',
art:R=>{const g=44,hx=104;return {defs:citySky('#1a0f40','#7a2f8a','#ff6fa8','#ffb0d8')+lin('wat',[[0,'#5a2a7a'],[1,'#140b28']])+lin('deco',[[0,'#ffd0dc'],[1,'#ff9fbc']]),
body:cityBase(R,g,0,10)+plane(8,8)+back(R,10,g,'#3a2066',16)+
skyline(R,[[140,9,26],[150,7,34],[158,10,22],[170,8,30],[179,9,24],[189,8,28]],g,'#1a1030','#ffe0f0',.3)+
`<g ${A('pulse',{d:'3s',lo:.3})}><path d="M150 ${g-34}v34M170 ${g-30}v30M189 ${g-28}v28" stroke="#3ff0e0" stroke-width=".8"/></g>
<g ${A('pulse',{d:'4s',lo:.3,dl:'-2s'})}><path d="M140 ${g-26}h9M158 ${g-22}h10M179 ${g-24}h9" stroke="#ff6fd0" stroke-width=".8"/></g>
<rect x="${hx}" y="${g-16}" width="30" height="16" fill="url(#deco)"/><path d="M${hx+11} ${g-16}V${g-24}h2v-2h4v2h2V${g-16}z" fill="#a8f0dc"/><rect x="${hx+14}" y="${g-30}" width="2" height="4" fill="#a8f0dc"/>
${[0,1,2].map(i=>`<rect x="${hx-1}" y="${g-13+i*4.4}" width="32" height=".9" fill="#ffffff"/>`).join('')}
${[hx+4,hx+8,hx+22,hx+26].map(xx=>[0,1,2].map(i=>`<rect x="${xx-1}" y="${g-12+i*4.4}" width="2" height="2" fill="#ffe8b0"/>`).join('')).join('')}
<circle cx="${hx+15}" cy="${g-20}" r="1.1" fill="#ffe8b0"/>
<g fill="none" stroke-width=".8" ${cyc('6s','#ff4fd0','#3ff0e0','#b07bff','#ff4fd0').replace('class="a cyc"','class="a cycs"').replace('animation-name:cyc','animation-name:cycs')}><path d="M${hx} ${g}V${g-16}H${hx+11}V${g-24}h2v-2h4v2h2V${g-16}H${hx+30}V${g}"/></g>`+
water(g,'','#ffb0d8',R,12)+palm(84,g,20,'#140b28')+palm(94,g,16,'#140b28')+palm(138,g,18,'#140b28')}}});

city({id:'washingtondc',name:'Washington DC',base:'#11121c',motion:'Capitol dome hero: floodlit white dome, drum columns and Statue of Freedom; dome glow breathes (5s). Washington Monument floodlit with red aircraft beacons blinking; its reflection shimmers in the pool.',
art:R=>{const g=46,cx=120;return {defs:citySky('#101a35','#3a3a6a','#c47a5a','#ffd6a0')+lin('wat',[[0,'#2a2a4a'],[1,'#10122a']])+rad('cap','#fff0d0',.6)+lin('mon',[[0,'#ffffff'],[1,'#d8d0c4']],1,0),
body:cityBase(R,g,0,12)+plane(10,8)+back(R,10,g,'#24244a',7)+
`<g ${A('pulse',{d:'5s',lo:.6})}><ellipse cx="${cx}" cy="30" rx="26" ry="16" fill="url(#cap)"/></g>
<g fill="#f3ecdc"><rect x="${cx-22}" y="${g-6}" width="44" height="6"/><rect x="${cx-9}" y="${g-10}" width="18" height="4"/><path d="M${cx-9} ${g-10}l9 -3l9 3z"/><rect x="${cx-6.5}" y="${g-17}" width="13" height="5"/><path d="M${cx-7.5} ${g-17}a7.5 7.5 0 0 1 15 0z"/><rect x="${cx-1.4}" y="${g-27}" width="2.8" height="3.4"/><rect x="${cx-.4}" y="${g-30}" width=".8" height="3"/></g>
<g fill="#b8ac94">${[-5,-3,-1,1,3,5].map(d=>`<rect x="${cx+d-.3}" y="${g-16.4}" width=".6" height="4"/>`).join('')}${[-20,-17,-14,14,17,20].map(d=>`<rect x="${cx+d-.3}" y="${g-5}" width=".6" height="4"/>`).join('')}<rect x="${cx-7.5}" y="${g-24.6}" width="15" height=".6"/></g>
<rect x="170" y="${g-38}" width="3.6" height="38" fill="url(#mon)"/><path d="M170 ${g-38}l1.8 -3l1.8 3z" fill="#ffffff"/>${beacon(171.8,g-37,'2s')}
<rect x="60" y="${g-5}" width="22" height="5" fill="#16182e"/><rect x="186" y="${g-6}" width="14" height="6" fill="#16182e"/>`+water(g,'','#ffd6a0',R,10)+
`<g ${A('shimmer',{d:'3s'})}><rect x="170" y="${g+1}" width="3.6" height="9" fill="#ffffff" opacity=".35"/></g><g ${A('shimmer',{d:'4s'})}><rect x="${cx-7}" y="${g+1}" width="14" height="3" fill="#fff0d0" opacity=".3"/></g>`}}});

// The CSS that drives the prototype's motion, kept for reference: the
// renderer (NameplateAnimation.swift) reproduces these keyframes.
export const KEYFRAMES_CSS = String.raw`
.np .a{transform-box:fill-box;transform-origin:center;animation-iteration-count:infinite;animation-duration:var(--d,6s);animation-delay:var(--dl,0s);animation-timing-function:linear}
.np .cyc,.np .cycs,.np .sway,.np .bob,.np .curtain,.np .pulse{animation-timing-function:ease-in-out}
.np .ob{transform-origin:bottom center}
@keyframes drift{from{transform:translateX(0)}to{transform:translateX(calc(var(--w,200) * -1px))}}
@keyframes fall{0%{transform:translate(0,0) rotate(0deg);opacity:0}10%{opacity:1}85%{opacity:1}100%{transform:translate(calc(var(--dx,0)*1px),calc(var(--dy,70)*1px)) rotate(var(--r,0deg));opacity:0}}
@keyframes twinkle{0%,100%{opacity:.25;transform:scale(.7)}50%{opacity:1;transform:scale(1)}}
@keyframes sway{0%,100%{transform:rotate(calc(var(--s,3deg) * -1))}50%{transform:rotate(var(--s,3deg))}}
@keyframes bob{0%,100%{transform:translateY(0)}50%{transform:translateY(calc(var(--b,2)*1px))}}
@keyframes ripple{0%{transform:scale(.1);opacity:.9}100%{transform:scale(1);opacity:0}}
@keyframes rise{0%{transform:translate(0,0);opacity:0}20%{opacity:1}80%{opacity:1}100%{transform:translate(calc(var(--dx,0)*1px),calc(var(--dy,-24)*1px));opacity:0}}
@keyframes flash{0%,62%,72%,100%{opacity:0}64%{opacity:1}66%{opacity:.3}68%{opacity:.9}}
@keyframes blink{0%,100%{opacity:1}45%{opacity:1}50%{opacity:.15}55%{opacity:1}}
@keyframes pulse{0%,100%{opacity:var(--lo,.5)}50%{opacity:1}}
@keyframes fly{from{transform:translateX(0)}to{transform:translateX(calc(var(--w,240) * -1px))}}
@keyframes shimmer{0%,100%{transform:scaleX(.6);opacity:.3}50%{transform:scaleX(1.15);opacity:.9}}
@keyframes curtain{0%,100%{transform:translateX(0) skewX(0deg) scaleY(1)}50%{transform:translateX(calc(var(--x,6)*1px)) skewX(calc(var(--k,6)*1deg)) scaleY(1.08)}}
@keyframes flame{0%,100%{transform:scaleY(1) skewX(0deg)}33%{transform:scaleY(1.25) skewX(-6deg)}66%{transform:scaleY(.85) skewX(5deg)}}
@keyframes rays{0%,100%{opacity:.35;transform:rotate(-2deg)}50%{opacity:.8;transform:rotate(2deg)}}
@keyframes cyc{0%,100%{fill:var(--c1)}25%{fill:var(--c2)}50%{fill:var(--c3)}75%{fill:var(--c4)}}
@keyframes cycs{0%,100%{stroke:var(--c1)}25%{stroke:var(--c2)}50%{stroke:var(--c3)}75%{stroke:var(--c4)}}
@keyframes slide{0%{transform:translateY(0);opacity:0}15%{opacity:1}85%{opacity:1}100%{transform:translateY(32px);opacity:0}}
@keyframes gust{0%{transform:translate(0,0);opacity:0}20%{opacity:1}80%{opacity:.8}100%{transform:translate(-80px,-4px);opacity:0}}
@keyframes shoot{0%,80%{transform:translate(0,0);opacity:0}82%{opacity:1}92%{transform:translate(-60px,22px);opacity:0}100%{opacity:0}}
`;

export { T, rng, f };
