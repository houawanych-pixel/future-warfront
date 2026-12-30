import numpy as np,subprocess,json,xatlas
from PIL import Image
from scipy.ndimage import distance_transform_edt
def slim(v,f,n,tag):
    # Float32Array(...) needs an aligned buffer: write exact bytes
    v.astype(np.float32).tofile(f'/tmp/claude-0/{tag}.p');f.astype(np.uint32).tofile(f'/tmp/claude-0/{tag}.i')
    print(subprocess.run(['node','slim.mjs',f'/tmp/claude-0/{tag}',str(n)],capture_output=True,text=True).stdout.strip())
    return np.fromfile(f'/tmp/claude-0/{tag}.o',np.uint32).reshape(-1,3).astype(int)
def normals(v,f,deg=42):
    a=v[f];n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);area=np.linalg.norm(n,axis=1);u=n/(area[:,None]+1e-15)
    _,w=np.unique(np.round(v/1e-5).astype(int),axis=0,return_inverse=True);w=w.ravel()[f];out=np.zeros((len(f),3,3));cos=np.cos(np.radians(deg))
    from collections import defaultdict
    at=defaultdict(list)
    for i in range(len(f)):
        for k in range(3): at[w[i,k]].append(i)
    for i in range(len(f)):
        for k in range(3):
            l=np.array(at[w[i,k]]);l=l[u[l]@u[i]>cos] if len(l)>1 else l;s=n[l].sum(0) if len(l) else n[i];out[i,k]=s/(np.linalg.norm(s)+1e-15)
    return out
def bake(name,pieces,tex,size=1024):
    H,W=tex.shape[:2];at=xatlas.Atlas();
    for q in pieces: at.add_mesh(q['v'].astype(np.float32),q['f'].astype(np.uint32))
    po=xatlas.PackOptions();po.resolution=size;po.padding=3;po.bilinear=True;co=xatlas.ChartOptions();co.max_iterations=2;at.generate(co,po);aw,ah=at.width,at.height;print(name,'atlas',aw,ah,'charts',at.chart_count,'use',round(at.utilization,2))
    img=np.zeros((size,size,3));got=np.zeros((size,size),bool);out=[]
    for k,q in enumerate(pieces):
        vm,ind,nu=at[k];ind=ind.reshape(-1,3);nu=np.asarray(nu);old=q['uv'];ff=q['f']
        T=nu[ind]*size;O=old[ff]
        for t in range(len(ff)):
            a,b,c=T[t];x0,y0=np.floor(T[t].min(0)).astype(int);x1,y1=np.ceil(T[t].max(0)).astype(int)
            X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1));px=X+.5;py=Y+.5
            d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
            if abs(d)<1e-9: continue
            u=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/d;w=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/d
            m=(u>-.02)&(w>-.02)&(u+w<1.02)&(X>=0)&(Y>=0)&(X<size)&(Y<size)
            if not m.any(): continue
            uu,ww=u[m],w[m];s=O[t,0]+uu[:,None]*(O[t,1]-O[t,0])+ww[:,None]*(O[t,2]-O[t,0])
            col=0
            for ox,oy in ((-.6,-.6),(.6,-.6),(-.6,.6),(.6,.6)): col=col+tex[np.clip((s[:,1]*H+oy).astype(int),0,H-1),np.clip((s[:,0]*W+ox).astype(int),0,W-1)]
            img[Y[m],X[m]]=col/4;got[Y[m],X[m]]=True
        out.append((ind,nu,vm))
    ix=distance_transform_edt(~got,return_distances=False,return_indices=True);img=img[ix[0],ix[1]]
    Image.fromarray((np.clip(img,0,1)*255).astype('uint8')).save(f'out/{name}.webp',quality=88,method=6)
    J=[]
    for q,(ind,nu,vm) in zip(pieces,out):
        P=q['v'][q['f']]-q['at'];N=q['n'];U=nu[ind];d=np.concatenate([P,N,U],-1).reshape(-1,8);u,inv=np.unique(np.round(d,5),axis=0,return_inverse=True)
        J.append({'name':q['name'],'at':list(map(float,q['at'])),'v':u[:,:3].round(5).tolist(),'n':u[:,3:6].round(4).tolist(),'uv':u[:,6:].round(5).tolist(),'i':inv.ravel().tolist()});print('  ',q['name'],len(q['f']),'tris',len(u),'points')
    json.dump(J,open(f'out/{name}.json','w'))
def piece(name,v,uv,f,at,n,S):
    u,inv=np.unique(f,return_inverse=True);v=v[u]*S;uv=uv[u];f=inv.reshape(-1,3);f=slim(v,f,n,name)
    u,inv=np.unique(f,return_inverse=True);v=v[u];uv=uv[u];f=inv.reshape(-1,3);a=v[f];ok=np.linalg.norm(np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]),axis=1)>1e-9;f=f[ok]
    return {'name':name,'v':v,'uv':uv,'f':f,'n':normals(v,f),'at':np.array(at)*S}
import os;os.makedirs('out',exist_ok=True)
def tank():
    d=np.load('tank_one.npz');v,uv,f=d['v'].copy(),d['uv'],d['f'];S=10.0
    # straighten: the barrel's own middle line becomes a dead straight one, level and centred
    b=(v[:,2]<.05)&(v[:,1]>.3)&(np.abs(v[:,0])<.075)
    zs=np.array([.02,-.06,-.18,-.30,-.39,-.42,-.46,-.49]);ys=np.array([.349,.360,.373,.383,.390,.392,.392,.394])
    k=np.clip((.05-v[:,2])/.04,0,1)*b;v[:,1]-=k*(np.interp(-v[:,2],-zs,ys)-.352);v[:,0]+=k*.0065
    v[:,2]-=.2;c=v[f].mean(1);x=np.abs(c[:,0]);y,z=c[:,1],c[:,2]
    tur=((y>.262)&(z>-.155))|((y>.305));turO=((y>.252)&(z>-.155))|(y>.305)
    bar=b[f].all(1);leg=(x>.118)&(y<.264);legO=(x>.105)&(y<.264)
    P=[];mk=lambda *a:P.append(piece(*a,S))
    mk('turret',v,uv,f[turO&~bar],(0,.262,.02),4200);mk('barrel',v,uv,f[bar],(0,.352,-.14),900)
    mk('hull',v,uv,f[~tur&~bar&(x<.135)&~((x>.118)&(y<.12))],(0,0,0),2600)
    for s,n in ((-1,'l'),(1,'r')):
        m=legO&(np.sign(c[:,0])==s)
        mk('front_'+n,v,uv,f[m&(z<.105)],(s*.15,.19,-.07),2300);mk('back_'+n,v,uv,f[m&(z>.085)],(s*.13,.16,.1),1500)
    return P
def ship():
    d=np.load('ship_one.npz');v,uv,f=d['v'].copy(),d['uv'],d['f'];v[:,0]-=.0215*(v[:,2]+.1)/.42
    return [piece('ship',v,uv,f,(0,0,0),15000,11.0)]
if __name__=='__main__':
    for n,g in (('walker',tank),('gunship',ship)): bake(n,g(),np.asarray(Image.open({'walker':'tank','gunship':'ship'}[n]+'.webp').convert('RGB'))/255.)
