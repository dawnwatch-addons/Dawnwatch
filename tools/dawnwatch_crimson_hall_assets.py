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
# Top-anchored ribbon. One asymmetric texture is mirrored on the opposite
# shoulder; gold follows the bend rather than drawing a separate hanging rod.
w,h=128,512
im=Image.new('RGBA',(w*S,h*S))
# Soft inward-outward sweep, with a longer trailing sash cut at an angle.
# Each horizontal slice is interpolated; no jagged segments down the cloth.
left=[(5,4),(13,8),(23,13),(43,15),(92,15),(150,21),(219,17),(290,10),(350,13),(405,23),(454,20),(477,14)]
right=[(5,113),(10,113),(20,99),(32,91),(52,88),(92,87),(150,92),(219,90),(290,81),(350,85),(405,96),(440,94)]
def sweep(nodes):
 out=[]
 for (a,x),(b,z) in zip(nodes,nodes[1:]):
  for y in range(a,b):
   t=(y-a)/(b-a); t=t*t*(3-2*t)
   out.append((x+(z-x)*t,y))
 return out+[nodes[-1][::-1]]
L,R=sweep(left),sweep(right)
cloth=L+[(35,465),(55,482),(70,458),(94,440)]+list(reversed(R))
mask=Image.new('L',im.size)
ImageDraw.Draw(mask).polygon([xy(p) for p in cloth],fill=255)
pix=im.load();m=mask.load()
for y in range(im.height):
 for x in range(im.width):
  if not m[x,y]: continue
  xx=x/S; yy=y/S
  wave=5*sin(yy*.019)+3*sin(yy*.044)
  light=26*exp(-((xx-35-wave)/12)**2)+12*exp(-((xx-66-wave)/24)**2)
  light-=12*exp(-((xx-51-wave)/6)**2)
  turn=1-min(yy/59,1)
  speck=rng.choice((-2,-1,0,0,1,2))
  pix[x,y]=(int(102+light+31*turn+speck-yy*.068),
            int(12+light*.23+27*turn+speck-yy*.011),
            int(30+light*.38+27*turn+speck-yy*.019),255)
d=ImageDraw.Draw(im)
shape(d,[(4,5),(113,5),(113,10),(99,20),(91,32),(88,43),(77,27),(22,27),(15,43),(13,23),(8,13)],(71,11,27,255))
shape(d,[(4,5),(113,5),(107,12),(94,19),(29,19),(16,26),(8,13)],(151,32,52,255))
shape(d,[(15,43),(22,27),(77,27),(88,43),(72,38),(27,40)],(86,12,30,255))
# A long, softly bending fold and two fine edge seams follow the cut.
line(d,[(x+5,y) for x,y in L if y>=42]+[(36,461),(55,476),(93,434)]+[(x-5,y) for x,y in reversed(R) if 40<=y<431],G,1.65)
line(d,[(22,47),(19,26),(12,10)],G,2.0)
line(d,[(82,49),(86,29),(95,16),(108,8)],G,2.0)
line(d,[(18,11),(103,11)],LIGHT,1.7)
line(d,[(x+8,y) for x,y in L if 51<y<455],(176,118,74,180),.8)
line(d,[(x-10,y) for x,y in R if 54<y<419],(176,118,74,145),.8)
sun(d,52,149,24)
line(d,[(58+5*sin(y*.019)+3*sin(y*.044),y) for y in range(174,412,2)],(188,119,70,165),1.6)
diamond(d,61,425,5)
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
