"""Draws the logo: python3 tools/make_logo.py (needs Pillow)."""
import pathlib
from PIL import Image, ImageDraw, ImageFilter
S=1600
im=Image.new("RGB",(S,S)); d=ImageDraw.Draw(im)
for y in range(S):
    t=y/S; d.line([(0,y),(S,y)],fill=(int(34-14*t),int(22-8*t),int(20-6*t)))
g=Image.new("L",(400,400),0); gd=ImageDraw.Draw(g); gd.rectangle([0,0,399,399],outline=255,width=34)
g=g.filter(ImageFilter.GaussianBlur(20)).resize((S,S)); im.paste((190,20,20),(0,0),g)
d=ImageDraw.Draw(im)
d.rounded_rectangle([36,36,S-36,S-36],90,outline=(214,170,90),width=26)
# speech bubble with a healing cross
b=[260,300,1340,1060]
d.polygon([(470,1000),(760,1000),(450,1310)],fill=(246,232,200))
d.rounded_rectangle(b,170,fill=(246,232,200))
cx,cy=800,680
for w,h in ((150,470),(470,150)): d.rounded_rectangle([cx-w//2,cy-h//2,cx+w//2,cy+h//2],34,fill=(38,122,62))
# sound waves
for r in (150,250,350): d.arc([1130-r,1130-r,1130+r,1130+r],-5,95,fill=(255,196,70),width=44)
im.resize((400,400),Image.LANCZOS).save(pathlib.Path(__file__).resolve().parent.parent / "media" / "logo-old.png")
