"""大地图城池与关隘的三维底稿：参数化部件拼城，等轴正交渲出透明底图与分层图（漫反射、环境遮蔽、法线），再由 paint.py 上画。
用法：blender -b -P art/city3d/build.py -- town4 [town5 …] [--draft]
坐标：y=-R 一侧朝画面左下，城门开在这边；x=+R 一侧朝右下。日光自左上来，影子落向右方，与舆图一致。"""
import bpy, math, sys, random
from pathlib import Path
from mathutils import Vector, noise
ROOT=Path(__file__).resolve().parents[2]; OUT=ROOT/'build/city3d'; OUT.mkdir(parents=True,exist_ok=True)
ARGS=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['town4']; DRAFT='--draft' in ARGS; NAMES=[a for a in ARGS if a[0]!='-']
PI=math.pi

class Kit:
    """按材质归堆的顶点与面；at 为当前部件的位置与朝向（四分之一圈为一档）。"""
    def __init__(s): s.v={}; s.f={}; s.o=(0,0,0); s.q=0
    def at(s,x=0,y=0,z=0,q=0): s.o=(x,y,z); s.q=q%4; return s
    def p(s,v):
        x,y,z=v
        for _ in range(s.q): x,y=-y,x
        return (x+s.o[0],y+s.o[1],z+s.o[2])
    def mesh(s,m,vs,fs):
        V=s.v.setdefault(m,[]); n=len(V); V+=[s.p(v) for v in vs]; s.f.setdefault(m,[]).extend([tuple(i+n for i in f) for f in fs])
    def box(s,m,x,y,z,sx,sy,h,taper=0):
        a,b=sx/2,sy/2; c,d=a-taper,b-taper
        s.mesh(m,[(x-a,y-b,z),(x+a,y-b,z),(x+a,y+b,z),(x-a,y+b,z),(x-c,y-d,z+h),(x+c,y-d,z+h),(x+c,y+d,z+h),(x-c,y+d,z+h)],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
    def rod(s,m,x,y,z,r,h,n=8,top=None):
        t=r if top is None else top
        s.mesh(m,[(x+r*math.cos(2*PI*i/n),y+r*math.sin(2*PI*i/n),z) for i in range(n)]+[(x+t*math.cos(2*PI*i/n),y+t*math.sin(2*PI*i/n),z+h) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))])
    def tube(s,m,pts,w,h):
        """沿折线走的脊条：截面为房形。"""
        vs=[]; fs=[]
        for i,p in enumerate(pts):
            a=Vector(pts[max(0,i-1)]); b=Vector(pts[min(len(pts)-1,i+1)]); d=(b-a); d.z=0; d=d.normalized() if d.length>1e-6 else Vector((1,0,0)); n=Vector((-d.y,d.x,0))*w/2; p=Vector(p)
            vs+=[p-n,p-n*.7+Vector((0,0,h)),p+n*.7+Vector((0,0,h)),p+n]
        for i in range(len(pts)-1):
            k=i*4; fs+=[(k+j,k+4+j,k+5+j,k+1+j) for j in range(3)]
        e=len(vs)-4; fs+=[(3,2,1,0),(e,e+1,e+2,e+3)]; s.mesh(m,[tuple(v) for v in vs],fs)

    # ── 屋顶：檐口上弯、四角起翘，瓦垄与脊条都是真几何 ──
    def roof(s,x,y,z,hx,hy,h,tile='tile',ridge='ridge',lift=.35,gable=.0,top=None):
        """hx、hy 为檐口半宽；top 给出时为重檐的下层腰檐，只铺到该半宽处。"""
        m=min(hx,hy); long_x=hx>=hy
        def Z(u,v):
            d=min(hx-abs(u),hy-abs(v)); t=max(0,min(1,d/m)); c=(abs(u)/hx)**7*(abs(v)/hy)**7
            e=max(abs(u)/hx if hx-abs(u)<hy-abs(v) else abs(v)/hy,0)
            return z+h*(.5*t+.5*t*t)+lift*c+lift*.18*e**10
        cut=m if top is None else m-min(top)
        for side in range(4):
            a,b=(hx,hy) if side%2==0 else (hy,hx) # a 沿檐，b 朝里
            sg=-1 if side in(0,3) else 1
            def P(u,d):
                return (x+u,y+sg*(b-d)) if side%2==0 else (x+sg*(b-d),y+u)
            def Q(u,d,up=0):
                X,Y=P(u,d); return (X,Y,Z(X-x,Y-y)+up)
            n=8; vs=[]; fs=[]; c=24
            for i in range(n+1):
                d=cut*i/n; w=a-d
                for j in range(c+1): vs.append(Q(w*(2*j/c-1),d))
            for i in range(n):
                for j in range(c):
                    k=i*(c+1)+j; q=(k,k+1,k+c+2,k+c+1); fs.append(q if (sg<0)==(side%2==0) else q[::-1])
            s.mesh(tile,vs,fs)
            gap=.17; cnt=max(3,int(2*a/gap));
            for i in range(cnt+1):
                u=-a*.985+2*a*.985*i/cnt; far=min(cut,a-abs(u))
                if far<.08: continue
                r=.052; k=max(2,min(6,int(far/.3)+1)); vs=[]; fs=[]
                for j in range(k+1):
                    d=far*j/k-.03*(j==0)
                    for du,up in((-r,0),(-r*.6,r*1.1),(r*.6,r*1.1),(r,0)):
                        X,Y=P(u+du,max(d,0)); vs.append((X,Y,Z(min(max(X-x,-hx),hx),min(max(Y-y,-hy),hy))+up))
                for j in range(k):
                    for e in range(3): q=(j*4+e,j*4+e+1,j*4+e+5,j*4+e+4); fs.append(q)
                fs.append((0,1,2,3)); s.mesh(tile+'2',vs,fs)
            # 檐口板
            vs=[];
            for j in range(c+1):
                q=Q(a*(2*j/c-1),0); vs+=[(q[0],q[1],q[2]+.02),(q[0],q[1],q[2]-.12)]
            s.mesh('eave',vs,[(2*j,2*j+1,2*j+3,2*j+2) for j in range(c)])
            vs=[];
            for j in range(c+1):
                q=Q(a*(2*j/c-1),0); X,Y=P((a-.5*m)*(2*j/c-1),.5*m); vs+=[(q[0],q[1],q[2]-.12),(X,Y,z-.02)]
            s.mesh('eave',vs,[(2*j,2*j+1,2*j+3,2*j+2) for j in range(c)])
        # 四条戗脊
        for sx in(-1,1):
            for sy in(-1,1):
                pts=[]
                for i in range(9):
                    d=cut*i/8; u,v=sx*(hx-d),sy*(hy-d); pts.append((x+u,y+v,Z(u,v)+(.12 if i==0 else 0)))
                s.tube(ridge,pts,.17,.17)
                s.rod(ridge,pts[0][0],pts[0][1],pts[0][2]+.05,.07,.26,6,.02)
        if top is None:
            L=(hx-hy) if long_x else (hy-hx); L=max(L,.12); zt=z+h
            pts=[];
            for i in range(9):
                t=2*i/8-1; e=t*L; pts.append((x+(e if long_x else 0),y+(0 if long_x else e),zt-.04+.1*abs(t)**4))
            s.tube(ridge,pts,.24,.3)
            for e in(-1,1):
                X,Y=(x+e*L,y) if long_x else (x,y+e*L); s.box(ridge,X,Y,zt+.05,.26,.26,.42,.03); s.rod(ridge,X,Y,zt+.45,.1,.26,6,.02)

    # ── 殿阁：台基、红柱、格扇、额枋、斗拱、重檐 ──
    def hall(s,x,y,z,w,d,floors=1,h=1.3,rise=1.2,tile='tile',ridge='ridge',base=.35,over=.62,steps=True,wall='plaster',shrink=.78):
        if base: s.box('stone',x,y,z,w+.9,d+.9,base*.45); s.box('stone',x,y,z+base*.45,w+.65,d+.65,base*.55)
        if steps and base:
            for i in range(5): s.box('stone',x,y-d/2-.35-.13*(4-i)-.05,z,min(w*.4,1.9),.16,base*(i+1)/5)
        z+=base
        for f in range(floors):
            hh=h*(1 if f==0 else .72); nx=max(2,int(w/.75)); ny=max(1,int(d/.8))
            s.box(wall,x,y,z,w-.36,d-.36,hh)
            for i in range(nx+1):
                for sy in(-1,1): s.rod('red',x-w/2+w*i/nx,y+sy*d/2,z,.085,hh)
                if i<nx:
                    cx=x-w/2+w*(i+.5)/nx; door=abs(cx-x)<w*.3
                    for sy in(-1,1): s.box('lattice' if door else 'window',cx,y+sy*(d/2-.17),z+(.05 if door else hh*.38),w/nx*.62,.06,hh*(.78 if door else .4))
            for i in range(ny+1):
                for sx in(-1,1): s.rod('red',x+sx*w/2,y-d/2+d*i/ny,z,.085,hh)
                if i<ny:
                    for sx in(-1,1): s.box('window',x+sx*(w/2-.17),y-d/2+d*(i+.5)/ny,z+hh*.38,.06,d/ny*.6,hh*.4)
            s.box('beam',x,y,z+hh-.2,w+.12,d+.12,.13); s.box('paint',x,y,z+hh-.07,w+.2,d+.2,.1)
            for i in range(int(w/.32)+1):
                for sy in(-1,1): s.box('beam',x-w/2+w*i/int(w/.32),y+sy*(d/2+.16),z+hh+.02,.13,.3,.17)
            for i in range(int(d/.32)+1):
                for sx in(-1,1): s.box('beam',x+sx*(w/2+.16),y-d/2+d*i/int(d/.32),z+hh+.02,.3,.13,.17)
            hx,hy=w/2+over,d/2+over; zr=z+hh+.17
            if f<floors-1:
                nw,nd=w*shrink,d*shrink; top=(nw/2-.1,nd/2-.1); m=min(hx,hy); cut=min(hx-top[0],hy-top[1])
                full=rise*m/cut*.62; s.roof(x,y,zr,hx,hy,full,tile,ridge,.3,top=(m-cut,m-cut)); t=cut/m
                z=zr+full*(.5*t+.5*t*t)-.05; s.box('red',x,y,z-.1,nw+.25,nd+.25,.22); w,d=nw,nd; z+=.1
            else: s.roof(x,y,zr,hx,hy,rise,tile,ridge,.36)
        return z

    def house(s,x,y,z,w,d,q=0,tile='tile',ridge='ridge2'):
        s.at(x,y,z,q); s.box('stone',0,0,0,w+.25,d+.25,.14); s.box('plaster',0,0,.14,w,d,.72)
        for i in(-1,1):
            for j in(-1,1): s.box('timber',i*w/2,j*d/2,.14,.1,.1,.74)
        s.box('lattice',0,-d/2-.01,.16,.42,.05,.56)
        for i in(-1,1): s.box('window',i*w*.32,-d/2-.01,.42,.3,.05,.26)
        s.box('timber',0,0,.82,w+.1,d+.1,.08); s.roof(0,0,.88,w/2+.28,d/2+.3,.62,tile,ridge,.16); s.at()

    # ── 城墙：下宽上窄，墙顶走道，内外垛口 ──
    def wall(s,a,b,z,h,t=.95,mat='brick',crenel=True):
        (x0,y0),(x1,y1)=a,b; L=math.hypot(x1-x0,y1-y0); ax=abs(x1-x0)>abs(y1-y0); cx,cy=(x0+x1)/2,(y0+y1)/2
        sx,sy=(L,t) if ax else (t,L); k=.16; X,Y=sx/2,sy/2; tx,ty=(X,Y-k) if ax else (X-k,Y)
        s.mesh(mat,[(cx-X,cy-Y,z),(cx+X,cy-Y,z),(cx+X,cy+Y,z),(cx-X,cy+Y,z),(cx-tx,cy-ty,z+h),(cx+tx,cy-ty,z+h),(cx+tx,cy+ty,z+h),(cx-tx,cy+ty,z+h)],[(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)])
        s.box('foot',cx,cy,z,sx+(0 if ax else .22),sy+(.22 if ax else 0),.28)
        s.box('cap',cx,cy,z+h-.14,sx+.02 if ax else 2*tx+.14,2*ty+.14 if ax else sy+.02,.12)
        if crenel:
            n=max(2,int(L/.5))
            for e in(-1,1):
                off=(ty if ax else tx)-.06
                s.box(mat,cx+(0 if ax else e*off),cy+(e*off if ax else 0),z+h-.02,L if ax else .15,.15 if ax else L,.13)
                for i in range(n):
                    p=-L/2+L*(i+.5)/n; X,Y=(cx+p,cy+e*off) if ax else (cx+e*off,cy+p)
                    s.box(mat,X,Y,z+h+.1,.29 if ax else .15,.15 if ax else .29,.24); s.box('cap',X,Y,z+h+.33,.32 if ax else .19,.19 if ax else .32,.05)
    def tower(s,x,y,z,h,w=1.9,floors=1,mat='brick',tile='tile',ridge='ridge',flag=False,room=1.0,rise=.95):
        s.box('foot',x,y,z,w+.35,w+.35,.35,.04); s.box(mat,x,y,z,w+.14,w+.14,h,.2); s.box('cap',x,y,z+h-.1,w-.08,w-.08,.14)
        n=4
        for i in range(n):
            p=-(w-.3)/2+(w-.3)*(i+.5)/n
            for e in(-1,1):
                s.box(mat,x+p,y+e*(w/2-.17),z+h,.26,.14,.28); s.box(mat,x+e*(w/2-.17),y+p,z+h,.14,.26,.28)
        for i in(-1,1):
            s.box('hole',x+i*w*.2,y-w/2+.02,z+h*.55,.14,.1,.34); s.box('hole',x+w/2-.02,y+i*w*.2,z+h*.55,.1,.14,.34)
        zt=s.hall(x,y,z+h,w*.6,w*.6,floors,room,rise,tile,ridge,base=.1,over=.42,steps=False,shrink=.8)
        if flag: s.flag(x,y,z+h+room*(1+.72*(floors-1))+rise*(1+.4*(floors-1))+.5,1.1)
    def gate(s,x,y,z,h,w=3.6,d=2.0,floors=2,mat='brick',tile='tile',ridge='ridge',arch=1.0,rise=1.05,arches=1,over=.6):
        s.box('foot',x,y,z,w+.4,d+.4,.35,.04); s.box(mat,x,y,z,w+.2,d+.2,h,.18); s.box('cap',x,y,z+h-.12,w-.02,d-.02,.16)
        for i in range(int(w/.48)):
            X=x-w/2+w*(i+.5)/int(w/.48); s.box(mat,X,y-d/2+.12,z+h,.28,.15,.3); s.box(mat,X,y+d/2-.12,z+h,.28,.15,.3)
        for i in range(int(d/.48)):
            Y=y-d/2+d*(i+.5)/int(d/.48)
            for e in(-1,1): s.box(mat,x+e*(w/2-.12),Y,z+h,.15,.28,.3)
        for a in range(arches):
            X=x+(a-(arches-1)/2)*arch*1.55; r=arch*(1 if arches==1 or a==(arches-1)/2 else .8)/2; H=min(h*.72,r*3.1); yy=y-d/2-.13
            for m,R,o,hh in(('stone',r+.16,0,H+.16),('door',r,-.05,H)):
                pts=[(X-R,yy+o,z),(X+R,yy+o,z)]+[(X+R*math.cos(PI*i/12),yy+o,z+hh-R+R*math.sin(PI*i/12)) for i in range(13)]; k=len(pts)
                s.mesh(m,pts+[(p[0],p[1]+.35,p[2]) for p in pts],[tuple(range(k))]+[(i,(i+1)%k,k+(i+1)%k,k+i)[::-1] for i in range(k)])
            for i in(-1,1):
                for j in range(4):
                    for c in(.3,.7): s.box('gold',X+i*r*c,yy-.08,z+.25+j*(H-r)*.27,.06,.06,.06)
            s.box('hole',X,yy-.06,z,.03,.03,H*.96)
        s.hall(x,y,z+h,w*.74,d*.62,floors,1.05,rise,tile,ridge,base=.12,over=over,steps=False,shrink=.84)
    def flag(s,x,y,z,h=1.6,col='banner'):
        s.rod('timber',x,y,z,.035,h,6); s.rod('gold',x,y,z+h,.06,.14,6,.01); vs=[]; n=7
        for i in range(n+1):
            t=i/n; vs+=[(x+.03+t*.62,y+.2*t+.09*math.sin(t*7),z+h-.05-.05*t),(x+.03+t*.62,y+.2*t+.09*math.sin(t*7),z+h-.6+.05*math.sin(t*5))]
        s.mesh(col,vs,[(2*i,2*i+1,2*i+3,2*i+2) for i in range(n)])
    def pennon(s,x,y,z,h=1.7,col='banner'):
        """竖幡。"""
        s.rod('timber',x,y,z,.04,h,6); s.box('timber',x+.15,y,z+h-.12,.4,.05,.05); s.box(col,x+.18,y,z+h-1.05,.28,.03,.94); s.rod('gold',x,y,z+h,.06,.14,6,.01)
    def rail(s,x0,y0,x1,y1,z,mat='marble'):
        L=math.hypot(x1-x0,y1-y0); n=max(1,int(L/.55)); ax=abs(x1-x0)>abs(y1-y0)
        s.box(mat,(x0+x1)/2,(y0+y1)/2,z,L if ax else .07,.07 if ax else L,.24)
        for i in range(n+1): s.box(mat,x0+(x1-x0)*i/n,y0+(y1-y0)*i/n,z,.13,.13,.36); s.rod(mat,x0+(x1-x0)*i/n,y0+(y1-y0)*i/n,z+.36,.055,.1,6,.03)
    def stairs(s,x,y0,y1,z0,z1,w,mat='marble',rail=True):
        n=max(4,int((z1-z0)/.09))
        for i in range(n): s.box(mat,x,(y0+(y1-y0)*(i+1)/n+y1)/2,z0,w,abs(y1-(y0+(y1-y0)*i/n))+.01,(z1-z0)*(i+1)/n)
        if rail:
            for e in(-1,1):
                for i in range(6): t=(i+.5)/6; s.box(mat,x+e*w/2,y0+(y1-y0)*t,z0+(z1-z0)*t,.12,abs(y1-y0)/6+.02,.34)
    def terrace(s,x,y,z,w,d,h,mat='marble',rail=True,gap=None):
        s.box(mat,x,y,z,w+.2,d+.2,h*.22); s.box(mat,x,y,z+h*.22,w,d,h*.6); s.box(mat,x,y,z+h*.82,w+.16,d+.16,h*.18)
        if rail:
            a,b=w/2-.05,d/2-.05; g=(gap or 0)/2
            if g: s.rail(x-a,y-b,x-g,y-b,z+h,mat); s.rail(x+g,y-b,x+a,y-b,z+h,mat)
            else: s.rail(x-a,y-b,x+a,y-b,z+h,mat)
            s.rail(x+a,y-b,x+a,y+b,z+h,mat); s.rail(x-a,y-b,x-a,y+b,z+h,mat); s.rail(x-a,y+b,x+a,y+b,z+h,mat)
    def tree(s,x,y,z,r=.55,kind='leaf'):
        r*=1.45
        s.rod('timber',x,y,z,.07,r*1.3,6,.045)
        for i in range(15):
            a=random.random()*2*PI; e=random.random(); R=r*(.62*math.sqrt(random.random())); s.blob(kind if random.random()<.6 else kind+'2',x+R*math.cos(a),y+R*math.sin(a),z+r*(1.15+.95*e*(1-R/r*.7)),r*(.3+.16*random.random()))
    def bush(s,x,y,z,r=.28):
        for i in range(5): s.blob('leaf' if i%2 else 'leaf2',x+(random.random()-.5)*r*1.6,y+(random.random()-.5)*r*1.6,z+r*.35,r*(.45+.25*random.random()))
    def blob(s,m,x,y,z,r):
        n,k=7,4; vs=[(x,y,z-r*.8)]; sd=random.random()*50
        for i in range(1,k):
            for j in range(n):
                a=PI*i/k; b=2*PI*j/n+i; q=r*(1+.4*noise.noise(Vector((i+sd,j*1.7,sd)))); vs.append((x+q*math.sin(a)*math.cos(b),y+q*math.sin(a)*math.sin(b),z-q*.8*math.cos(a)))
        vs.append((x,y,z+r*.8)); t=len(vs)-1; fs=[(0,1+(j+1)%n,1+j) for j in range(n)]
        for i in range(k-2): fs+=[(1+i*n+j,1+i*n+(j+1)%n,1+(i+1)*n+(j+1)%n,1+(i+1)*n+j) for j in range(n)]
        fs+=[(1+(k-2)*n+j,1+(k-2)*n+(j+1)%n,t) for j in range(n)]; s.mesh(m,vs,fs)
    def rock(s,x,y,z,rx,ry,h,seed=0,sharp=1.0,n=46):
        """山岩：高度场，棱沟分明，边缘落到地面。"""
        vs=[]; fs=[]
        for i in range(n+1):
            for j in range(n+1):
                u,v=2*i/n-1,2*j/n-1; r=math.sqrt(u*u+v*v); p=Vector((u*1.6+seed,v*1.6,seed*.7)); a=noise.noise(p*1.1)*.5; f=max(0,1-max(0,r+a*.35)**2.2)
                g=noise.ridged_multi_fractal(p*1.5,1.0,2.1,5,1.0,2.0)*.35; H=h*(f**(.55*sharp))*(.55+.5*g+.2*a)
                vs.append((x+u*rx*(1+.12*noise.noise(p*3)),y+v*ry*(1+.12*noise.noise(p*3+Vector((9,0,0)))),z+(H if f>0 else -.3)))
        for i in range(n):
            for j in range(n):
                k=i*(n+1)+j; q=(k,k+n+1,k+n+2,k+1)
                if any(vs[e][2]>z-.29 for e in q): fs.append(q)
        s.mesh('rock',vs,fs)
    def stall(s,x,y,z,col,q=0):
        s.at(x,y,z,q)
        for i in(-1,1):
            for j in(-1,1): s.rod('timber',i*.38,j*.28,0,.035,.62,5)
        s.mesh(col,[(-.5,-.42,.55),(.5,-.42,.55),(.5,0,.82),(-.5,0,.82),(.5,.42,.55),(-.5,.42,.55)],[(0,1,2,3),(3,2,4,5)]); s.box('timber',0,0,0,.66,.34,.3)
        for i in range(4): s.blob('gold' if i%2 else 'red',-.24+i*.16,-.05,.35,.07)
        s.at()

