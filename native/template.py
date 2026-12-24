"""只取导出模板包里的 android_source.zip，免去整包 1.2 GB 的下载。用法：template.py 网址 存放路径"""
import io,sys,urllib.request,zipfile
class R(io.RawIOBase):
    def __init__(s,u):
        s.u=u;r=urllib.request.urlopen(urllib.request.Request(u,method='HEAD'));s.u=r.geturl();s.n=int(r.headers['Content-Length']);s.p=0
    def seekable(s):return True
    def readable(s):return True
    def tell(s):return s.p
    def seek(s,o,w=0):s.p=o if w==0 else s.p+o if w==1 else s.n+o;return s.p
    def readinto(s,b):
        if s.p>=s.n:return 0
        e=min(s.p+len(b),s.n)-1
        d=urllib.request.urlopen(urllib.request.Request(s.u,headers={'Range':f'bytes={s.p}-{e}'})).read()
        b[:len(d)]=d;s.p+=len(d);return len(d)
z = zipfile.ZipFile(io.BufferedReader(R(sys.argv[1]), 4 << 20))
data = z.read('templates/android_source.zip')
open(sys.argv[2], 'wb').write(data)
