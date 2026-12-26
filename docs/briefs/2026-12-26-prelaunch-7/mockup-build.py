import sys,re,base64,io,html
from PIL import Image
from fontTools import subset
R='D:/Fragrance Diary/assets/'; src,out=sys.argv[1:3]
s=open(src,encoding='utf-8').read(); chars=''.join(set(re.sub(r'<style.*?</style>','',s,flags=re.S)))
def img(m):
    i=Image.open(f'{R}bottles/{m[1]}.webp').convert('RGBA'); i=i.crop(i.getbbox()); i.thumbnail((300,190)); b=io.BytesIO(); i.save(b,'WEBP',quality=78)
    return 'data:image/webp;base64,'+base64.b64encode(b.getvalue()).decode()
def font(m):
    o=subset.Options(); o.flavor='woff2' if have else None; f=subset.load_font(R+'fonts/'+m[1],o); q=subset.Subsetter(o); q.populate(text=chars); q.subset(f); b=io.BytesIO(); subset.save_font(f,b,o)
    return 'data:font/%s;base64,'%('woff2' if have else 'ttf')+base64.b64encode(b.getvalue()).decode()
try: import brotli; have=True
except ImportError: have=False
s=re.sub(r'\{\{font:(.+?)\}\}',font,s)
cache={}
s=re.sub(r'\{\{img:(.+?)\}\}',lambda m:cache.setdefault(m[1],img(m)),s)
open(out,'w',encoding='utf-8').write(s); print(len(s),have)