# ── 各城 ──
def ring(k,R,z,h,t,gate,mat='brick',**kw):
    k.wall((-R,-R),(-gate/2,-R),z,h,t,mat); k.wall((gate/2,-R),(R,-R),z,h,t,mat); k.wall((R,-R),(R,R),z,h,t,mat); k.wall((-R,-R),(-R,R),z,h,t,mat); k.wall((-R,R),(R,R),z,h,t,mat)
def corners(k,R,z,h,w,**kw):
    for x,y in((-R,-R),(R,-R),(R,R),(-R,R)): k.tower(x,y,z,h,w,**kw)
def town1(k):
    R=6.4; k.box('pave',0,0,0,2*R,2*R,.08); ring(k,R,0,1.75,.9,2.6); corners(k,R,0,2.2,1.55,room=.8,rise=.75); k.gate(0,-R,0,2.3,2.9,1.7,1,arch=1.0,rise=1.0)
    k.box('slab',0,-1.6,.08,1.3,8.2,.04); k.hall(0,3.3,.08,4.0,2.4,1,1.25,1.25,base=.4)
    for x,y,w,d,q in((-4.3,3.6,2.1,1.5,1),(4.3,3.6,2.1,1.5,3),(-4.3,.7,2.2,1.5,1),(4.3,.7,2.2,1.5,3),(-2.2,.3,1.6,1.2,1),(2.3,.4,1.6,1.2,3),(-4.4,-2.2,1.9,1.4,1),(4.4,-2.2,1.9,1.4,3),(-2.2,-2.3,1.5,1.2,1),(2.3,-2.2,1.5,1.2,3),(-3.4,-4.6,2.2,1.2,2),(3.5,-4.6,2.2,1.2,2)): k.house(x,y,.08,w,d,q)
    for i,(x,y) in enumerate(((-1.15,-3.9),(1.2,-3.7),(-1.15,-.9),(1.2,-1.0))): k.stall(x,y,.12,('banner','cloth','cloth2','banner')[i],1 if x<0 else 3)
    for x,y in((-2.6,4.9),(2.7,5.0),(-5.2,5.2),(5.3,-.8),(-3.1,2.0),(3.2,2.2),(-5.3,-3.7)): k.tree(x,y,.08,.55)
    k.flag(-.95,-R-.2,3.1,1.5); k.flag(.95,-R-.2,3.1,1.5)
