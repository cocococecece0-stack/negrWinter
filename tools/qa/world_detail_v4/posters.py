"""One original enamel and letterpress sheet. Rasterise vector type, no generated material maps."""
import sys,subprocess
labels=[('06:15   07:40','09:20   12:45'),('ХЛЕБ   12','РЖАНОЙ   •   06–19'),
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
    tone=['#143c55','#6b2e1e','#31493b','#0e4246','#653a27','#253644','#762d1d','#522d25',
          '#453041','#372421','#27434b','#2c464f','#163d4c','#6a2921','#1a3859','#1c3843'][i]
    cmd+=['-fill',tone,'-stroke','#c79c65','-strokewidth','4','-draw',f'roundrectangle {x+7},{y+7} {x+248},{y+248} 10,10']
    # Relief motifs cut for this sign set. No outside graphic or trademark.
    art=['line 38,32 218,32 circle 66,32 72,32 circle 128,32 134,32 circle 191,32 197,32',
         'ellipse 128,40 48,18 0,360 line 107,28 99,45 line 128,24 117,43 line 149,24 137,43',
         'polyline 87,29 97,37 112,27 118,32 114,42 166,53 172,43 124,33 122,20 102,20 87,29',
         'rectangle 91,20 165,56 line 93,30 163,30 line 105,45 133,45',
         'polyline 93,25 98,48 108,54 145,54 154,25 93,25 arc 141,23 173,45 257,471',
         'polyline 80,35 102,53 151,53 176,35 80,35 line 129,14 129,35',
         'polyline 85,19 128,28 171,19 171,49 128,57 85,49 85,19 line 128,28 128,57',
         'ellipse 125,42 32,15 0,360 arc 141,26 179,50 230,456 line 92,41 76,24 line 113,21 137,21',
         'circle 128,41 151,41 polyline 86,51 128,14 170,51 line 128,14 128,65 line 106,41 150,41',
         'polyline 85,19 128,28 171,19 171,49 128,57 85,49 85,19 line 128,28 128,57']
    art += ['line 98,13 98,56 line 158,13 158,56 line 78,21 178,21 line 78,43 178,43',
            'polyline 98,56 128,15 158,56 line 110,39 146,39 line 94,26 162,26',
            'polyline 80,22 102,39 151,39 176,22 80,22 polyline 78,51 110,46 143,52 177,45',
            'polyline 100,55 116,22 140,22 155,55 100,55 line 116,36 140,36 line 77,17 179,17',
            'polyline 80,41 128,12 176,41 line 97,33 97,55 line 159,33 159,55 line 96,55 161,55',
            'polyline 80,35 102,53 151,53 176,35 80,35 line 129,14 129,35']
    cmd+=['-fill','none','-stroke','#ebc688','-strokewidth','4','-draw',
          f'translate {x},{y} '+art[i]+' line 25,148 231,148']
    if i in (8,9):
        for k in range(17):
            xx=x+7+(k*127)%233
            yy=y+9+(k*67)%233
            cmd+=['-stroke','#876044','-strokewidth','1','-draw',f'line {xx},{yy} {xx+4+k%6},{yy+2}']
    for text,top,h in [(title,65,78),(sub,153,70)]:
        cmd+=['(','+size','-background','none','-fill','#ffedc2','-stroke','none','-font','DejaVu-Sans-Bold','-pointsize','56',
              'label:'+text,'-trim','+repage','-resize',f'214x{h-12}' + ('!' if i not in (8,14) else ''),
              '-gravity','center','-extent',f'222x{h}',')','-gravity','NorthWest','-geometry',f'+{x+17}+{y+top}','-composite']
subprocess.run(cmd+['-alpha','off','-strip','PNG24:'+sys.argv[1]],check=True)
