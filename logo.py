from PIL import Image, ImageDraw
n=1024
im=Image.new('RGBA',(n,n))
d=ImageDraw.Draw(im)
d.rounded_rectangle((0,0,n-1,n-1),240,fill='#6445ed')
for i in range(n):
 for j in range(n):
  if im.getpixel((i,j))[3]:
   k=(i+j)/2048
   im.putpixel((i,j),(int(159-99*k),int(87-31*k),int(255-38*k),255))
pts=[(188,476),(386,278),(619,278),(619,181),(842,348),(619,516),(619,417),(439,417),(379,476)]
d.polygon(pts,fill='white')
d.polygon([(n-x,n-y) for x,y in pts],fill='#77ffe8')
im.save('logo.png')
im.save('windows/runner/resources/app_icon.ico',sizes=[(s,s) for s in (16,24,32,48,64,128,256)])
for name,size in zip(['m','h','xh','xxh','xxxh'],[48,72,96,144,192]):
 im.resize((size,size),Image.Resampling.LANCZOS).save('android/app/src/main/res/mipmap-'+name+'dpi/ic_launcher.png')