def town2(k):
    R=7.2; k.box('pave',0,0,0,2*R,2*R,.08); ring(k,R,0,2.3,1.05,3.2); corners(k,R,0,3.0,2.0,floors=1,room=1.0,rise=1.0,flag=True); k.gate(0,-R,0,2.9,3.7,2.1,2,arch=1.2)
    k.box('slab',0,-1.9,.08,1.7,9.4,.04); k.terrace(0,3.5,.08,6.6,4.4,.6,'stone',True,1.8); k.stairs(0,.6,1.3,.08,.68,1.6,'stone',False); k.hall(0,3.7,.68,4.7,2.8,2,1.35,1.3)
    k.box('brick',-4.9,-1.4,.08,2.0,2.0,1.6,.12); k.hall(-4.9,-1.4,1.68,1.5,1.5,2,1.0,.95,base=.12,over=.5,steps=False); k.box('brick',4.9,-1.4,.08,2.0,2.0,1.6,.12); k.hall(4.9,-1.4,1.68,1.5,1.5,2,1.0,.95,base=.12,over=.5,steps=False)
    for x,y,w,d,q in((-5.3,4.6,2.3,1.5,1),(5.3,4.6,2.3,1.5,3),(-5.3,1.7,2.1,1.5,1),(5.3,1.7,2.1,1.5,3),(-2.5,-1.6,1.8,1.3,1),(2.5,-1.6,1.8,1.3,3),(-2.6,-4.0,1.8,1.3,1),(2.6,-4.0,1.8,1.3,3),(-4.9,-4.8,1.9,1.4,1),(4.9,-4.8,1.9,1.4,3)): k.house(x,y,.08,w,d,q)
    for x,y in((-3.6,.4),(3.6,.4),(-6.2,3.1),(6.2,3.1),(-3.4,-5.8),(3.5,-5.8),(-1.3,-3.0),(1.3,-3.0),(-1.3,-5.0),(1.3,-5.0),(-2.8,6.3),(2.8,6.3)): k.tree(x,y,.08,.5)
    for e in(-1,1): k.pennon(e*1.0,-.4,.1,1.7); k.pennon(e*1.0,-2.4,.1,1.7)
