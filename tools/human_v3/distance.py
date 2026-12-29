"""Single colour atlas for 11-bone LODs and dormant rigs, from authored maps."""
from pathlib import Path
from PIL import Image
p=Path(__file__).resolve().parents[2]/'assets/human_v3/maps'
result=Image.new('RGBA',(1024,1024))
names=[f'look{i}.jpg' for i in range(9)]+[f'skin{i}.jpg' for i in range(6)]+['details.png']
for cell,name in enumerate(names):
    part=Image.open(p/name).convert('RGBA').resize((248,248),Image.Resampling.LANCZOS)
    result.paste(part,(cell%4*256+4,cell//4*256+4))
result.save(p/'distance.png')
