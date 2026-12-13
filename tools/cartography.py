"""Generate two registered school maps and importable GIS layers. Run from repository root."""
import json, os, subprocess, sys
sys.dont_write_bytecode=True
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from dem import LAT, LON

dst = Path("research/cartography")
work = Path("output/maps")
work.mkdir(parents=True, exist_ok=True)
dst.mkdir(parents=True, exist_ok=True)
land = json.loads(Path("Godot/valley/landmarks.json").read_text())
k = np.cos(np.radians(LAT))
east, north = 111320*k/(1-.00669438*(1-k*k))**.5, 111350
def geo(n,e):
    return [round(LON+e/east,7),round(LAT+n/north,7)]
def run(*args):
    subprocess.run(list(map(str,args)),check=True)
bounds = geo(-2000,-2200)+geo(1200,1000)
run("gdalwarp","-overwrite","-te",*bounds,"-ts",800,800,"-r","bilinear","output/godot/terrain.tif",work/"relief.tif")
# First order registration against the geographic graticule. Keep scans outside the package.
for sheet,x,y in [(941,2166,195),(942,211,180)]:
    path=Path(f"output/map-sources/{sheet}.jpg")
    if path.exists():
        base=work/str(sheet)
        sign=-1 if sheet==941 else 1
        run("gdal_translate","-of","VRT","-a_srs","EPSG:4326","-gcp",x,y,37.5,56+20/60,
            "-gcp",x+sign*207,y,37.5+sign*.05,56+20/60,
            "-gcp",x-(9 if sheet==942 else 0),y+494,37.5,56+16/60,path,base.with_suffix(".vrt"))
        run("gdalwarp","-overwrite","-order",1,"-te",*bounds,"-ts",800,800,"-dstalpha",base.with_suffix(".vrt"),base.with_suffix(".tif"))
h=np.asarray(Image.open(work/"relief.tif"))
dy,dx=np.gradient(h,4)
light=np.clip((dx+dy)*115,-38,30)-(np.abs((h+5)%10-5)<.24)*17
def old(points):
    # Civilian features read on a 510 x 510 preview of registered rasters.
    return [[round(1200-y*3200/510),round(x*3200/510-2200)] for x,y in points]
for modern in (False,True):
    name="modern" if modern else "1941"
    paper=np.array([209,220,210] if modern else [235,222,193])
    rgb=paper+light[:,:,None]-np.clip((h-144)/65,0,1)[:,:,None]*[52,34,41]
    image=Image.fromarray(np.uint8(rgb.clip(0,255)))
    d=ImageDraw.Draw(image)
    features=[]
    def add(title,grade,source,coords,color,width=0):
        points=[(round((2200+e)/4),round((1200-n)/4)) for n,e in coords]
        xy=[geo(*p) for p in coords]
        if len(xy)==1:
            kind="Point"
            xy=xy[0]
            x,y=points[0]
            d.ellipse((x-10,y-10,x+10,y+10),fill=color,outline="white",width=3)
        else:
            kind="LineString"
            d.line(points,fill=color,width=width,joint="curve")
        features.append(dict(type="Feature",properties=dict(name=title,grade=grade,source=source,era=name),
                             geometry=dict(type=kind,coordinates=xy)))
    src="https://moskva-volga.ru/gallery/picture.php?/"
    common="https://github.com/ytrewq1qwerty2-sys/chronos/blob/graphics-engine-migration/research/valley.md"
    if modern:
        add("Яхрома · полоса застройки","C",common,[(850,-1700),(0,-1440),(-900,-1140),(-1770,-850)],"#ac8971",91)
        add("Перемилово · застройка","C",common,[(970,-45),(0,40),(-410,150),(-1200,340)],"#ac8971",67)
        canal,rail=land["canal"],land["rail"]
    else:
        add("Яхрома · ось застройки","C",src+"941/category/39",old([(80,210),(127,229),(129,297),(159,365),(186,445),(193,510)]),"#ac7556",39)
        add("Перемилово · ось застройки","C",src+"942/category/39",old([(361,0),(357,68),(365,141),(384,284)]),"#ac7556",30)
        canal=old([(272,0),(263,120),(268,206),(285,282),(323,355),(355,426),(390,510)])
        rail=old([(297,0),(292,129),(306,174),(337,244),(356,304),(390,399),(418,510)])
    source=common if modern else src+"941/category/39"
    add("Канал","C",source,canal,"#34789a",18)
    add("Железная дорога","C",source,rail,"#524f46",7)
    for a,b in zip(rail,rail[1:]):
        for n,e in np.linspace(a,b,max(2,int(np.linalg.norm(np.subtract(a,b))/70))):
            x,y=(2200+e)/4,(1200-n)/4
            d.line((x-7,y+3,x+7,y-3),"#524f46",4)
    for key,label in [("mill","Фабрика"),("church","Троицкий храм"),("ascension","Вознесенский храм"),("memorial","Мемориал")]:
        if key=="memorial" and not modern:continue
        add(label,"C",common,[land[key]],"#813b2d")
    def label(x,y,t,size=32):
        font=ImageFont.truetype(os.getenv("MAP_FONT","/System/Library/Fonts/Supplemental/Arial Bold.ttf"),size)
        d.text((x,y),t,fill="#283637",font=font,stroke_width=4,stroke_fill="#eee9d9")
    label(27,292,"Яхрома",43)
    label(485,179,"Перемилово",40)
    label(18,427,"Канал им. Москвы" if modern else "Москва — Волга",30)
    d.line((285,446,428,446),"#34789a",3)
    label(315,598,"Фабрика")
    label(316,694,"Троицкий храм",26)
    label(283,65,"Вознесенский",25)
    label(466,503,"Железная дорога",25)
    if modern:label(580,375,"Мемориал",30)
    label(26,24,"С",36)
    d.polygon([(76,25),(65,61),(76,54),(87,61)],fill="#253438")
    label(33,699,"500 м")
    d.line((31,742,31,757,156,757,156,742),"#253438",6)
    image.save(f"Godot/art/{name}.png")
    out=dst/(name+".geojson")
    out.write_text(json.dumps(dict(type="FeatureCollection",features=features),ensure_ascii=False,indent=2)+"\n")
    run("ogr2ogr","-f","GPKG","-update",work/"atlas.gpkg",out,"-nln","map_"+name,"-overwrite")