def town3(k):
    R=7.0; k.rock(0,0,-1.7,12.2,12.2,3.3,3.3,.3,84)
    B=.9; k.box('rock',0,0,-.6,2*R+1.6,2*R+1.6,B+.6,.35); k.box('pave',0,0,B,2*R,2*R,.08); ring(k,R,B,2.7,1.2,3.2); corners(k,R,B,3.7,2.3,floors=2,room=1.0,rise=.95,flag=True); k.gate(0,-R,B,3.5,3.9,2.3,2,arch=1.2)
    for e in(-1,1): k.tower(e*3.9,-R,B,3.1,1.6,room=.85,rise=.8);
    k.tower(R,0,B,3.1,1.7,room=.85,rise=.8); k.tower(-R,0,B,3.1,1.7,room=.85,rise=.8); k.tower(0,R,B,3.1,1.7,room=.85,rise=.8)
    r=3.9; C=B+2.1; k.box('brick',0,1.3,B,2*r+.7,2*r+.7,C-B,.3); k.box('pave',0,1.3,C,2*r,2*r,.06)
    k.at(0,1.3); ring(k,r,C,1.6,.8,2.2); corners(k,r,C,2.3,1.6,floors=1,room=.9,rise=.85); k.gate(0,-r,C,2.1,2.5,1.5,1,arch=.9); k.at()
    k.stairs(0,-5.0,-2.7,B+.08,C,1.7,'stone'); k.box('brick',0,2.2,C,4.2,3.5,1.5,.15); k.hall(0,2.2,C+1.5,3.4,2.6,3,1.2,1.2,base=.2,over=.6,steps=False,shrink=.8)
    for x,y,q in((-5.3,-4.9,1),(5.3,-4.9,3),(-5.4,-2.6,1),(5.4,-2.6,3),(-2.9,-5.1,2),(2.9,-5.1,2)): k.house(x,y,B+.08,1.7,1.2,q)
    for x,y in((-5.5,.4),(5.5,.2),(5.6,3.0),(-5.6,3.0),(-3.4,-3.6),(3.4,-3.6)): k.tree(x,y,B+.08,.5,'pine')
    k.stairs(0,-10.2,-8.0,-.9,B,2.0,'stone')
    for i in range(24):
        a=random.random()*2*PI; q=8.9+random.random()*1.2; X,Y=q*math.cos(a),q*math.sin(a)
        if not(abs(X)<1.7 and Y<0): k.bush(X,Y,-.35+random.random()*.3,.3) if i%2 else k.tree(X,Y,-.4,.48,'pine')
