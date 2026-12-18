# يرسم أيقونة التطبيق (أصلية: محراب ذهبي + اسم "الصلاح" بخط Amiri على أخضر داكن).
# الاستخدام: python3 tools/make_icon.py assets/fonts/Amiri-Bold.ttf assets/icon
import sys, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
GREEN=(15,61,46); GREEN2=(30,90,69); GOLD=(201,162,39); GOLD2=(232,215,154)
font_path=sys.argv[1]; out=sys.argv[2]
S=4096

def arch(d, cx, top, w, h, color, width):
    # mihrab-like pointed arch outline
    l=cx-w/2; r=cx+w/2; base=top+h
    spring=top+w*0.62
    pts=[]
    # left side up
    for i in range(0,41):
        t=i/40
        pts.append((l, base-(base-spring)*t))
    # pointed arch: two circular arcs meeting at apex
    R=w*0.85
    # left arc center at (l+R, spring)
    c1=(l+R, spring)
    a0=math.pi; 
    apex_x=cx
    a1=math.pi+math.acos((apex_x-c1[0])/R) if False else None
    # compute angle where x=cx on circle centered c1
    ang=math.acos((cx-c1[0])/R)  # angle measured from +x
    for i in range(0,61):
        t=i/60; a=math.pi + (2*math.pi-ang - math.pi)*t
        pts.append((c1[0]+R*math.cos(a), c1[1]+R*math.sin(a)))
    c2=(r-R, spring)
    ang2=math.acos((cx-c2[0])/R)
    for i in range(0,61):
        t=i/60; a=(2*math.pi-ang2)+ (2*math.pi-(2*math.pi-ang2))*t
        pts.append((c2[0]+R*math.cos(a), c2[1]+R*math.sin(a)))
    for i in range(0,41):
        t=i/40
        pts.append((r, spring+(base-spring)*t))
    d.line(pts, fill=color, width=width, joint='curve')

def render(full_bg=True, scale=1.0):
    img=Image.new('RGBA',(S,S),(0,0,0,0))
    if full_bg:
        bg=Image.new('RGBA',(S,S),GREEN+(255,))
        g=ImageDraw.Draw(bg)
        for y in range(S):
            k=y/S
            c=tuple(int(GREEN2[i]*(1-k)+GREEN[i]*k) for i in range(3))
            g.line([(0,y),(S,y)],fill=c+(255,))
        img=bg
    layer=Image.new('RGBA',(S,S),(0,0,0,0))
    d=ImageDraw.Draw(layer)
    cx=S/2
    w=int(560*scale); h=int(640*scale); top=int(S/2-h/2-10*scale)
    arch(d,cx,top,w,h,GOLD,int(30*scale))
    # inner thin arch
    arch(d,cx,top+int(44*scale),w-int(88*scale),h-int(44*scale),GOLD2,int(8*scale))
    # crescent above apex
    r=int(46*scale); ccx=cx; ccy=top-int(10*scale)
    # text
    f=ImageFont.truetype(font_path,int(170*scale),layout_engine=ImageFont.Layout.RAQM)
    txt='الصلاح'
    bb=d.textbbox((0,0),txt,font=f,direction='rtl',language='ar')
    tw=bb[2]-bb[0]; th=bb[3]-bb[1]
    d.text((cx-tw/2-bb[0], top+h*0.6-th/2-bb[1]),txt,font=f,fill=GOLD2,direction='rtl',language='ar')
    img.alpha_composite(layer)
    return img

render(True,4.0).resize((1024,1024),Image.LANCZOS).save(out+'/icon.png')
# adaptive foreground: content must sit in inner 66% safe zone
render(False,4*0.68).resize((1024,1024),Image.LANCZOS).save(out+'/foreground.png')
