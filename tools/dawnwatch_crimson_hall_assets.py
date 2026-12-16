from pathlib import Path
from PIL import Image, ImageDraw
from math import cos,sin,pi,exp
from random import Random
import sys
dst=Path(sys.argv[1]) if len(sys.argv)>1 else Path('addons/Dawnwatch/Media')
dst.mkdir(parents=True, exist_ok=True)
S=2
G=(213,154,72,255); SUB=(109,58,27,255); LIGHT=(255,221,148,255)
rng=Random(761218)
def xy(p): return tuple(round(c*S) for c in p)
def line(d,pts,color,w=1): d.line([xy(p) for p in pts],fill=color,width=max(1,round(w*S)),joint='curve')
def shape(d,pts,fill): d.polygon([xy(p) for p in pts],fill=fill)
def ellipse(d,bbox,fill=None,outline=None,width=1): d.ellipse(xy(bbox),fill,outline,round(width*S))
def rect(d,bbox,fill): d.rectangle(xy(bbox),fill)
def export(im,name): im.resize((im.width//S,im.height//S),Image.Resampling.LANCZOS).save(dst/(name+'.tga'))
def sun(draw,cx,cy,r):
 for i in range(9):
  theta=pi+i*pi/8
  pts=[(cx+cos(theta-.065)*r*.75,cy+sin(theta-.065)*r*.75),(cx+cos(theta)*r*1.28,cy+sin(theta)*r*1.28),(cx+cos(theta+.065)*r*.75,cy+sin(theta+.065)*r*.75)]
  shape(draw,pts,LIGHT if i%2==0 else G)
 draw.pieslice(xy((cx-r*.69,cy-r*.69,cx+r*.69,cy+r*.69)),180,360,fill=G)
 line(draw,[(cx-r*1.19,cy+1),(cx+r*1.19,cy+1)],LIGHT,1.8)
 line(draw,[(cx-r*.87,cy+5),(cx+r*.87,cy+5)],G,1)
def diamond(d,x,y,r):
 shape(d,[(x,y-r),(x+r,y),(x,y+r),(x-r,y)],SUB)
 shape(d,[(x,y-r*.72),(x+r*.67,y),(x,y+r*.72),(x-r*.67,y)],G)
 ellipse(d,(x-1,y-1,x+1,y+1),LIGHT)
# The standard as the window shows it : 38 x 445 points on the 40-point rail (UI/Heraldry.lua). It is drawn at
# that shape, the cloth in the left 44 columns of a 64 x 512 texture, and the game is shown only those columns
# (Heraldry.STANDARD_WIDTH), so nothing is squeezed. 0.39.1 : the first standard was drawn 128 wide and shown 38
# wide, its sun crushed and its folds stretched. One texture, mirrored on the right shoulder.
SW,SH=44,512
TOP,TIP,NOTCH=17,496,468
im=Image.new('RGBA',(64*S,SH*S))
def sway(y): return (1.4*sin(y*.021)+.8*sin(y*.047+1.3))*min(max(y-TOP,0)/70,1)
def lx(y): return 3.5+sway(y)
def rx(y): return SW-3.5+.8*sway(y)
L=[(lx(y),y) for y in range(TOP,TIP+1)]
R=[(rx(y),y) for y in range(TOP,TIP+1)]
cloth=L+[(SW/2+sway(NOTCH),NOTCH)]+list(reversed(R))
mask=Image.new('L',im.size)
ImageDraw.Draw(mask).polygon([xy(p) for p in cloth],fill=255)
pix=im.load();m=mask.load()
for y in range(im.height):
 yy=y/S
 a,b=lx(yy),rx(yy)
 for x in range(im.width):
  if not m[x,y]: continue
  rel=(x/S-a)/(b-a)
  light=24*exp(-((rel-.3)/.13)**2)+10*exp(-((rel-.64)/.2)**2)-12*exp(-((rel-.48)/.07)**2)
  turn=1-min(max(yy-TOP,0)/46,1)
  speck=rng.choice((-2,-1,0,0,1,2))
  pix[x,y]=(int(102+light+31*turn+speck-yy*.068),
            int(12+light*.23+27*turn+speck-yy*.011),
            int(30+light*.38+27*turn+speck-yy*.019),255)
d=ImageDraw.Draw(im)
# the turned top : a bright fold over the bar, its dark underside, gold along both
shape(d,[(1,4),(SW-1,4),(SW-1,15),(SW/2,20),(1,15)],(151,32,52,255))
shape(d,[(1,15),(SW/2,20),(SW-1,15),(SW-2.5,19),(SW/2,24),(2.5,19)],(71,11,27,255))
line(d,[(1,5),(SW-1,5)],LIGHT,1.7)
line(d,[(2,15.5),(SW/2,20.5),(SW-2,15.5)],G,1.3)
# a dark rim round the cloth, so it reads against the window's stone
line(d,[(x,y) for x,y in L if y>=19]+[(SW/2+sway(NOTCH),NOTCH)]+[(x,y) for x,y in reversed(R) if y>=19],(45,5,16,230),.9)
# two gold seams follow the edges and the swallowtail
line(d,[(x+3.2,y) for x,y in L if 24<=y<=TIP-9]+[(SW/2+sway(NOTCH),NOTCH-7)]+[(x-3.2,y) for x,y in reversed(R) if 24<=y<=TIP-9],G,1.2)
line(d,[(x+5.5,y) for x,y in L if 30<y<TIP-20],(176,118,74,150),.7)
sun(d,SW/2,64,11)
diamond(d,SW/2,88,3)
line(d,[(SW/2+.9*sway(y),y) for y in range(100,436,2)],(188,119,70,165),1.2)
diamond(d,SW/2+sway(448),448,4.5)
export(im,'hall_standard')

corner=Image.new('RGBA',(64*S,64*S))
d=ImageDraw.Draw(corner)
line(d,[(57,6),(20,6),(6,20),(6,57)],G,2)
line(d,[(32,10),(21,10),(10,21),(10,32)],SUB,1.6)
diamond(d,14,14,3)
export(corner,'hall_corner')
rim=Image.new('RGBA',(128*S,128*S))
d=ImageDraw.Draw(rim)
ellipse(d,(7,7,121,121),(29,10,18,240),SUB,3)
ellipse(d,(11,11,117,117),(55,13,25,240),G,2.5)
ellipse(d,(19,19,109,109),None,SUB,1.1)
for x,y in [(64,10),(64,118)]:
 diamond(d,x,y,3.6)
export(rim,'hall_medallion')