def moat(k,R,w,gate=2.4,bank='stone'):
    O=R+w
    k.mesh('water',[(-O,-O,-.42),(O,-O,-.42),(O,O,-.42),(-O,O,-.42)],[(0,1,2,3)]); k.box('foot',0,0,-.7,2*R+.9,2*R+.9,.7)
    for a,b,sx,sy in((0,-O,2*O+.6,.6),(0,O,2*O+.6,.6),(-O,0,.6,2*O+.6),(O,0,.6,2*O+.6)): k.box(bank,a,b,-.75,sx,sy,.72); k.box('cap',a,b,-.05,sx+.06,sy+.06,.08)
    k.rail(-O,-O,-gate/2-.3,-O,.03); k.rail(gate/2+.3,-O,O,-O,.03); k.rail(O,-O,O,O,.03); k.rail(-O,-O,-O,O,.03)
    for i in range(26):
        t=(random.random()*2-1)*O*.9; e=R+.5+random.random()*(w-1); X,Y=random.choice(((t,-e),(e,t)))
        if abs(X)>gate or Y>-R: k.rod('leaf',X,Y,-.41,.1+.07*random.random(),.012,8)
def bridge(k,R,w,wide=2.0):
    n=16; L=w+.9; y0=-R-w-.35; vs=[]
    for i in range(n):
        t=i/n; t2=(i+1)/n; z=.42*math.sin(PI*(t+t2)/2); y=y0+L*(t+t2)/2; k.box('marble',0,y,-.12+z*.55,wide,L/n+.01,.2+z*.45)
        for e in(-1,1): k.box('marble',e*wide/2,y,z+.05,.1,L/n+.01,.3)
        if i%3==1:
            for e in(-1,1): k.box('marble',e*wide/2,y,z,.17,.17,.52)
    for i in range(3):
        for e in(1,):
            X=e*wide/2+.02; cy=y0+L*(.25+.25*i); r=.27; pts=[(X,cy+r*math.cos(PI*j/8),-.4+r*1.35*math.sin(PI*j/8)) for j in range(9)]; k.mesh('hole',pts,[tuple(range(9))])
    k.box('marble',0,y0+L/2,-.75,wide-.04,L*.98,.66)
