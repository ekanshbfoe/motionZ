#!/usr/bin/env python3
"""Generates engine/crates/mz-vector/src/shapes/icons.rs: the picture shapes.

Each icon is a filled Material Symbols icon (Apache-2.0, Google), fetched from the
@material-symbols/svg-400 npm package, converted to absolute line/quad/cubic commands,
fitted to a unit box centred on the origin.

    python3 tools/shapes/icons.py [cache-dir]
"""
import os, re, subprocess, sys

VERSION = '0.48.0'
OUT = os.path.join(os.path.dirname(__file__), '../../engine/crates/mz-vector/src/shapes/icons.rs')
CACHE = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser('~/.cache/mz-icons')

# (id, label, group, Material Symbols name, search words)
I=[
# symbols
('check','Check','symbols','check','tick done yes ok'),
('close','Close','symbols','close','x cross no cancel'),
('bolt','Lightning','symbols','bolt','flash thunder power energy'),
('shield','Shield','symbols','shield','security protect guard'),
('pin','Location pin','symbols','location_on','map place marker'),
('flag','Flag','symbols','flag','goal finish country'),
('bookmark','Bookmark','symbols','bookmark','save ribbon'),
('fire','Fire','symbols','local_fire_department','flame hot burn'),
('bell','Bell','symbols','notifications','alert notification ring'),
('lock','Lock','symbols','lock','secure password private'),
('info','Info','symbols','info','information help'),
('warning','Warning','symbols','warning','alert caution danger'),
('question','Question','symbols','help','help ask faq'),
('verified','Verified','symbols','verified','badge check approved'),
('music','Music note','symbols','music_note','song sound audio'),
('play','Play','symbols','play_arrow','start video triangle'),
('pause','Pause','symbols','pause','stop'),
('like','Thumbs up','people','thumb_up','like good approve hand'),
('dislike','Thumbs down','people','thumb_down','dislike bad hand'),
('target','Target','symbols','target','aim goal focus'),
('crown','Crown','decor','crown','king queen royal'),
('medal','Medal','decor','military_tech','award prize winner'),
('award','Award','decor','workspace_premium','badge certificate premium'),
('trophy','Trophy','decor','trophy','cup winner prize'),
('diamondGem','Gem','decor','diamond','jewel gem diamond'),
('celebration','Party','decor','celebration','party confetti'),
('gift','Gift','objects','redeem','present box'),
# nature
('dropIcon','Water drop','nature','water_drop','water rain liquid'),
('leaf','Leaf','nature','eco','plant green nature'),
('tree','Tree','nature','park','forest nature'),
('blossom','Flower','nature','local_florist','plant bloom'),
('paw','Paw','nature','pets','animal dog cat'),
('moonIcon','Moon','nature','bedtime','night sleep'),
('sun','Sun','nature','sunny','day weather bright'),
('cloud','Cloud','nature','cloud','weather sky'),
('snowflake','Snowflake','nature','ac_unit','snow winter cold'),
('storm','Storm','nature','thunderstorm','weather rain lightning'),
('rain','Rain','nature','rainy','weather umbrella'),
('rabbit','Rabbit','nature','cruelty_free','bunny animal'),
('bird','Bird','nature','raven','animal fly'),
('mountain','Mountains','nature','landscape','mountain hill outdoor'),
('wave2','Sea wave','nature','waves','sea ocean water'),
('planet','Planet','nature','public','earth world globe'),
# objects
('rocket','Rocket','objects','rocket','space launch'),
('car','Car','objects','directions_car','vehicle drive'),
('plane','Plane','objects','flight','airplane travel fly'),
('boat','Sailboat','objects','sailing','boat sea sail'),
('bike','Bicycle','objects','pedal_bike','bike cycle'),
('search','Magnifier','objects','search','search find zoom'),
('key','Key','objects','key','lock password'),
('mail','Envelope','objects','mail','letter email message'),
('home','House','objects','home','house building'),
('bulb','Light bulb','objects','lightbulb','idea light'),
('umbrella','Umbrella','objects','beach_access','rain beach'),
('cake','Cake','objects','cake','birthday party'),
('cart','Cart','objects','shopping_cart','shop buy store'),
('cup','Coffee','objects','local_cafe','cafe tea drink'),
('gamepad','Gamepad','objects','sports_esports','game controller'),
('headphones','Headphones','objects','headphones','music audio'),
('camera','Camera','objects','photo_camera','photo picture'),
('mic','Microphone','objects','mic','record voice'),
('phone','Phone','objects','call','call telephone'),
('alarm','Alarm clock','objects','alarm','clock time'),
('palette','Palette','objects','palette','paint art colour'),
('send','Paper plane','objects','send','send message'),
('puzzle','Puzzle','objects','extension','piece game'),
('bomb','Bomb','objects','bomb','explode'),
('priceTag','Price tag','objects','sell','sale price label'),
('ticket','Ticket','objects','confirmation_number','event pass'),
('book','Book','objects','menu_book','read study'),
('glasses','Glasses','objects','eyeglasses','see eyes'),
# people
('man','Man','people','man','person male'),
('woman','Woman','people','woman','person female'),
('person','Person','people','person','user profile'),
('runner','Runner','people','directions_run','run sport'),
('wavingHand','Waving hand','people','waving_hand','hello hi hand'),
('hand','Hand','people','front_hand','stop palm hand'),
('point','Pointing hand','people','pan_tool_alt','point click hand'),
('group','People','people','group','team users'),
('face','Smiley','people','sentiment_satisfied','happy smile face emoji'),
('heartHand','Love hands','people','volunteer_activism','love care heart hand'),
# arrows
('redo','Curved arrow','arrows','redo','turn arrow'),
('reply','Back arrow','arrows','reply','return arrow'),
('trend','Trending','arrows','trending_up','growth chart arrow'),
('northEast','Diagonal arrow','arrows','north_east','arrow up right'),
('sync','Circle arrows','arrows','sync','refresh loop arrows'),
('uturn','U-turn','arrows','u_turn_left','turn back arrow'),
('swap','Swap','arrows','swap_horiz','exchange arrows'),
('expand','Expand','arrows','open_in_full','full screen arrows'),
# callouts
('chat','Chat','callouts','chat_bubble','message speech'),
('comment','Comment','callouts','mode_comment','message speech'),
('forum','Conversation','callouts','forum','chat talk'),
]


