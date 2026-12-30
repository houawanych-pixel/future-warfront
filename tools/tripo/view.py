# view.py base out.png : flat-shaded textured views (front/side/top/persp), no GPU
import numpy as np,json,sys
from PIL import Image
def load(b):
    h=json.load(open(b+'.json'));v=np.frombuffer(open(b+'.v','rb').read(),np.uint16).reshape(-1,6).astype(float)/65535
    mn,mx=np.array(h['mn']),np.array(h['mx']);p=v[:,:3]*(mx-mn)+mn;uv=v[:,3:5]*(np.array(h['umx'])-h['umn'])+h['umn'];f=np.frombuffer(open(b+'.i','rb').read(),np.uint32).reshape(-1,3).astype(int)
    return p,uv,f,np.asarray(Image.open(b+'.webp').convert('RGB')).astype(float)/255
def render(p,uv,f,tex,R,W,H,scale,cen):
    q=(p-cen)@np.array(R).T;x=q[:,0]*scale+W/2;y=H/2-q[:,1]*scale;z=q[:,2]
    T=np.stack([x[f],y[f],z[f]],-1);n=np.cross(q[f[:,1]]-q[f[:,0]],q[f[:,2]]-q[f[:,0]]);n/=np.linalg.norm(n,axis=1)[:,None]+1e-12
    c=uv[f].mean(1);th,tw=tex.shape[:2];col=tex[np.clip((c[:,1]%1*th).astype(int),0,th-1),np.clip((c[:,0]%1*tw).astype(int),0,tw-1)]
    L=np.clip(np.abs(n@np.array([.3,.6,.74])),0,1)*.8+.35;col=np.clip(col*L[:,None]*1.3,0,1)
    zb=np.full((H,W),-1e9);im=np.full((H,W,3),.45)
    # splat samples per triangle by size
    a=np.abs((T[:,1,0]-T[:,0,0])*(T[:,2,1]-T[:,0,1])-(T[:,1,1]-T[:,0,1])*(T[:,2,0]-T[:,0,0]))/2;k=np.clip(np.ceil(a*2.5).astype(int)+2,3,4000)
    idx=np.repeat(np.arange(len(f)),k);r=np.random.default_rng(0);u=r.random((len(idx),2));m=u.sum(1)>1;u[m]=1-u[m]
    P=T[idx,0]+u[:,:1]*(T[idx,1]-T[idx,0])+u[:,1:]*(T[idx,2]-T[idx,0]);xi=P[:,0].astype(int);yi=P[:,1].astype(int);ok=(xi>=0)&(xi<W)&(yi>=0)&(yi<H)
    xi,yi,zz,ii=xi[ok],yi[ok],P[ok,2],idx[ok];o=np.argsort(zz,kind='stable');im[yi[o],xi[o]]=col[ii[o]];return im
V={'front':[[1,0,0],[0,1,0],[0,0,1]],'side':[[0,0,-1],[0,1,0],[1,0,0]],'top':[[1,0,0],[0,0,-1],[0,1,0]]}
if __name__=='__main__':
    p,uv,f,t=load(sys.argv[1]);c=(p.max(0)+p.min(0))/2;s=640/np.ptp(p,axis=0).max();ims=[render(p,uv,f,t,V[k],660,660,s,c) for k in V]
    Image.fromarray((np.concatenate(ims,1)*255).astype('uint8')).save(sys.argv[2])
