import numpy as np
from view import load,render,V
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
from PIL import Image
def comps(b):
    p,uv,f,t=load(b);q=np.round(p/ (np.ptp(p,axis=0).max()*2e-4)).astype(int);_,w=np.unique(q,axis=0,return_inverse=True);w=w.ravel()
    g=w[f];n=w.max()+1;e=np.concatenate([g[:,:2],g[:,1:]]);k,l=cc(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)),False);return p,uv,f,t,l[g[:,0]]
if __name__=='__main__':
    for b,o in [('tank',[2,1,3,5,4]),('ship',[1,3,4,0,2])]:
        p,uv,f,t,L=comps(b);rows=[]
        for i in o:
            ff=f[L==i];v=p[ff].reshape(-1,3);c=(v.max(0)+v.min(0))/2;s=380/np.ptp(v,axis=0).max()
            rows.append(np.concatenate([render(p,uv,ff,t,V[k],400,400,s,c) for k in V],0))
        Image.fromarray((np.concatenate(rows,1)*255).astype('uint8')).save(b+'_c.png')
