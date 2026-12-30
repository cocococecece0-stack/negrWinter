"""One original enamel and letterpress sheet. Rasterise vector type, no generated material maps."""
import sys,subprocess
labels=[('М 10   СЕВЕРНЫЙ','06:15   07:40   09:20'),('ХЛЕБ   12','РЖАНОЙ   •   06–19'),
        ('МАСТЕРСКАЯ','ПРИЁМ   08–17'),('АТМ','КРУГЛОСУТОЧНО'),
        ('МЕДЬ','КОФЕ   •   ОБЖАРКА'),('WEST LANDING','FERRY   07   13   21'),
        ('ЛАВКА БУМАГИ','ПЕЧАТЬ   •   ТУШЬ'),('РЕЧНЫЕ ЧАИ','СБОР   № 04'),
        ('ВЕЧЕ РЕМЁСЕЛ','ПОСЛЕ ТРЕТЬЕГО ЗВОНА'),('ПЕРЕПЛЁТЫ','СКРИПТОРИЙ'),
        ('М 1   РАЗЪЕЗД','ОБХОД   12 КМ'),('РЛС   08','ВЫСОТА   218'),
        ('ПЕРЕПРАВА','Р 3   •   ПАВОДОК'),('МАЯК','ДЕЖУРНЫЙ   04'),
        ('14','СЕВЕРНАЯ'),('ПРИЧАЛ','ОТЛИВ   16:30')]
cmd=['convert','-size','1024x1024','xc:#342d2a','-font','DejaVu-Sans-Bold','-gravity','NorthWest']
for i,(title,sub) in enumerate(labels):
    x,y=i%4*256,i//4*256
    tone=['#203e51','#663b29','#28564f','#332932'][i//4]
    cmd+=['-fill',tone,'-stroke','#bb9060','-strokewidth','3','-draw',f'roundrectangle {x+5},{y+5} {x+250},{y+250} 11,11',
          '-stroke','none','-fill','#debc82','-draw',f'polygon {x+128},{y+26} {x+146},{y+48} {x+128},{y+70} {x+110},{y+48} rectangle {x+24},{y+141} {x+232},{y+144}']
    for text,top,pts in [(title,76,min(48,int(298/len(title)))),(sub,165,min(24,int(288/len(sub))))]:
        cmd+=['(','-background','none','-fill','#f1daa1','-font','DejaVu-Sans-Bold','-pointsize',str(pts),'label:'+text,'-resize','218x58','-gravity','center','-extent','222x59',')','-gravity','NorthWest','-geometry',f'+{x+17}+{y+top}','-composite']
subprocess.run(cmd+['-alpha','off','-strip','PNG24:'+sys.argv[1]],check=True)