def fetch(name):
    os.makedirs(CACHE, exist_ok=True)
    f = os.path.join(CACHE, name + '.svg')
    if not os.path.exists(f):
        url = f'https://cdn.jsdelivr.net/npm/@material-symbols/svg-400@{VERSION}/rounded/{name}-fill.svg'
        subprocess.run(['curl', '-s', '-f', '-m', '30', '-o', f, url], check=True)
    return open(f).read()

def parse(d):
    toks=re.findall(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?',d)
    i=0;out=[];cx=cy=sx=sy=0;cmd=None;lastc=None;lastq=None
    def num():
        nonlocal i; v=float(toks[i]); i+=1; return v
    while i<len(toks):
        if re.match('[A-Za-z]',toks[i]): cmd=toks[i]; i+=1
        rel=cmd.islower(); C=cmd.upper()
        ox,oy=(cx,cy) if rel else (0,0)
        if C=='Z':
            out.append(('Z',));cx,cy=sx,sy;lastc=lastq=None;continue
        if C=='M':
            x,y=num()+ox,num()+oy;out.append(('M',x,y));cx,cy=sx,sy=x,y;cmd='l' if rel else 'L';lastc=lastq=None
        elif C=='L':
            x,y=num()+ox,num()+oy;out.append(('L',x,y));cx,cy=x,y;lastc=lastq=None
        elif C=='H':
            x=num()+ox;out.append(('L',x,cy));cx=x;lastc=lastq=None
        elif C=='V':
            y=num()+(cy if rel else 0);out.append(('L',cx,y));cy=y;lastc=lastq=None
        elif C=='C':
            a=[num() for _ in range(6)];p=[a[0]+ox,a[1]+oy,a[2]+ox,a[3]+oy,a[4]+ox,a[5]+oy]
            out.append(('C',*p));lastc=(p[2],p[3]);cx,cy=p[4],p[5];lastq=None
        elif C=='S':
            a=[num() for _ in range(4)];r=(2*cx-lastc[0],2*cy-lastc[1]) if lastc else (cx,cy)
            p=[a[0]+ox,a[1]+oy,a[2]+ox,a[3]+oy];out.append(('C',r[0],r[1],*p));lastc=(p[0],p[1]);cx,cy=p[2],p[3];lastq=None
        elif C=='Q':
            a=[num() for _ in range(4)];p=[a[0]+ox,a[1]+oy,a[2]+ox,a[3]+oy];out.append(('Q',*p));lastq=(p[0],p[1]);cx,cy=p[2],p[3];lastc=None
        elif C=='T':
            a=[num() for _ in range(2)];r=(2*cx-lastq[0],2*cy-lastq[1]) if lastq else (cx,cy)
            p=[a[0]+ox,a[1]+oy];out.append(('Q',r[0],r[1],*p));lastq=r;cx,cy=p;lastc=None
        else: raise Exception(C)
    return out
OP={'M':0,'L':1,'Q':2,'C':3,'Z':4}
def f(v): return f'{v:.4f}'.rstrip('0').rstrip('.') if v!=0 else '0.0'
rows=[]
for id_,lab,g,mat,kw in I:
    s=fetch(mat)
    d=re.search(r' d="([^"]*)"',s).group(1)
    seg=parse(d);vals=[]
    # Fit the drawing (not Material's padded 24-unit grid) to the unit box, centred.
    xs=[t[k] for t in seg for k in range(1,len(t),2)]
    ys=[t[k+1] for t in seg for k in range(1,len(t),2)]
    cx,cy=(min(xs)+max(xs))/2,(min(ys)+max(ys))/2
    span=max(max(xs)-min(xs),max(ys)-min(ys))
    for t in seg:
        vals.append(str(OP[t[0]])+'.0')
        for k in range(1,len(t),2):
            vals.append(f((t[k]-cx)/span)); vals.append(f((t[k+1]-cy)/span))
    vals=[v if '.' in v else v+'.0' for v in vals]
    rows.append(f'    icon(\"{id_}\", \"{lab}\", \"{g}\", \"{kw}\", &[{", ".join(vals)}]),')
out=f'''//! Picture shapes: filled icons from Material Symbols (Apache-2.0, Google;
//! `@material-symbols/svg-400` {VERSION}, rounded, filled), converted by
//! `tools/shapes/icons.py` into commands in a unit box centred on the origin.
//! Generated; do not edit by hand.

// Coordinates, not constants: some happen to match one (0.4343 ≈ log10 e).
#![allow(clippy::approx_constant)]

use super::{{icon, ShapeDef}};

pub static ICONS: &[ShapeDef] = &[
{chr(10).join(rows)}
];
'''
open(OUT, 'w').write(out)
print(len(rows))