def town4(k):
    R=8.0; k.box('pave',0,0,0,2*R,2*R,.08); moat(k,R,1.9); bridge(k,R+.9,1.0+.0,2.2); G=dict(ridge='gold')
    ring(k,R,0,2.6,1.15,3.6); corners(k,R,0,3.6,2.3,floors=2,room=1.0,rise=1.0,flag=True,**G); k.gate(0,-R,0,3.3,4.4,2.4,2,arch=1.35,rise=1.2,**G); k.tower(R,0,0,3.0,1.6,room=.85,rise=.8,**G); k.tower(-R,0,0,3.0,1.6,room=.85,rise=.8,**G); k.tower(0,R,0,3.0,1.6,room=.85,rise=.8,**G)
    k.box('slab',0,-3.6,.08,2.0,8.4,.05); r=4.35; cy=2.7; k.box('stone',0,cy,.08,2*r,2*r,.5); k.at(0,cy); ring(k,r,.0,1.75,.75,2.4,'redwall'); corners(k,r,0,2.2,1.5,room=.85,rise=.85,**G); k.gate(0,-r,0,2.1,2.7,1.5,1,arch=.95,mat='redwall',**G); k.at()
    k.terrace(0,4.1,.58,6.4,4.6,.75,'marble',True,2.0); k.stairs(0,.85,1.75,.58,1.33,1.8); k.hall(0,4.3,1.33,4.7,3.0,3,1.35,1.3,over=.68,**G)
    for e in(-1,1): k.hall(e*3.2,.1,.58,1.3,1.5,1,.9,.8,base=.12,over=.35,steps=False,**G); k.tree(e*1.7,.1,.58,.42); k.rod('gold',e*.95,.55,.58,.16,.3,8,.2)
    for x,y,w,d,q in((-6.2,5.6,2.4,1.5,1),(6.2,5.6,2.4,1.5,3),(-6.2,2.6,2.2,1.5,1),(6.2,2.6,2.2,1.5,3),(-6.2,-.4,2.2,1.5,1),(6.2,-.4,2.2,1.5,3),(-6.0,-3.4,2.0,1.5,1),(6.0,-3.4,2.0,1.5,3),(-3.3,-3.6,2.0,1.5,1),(3.3,-3.6,2.0,1.5,3),(-5.0,-6.0,2.4,1.3,2),(5.0,-6.0,2.4,1.3,2)): k.house(x,y,.08,w,d,q,'tile','ridge')
    for x,y in((-1.6,-2.6),(1.6,-2.6),(-1.6,-4.4),(1.6,-4.4),(-1.6,-6.0),(1.6,-6.0),(-4.6,-2.4),(4.6,-2.4),(-6.9,4.1),(6.9,4.1),(-6.9,1.1),(6.9,1.1),(-6.9,-1.9),(6.9,-1.9)): k.tree(x,y,.08,.48)
    for e in(-1,1):
        for y in(-3.5,-5.2): k.pennon(e*1.15,y,.1,1.7)
def town5(k):
    R=9.6; k.box('pave',0,0,0,2*R,2*R,.08); moat(k,R,1.9,4.2); G=dict(tile='gtile',ridge='gold')
    for e in(-1,0,1): k.at(e*1.7,0); bridge(k,R+.9,1.0,1.35); k.at()
    ring(k,R,0,2.9,1.25,6.4,'redwall'); corners(k,R,0,4.1,2.6,floors=2,room=1.1,rise=1.05,flag=True,mat='redwall',**G)
    k.gate(0,-R,0,3.7,6.2,2.6,2,mat='redwall',arch=1.3,arches=3,rise=1.35,over=.7,**G)
    for e in(-1,1): k.tower(e*4.6,-R-.2,0,4.6,2.0,floors=3,room=1.0,rise=.9,mat='redwall',**G); k.tower(e*R,0,0,3.4,1.8,room=.9,rise=.85,mat='redwall',**G)
    k.tower(0,R,0,3.4,1.8,room=.9,rise=.85,mat='redwall',**G)
    k.box('marble',0,-4.6,.08,3.0,9.6,.05)
    # 三层白玉台
    for i,(w,d,h) in enumerate(((12.4,9.6,.85),(10.2,7.6,.85),(8.2,5.8,.85))): k.terrace(0,3.7,.08+.85*i,w,d,h,'marble',True,2.8)
    k.stairs(0,-3.0,-1.1,.08,.93,2.6); k.stairs(0,-1.25,-.1,.93,1.78,2.4); k.stairs(0,-.25,.8,1.78,2.63,2.2)
    k.hall(0,4.0,2.63,6.4,3.7,3,1.55,1.6,over=.8,shrink=.8,**G)
    for e in(-1,1):
        k.hall(e*4.35,1.0,.93,1.5,1.5,2,1.0,.95,base=.12,over=.45,steps=False,**G); k.hall(e*4.35,6.6,.93,1.5,1.5,2,1.0,.95,base=.12,over=.45,steps=False,**G)
        k.at(e*7.9,3.6,.08,1 if e<0 else 3); k.hall(0,0,0,6.4,1.5,1,1.1,1.0,base=.25,over=.45,**G); k.at()
        k.at(e*7.7,-3.6,.08,1 if e<0 else 3); k.hall(0,0,0,3.8,1.6,1,1.1,1.0,base=.25,over=.45,**G); k.at()
        k.hall(e*4.3,-5.2,.08,2.4,1.7,2,1.0,.95,base=.3,over=.45,**G); k.box('marble',e*4.3,-2.6,.08,3.0,1.7,.16); k.box('water',e*4.3,-2.6,.2,2.6,1.3,.06)
        for y in(-3.6,-5.0,-6.4,-7.6): k.tree(e*2.2,y,.08,.48); k.pennon(e*1.6,y+.7,.12,2.0)
        for x,y in((6.2,-1.0),(6.1,-7.6),(8.3,-6.9),(7.6,8.3),(3.6,8.9)): k.tree(e*x,y,.08,.52)
        k.rod('gold',e*1.7,1.2,2.63,.2,.4,8,.26); k.rod('gold',e*2.6,1.2,2.63,.2,.4,8,.26)
def gatepass(k):
    k.rock(-6.6,.4,-.3,5.0,5.6,10.5,1.7,.8,80); k.rock(7.4,1.6,-.3,4.8,5.2,9.6,8.4,.8,80); k.rock(-7.6,-4.2,-.3,3.4,3.0,4.0,4.9,.8); k.rock(8.2,-2.9,-.3,2.9,2.6,2.6,6.1,.8); k.rock(0,-1.5,-.9,11.5,8.5,1.25,2.2,.3,70)
    k.box('path',0,-3.6,-.3,2.4,7.4,.5); k.box('path',0,3.5,-.1,2.4,6,.16)
    k.wall((-6.5,0),(7.4,0),0,4.3,2.1); k.gate(0,-.1,0,4.8,5.4,3.0,3,arch=1.8,rise=1.4,over=.75)
    for e in(-1,1): k.tower(e*4.1,0,0,5.3,2.1,floors=2,room=1.0,rise=.95,flag=True); k.flag(e*2.3,-1.5,4.9,2.0); k.pennon(e*1.7,-2.4,0,2.3); k.pennon(e*1.7,-4.4,0,2.3); k.house(e*3.4,-3.3,0,1.6,1.2,1 if e<0 else 3)
    for x,y in((-3.6,-5.4),(3.4,-5.6),(-5.0,-6.4),(5.2,-6.6),(-2.6,3.4),(2.8,3.6)): k.tree(x,y,0,.7,'pine')
    for i in range(16): k.bush((random.random()-.5)*13,-5.4-random.random()*1.4,0,.32)
CITY=dict(town1=town1,town2=town2,town3=town3,town4=town4,town5=town5); CITY['pass']=gatepass

# ── 材质：程序砖缝、瓦色深浅、石纹，按世界坐标铺 ──
def lin(h): h=h.lstrip('#'); return [((int(h[i:i+2],16)/255)/12.92 if int(h[i:i+2],16)/255<=.04045 else ((int(h[i:i+2],16)/255+.055)/1.055)**2.4) for i in(0,2,4)]+[1]
MATS=dict(brick=('#A3A29C','brick',.9),redwall=('#A8483A','brick',.85),foot=('#8B8A83','brick',.9),cap=('#B7B2A4',None,.8),stone=('#BDB6A5','noise',.8),marble=('#D9D1BF','noise',.5),pave=('#C2B396','pave',.9),slab=('#D9CDB2','pave',.8),path=('#B79A6C','noise',1),
 tile=('#4C5A68','noise',.55),tile2=('#5E6E7D','noise',.5),gtile=('#C98A1E','noise',.38),gtile2=('#E8AE35','noise',.32),ridge=('#75838D',None,.55),ridge2=('#66737E',None,.6),gold=('#E9B23C',None,.3),eave=('#5A2A1E',None,.7),red=('#B5372A',None,.45),beam=('#2F6C68',None,.6),paint=('#C79435',None,.5),
 plaster=('#E3D3B0','noise',.9),lattice=('#7A2D20',None,.6),window=('#5B3322',None,.6),timber=('#6E4A2C',None,.8),door=('#A62C22',None,.5),hole=('#15100D',None,1),banner=('#C2281F',None,.8),cloth=('#D9A93C',None,.9),cloth2=('#3F7C8C',None,.9),
 leaf=('#6E9A35','noise',.8),leaf2=('#4F7F2A','noise',.8),pine=('#3F6B35','noise',.8),pine2=('#2F5530','noise',.8),rock=('#8E877A','rock',.95),water=('#2F8A8C','water',.12))
def material(n):
    col,kind,rough=MATS[n]; m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; N,L=t.nodes,t.links; b=next(x for x in N if x.type=='BSDF_PRINCIPLED'); c=lin(col); b.inputs['Base Color'].default_value=c; b.inputs['Roughness'].default_value=rough
    if n in('gold','gtile','gtile2'): b.inputs['Metallic'].default_value=.25
    if not kind: return m
    g=N.new('ShaderNodeNewGeometry'); ns=N.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value={'noise':1.6,'brick':.8,'pave':.7,'rock':1.1,'water':2.5}[kind]; ns.inputs['Detail'].default_value=6; L.new(g.outputs['Position'],ns.inputs['Vector'])
    def mix(a,bb,fac,mode='MIX'):
        x=N.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type=mode; ins=[i for i in x.inputs if i.type=='RGBA']; f=[i for i in x.inputs if i.type=='VALUE'][0]
        for s_,v in((ins[0],a),(ins[1],bb),(f,fac)):
            if hasattr(v,'links') or hasattr(v,'is_output'): L.new(v,s_)
            else: s_.default_value=v
        return [o for o in x.outputs if o.type=='RGBA'][0]
    dark=[v*.62 for v in c[:3]]+[1]; light=[min(1,v*1.28) for v in c[:3]]+[1]; out=mix(dark,light,ns.outputs[0])
    if kind in('brick','pave'):
        sep=N.new('ShaderNodeSeparateXYZ'); L.new(g.outputs['Position'],sep.inputs[0]); com=N.new('ShaderNodeCombineXYZ')
        if kind=='brick': ad=N.new('ShaderNodeMath'); L.new(sep.outputs[0],ad.inputs[0]); L.new(sep.outputs[1],ad.inputs[1]); L.new(ad.outputs[0],com.inputs[0]); L.new(sep.outputs[2],com.inputs[1])
        else: L.new(sep.outputs[0],com.inputs[0]); L.new(sep.outputs[1],com.inputs[1])
        br=N.new('ShaderNodeTexBrick'); L.new(com.outputs[0],br.inputs['Vector']); br.inputs['Scale'].default_value=1; br.inputs['Brick Width'].default_value=.52 if kind=='brick' else .7; br.inputs['Row Height'].default_value=.21 if kind=='brick' else .7; br.inputs['Mortar Size'].default_value=.018; br.inputs['Color1'].default_value=(1,1,1,1); br.inputs['Color2'].default_value=(.78,.78,.76,1); br.inputs['Mortar'].default_value=(.42,.4,.37,1); out=mix(out,br.outputs['Color'],1.0,'MULTIPLY')
    if kind=='rock':
        nz=N.new('ShaderNodeSeparateXYZ'); L.new(g.outputs['Normal'],nz.inputs[0]); mr=N.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value=.72; mr.inputs['From Max'].default_value=.93; L.new(nz.outputs[2],mr.inputs['Value']); out=mix(out,lin('#7C9440'),mr.outputs[0])
    L.new(out,b.inputs['Base Color'])
    if kind in('rock','noise','water'): bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.6 if kind=='rock' else .18; bp.inputs['Distance'].default_value=.1; L.new(ns.outputs[0],bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal'])
    return m

def render(name):
    bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(11); k=Kit(); CITY[name](k); sc=bpy.context.scene; lo=[9e9]*2; hi=[-9e9]*2; el=math.radians(45); faces=0
    for m in k.v:
        me=bpy.data.meshes.new(m); me.from_pydata(k.v[m],[],k.f[m]); me.update(); o=bpy.data.objects.new(m,me); me.materials.append(material(m)); sc.collection.objects.link(o); faces+=len(k.f[m])
        if m in('rock','leaf','leaf2','pine','pine2'): me.shade_smooth() if m!='rock' else None
        for x,y,z in k.v[m]:
            u=(x+y)/2**.5; v=z*math.cos(el)+(y-x)/2**.5*math.sin(el); lo=[min(lo[0],u),min(lo[1],v)]; hi=[max(hi[0],u),max(hi[1],v)]
    lo=[a-.15 for a in lo]; hi=[a+.15 for a in hi]
    cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
    d=Vector((math.cos(el)/2**.5,-math.cos(el)/2**.5,math.sin(el))); right=Vector((1,1,0))/2**.5; up=d.cross(right); co.location=right*(lo[0]+hi[0])/2+up*(lo[1]+hi[1])/2+d*80; co.rotation_euler=d.to_track_quat('Z','Y').to_euler(); cam.clip_end=200
    W,H=hi[0]-lo[0],hi[1]-lo[1]; cam.ortho_scale=max(W,H); w=700 if DRAFT else 1280; sc.render.resolution_x=w; sc.render.resolution_y=round(w*H/W); sc.render.resolution_percentage=100
    # 环境重建：天光蓝灰，地面以草色返照；草地只参与光照，不入画
    wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; bg=next(x for x in wo.node_tree.nodes if x.type=='BACKGROUND'); bg.inputs[0].default_value=(.62,.74,.92,1); bg.inputs[1].default_value=.75
    su=bpy.data.lights.new('s','SUN'); su.energy=4.6; su.angle=.03; su.color=(1,.93,.8); so=bpy.data.objects.new('s',su); sc.collection.objects.link(so); so.rotation_euler=Vector((-.35,-.72,.95)).to_track_quat('Z','Y').to_euler()
    me=bpy.data.meshes.new('g'); me.from_pydata([(-60,-60,-1.7),(60,-60,-1.7),(60,60,-1.7),(-60,60,-1.7)],[],[(0,1,2,3)]); go=bpy.data.objects.new('g',me); gm=bpy.data.materials.new('g'); gm.use_nodes=True; next(x for x in gm.node_tree.nodes if x.type=='BSDF_PRINCIPLED').inputs['Base Color'].default_value=lin('#7FA03A'); me.materials.append(gm); sc.collection.objects.link(go); go.visible_camera=False
    r=sc.render; r.engine='BLENDER_EEVEE'; r.film_transparent=True; r.image_settings.file_format='PNG'; r.image_settings.color_mode='RGBA'; sc.eevee.taa_render_samples=16 if DRAFT else 48
    for a,v in(('use_raytracing',True),('use_shadows',True),('fast_gi_distance',3.0)):
        if hasattr(sc.eevee,a): setattr(sc.eevee,a,v)
    sc.view_settings.view_transform='Standard'; r.filepath=str(OUT/f'{name}.png'); bpy.ops.render.render(write_still=True); print('RENDERED',name,faces,'面',sc.render.resolution_x,sc.render.resolution_y,flush=True)
if __name__=='__main__':
    for n in NAMES: render(n)
