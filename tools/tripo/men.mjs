import {NodeIO} from '@gltf-transform/core';import {simplify,weld,prune,dedup} from '@gltf-transform/functions';import {MeshoptSimplifier} from 'meshoptimizer';
await MeshoptSimplifier.ready;const io=new NodeIO();
const want=process.argv.slice(2);
for(const a of want){const [f,n]=a.split('=');const d=await io.read(f);
 for(const nd of d.getRoot().listNodes())if(nd.getName().startsWith('Weapon'))nd.dispose();
 for(const m of d.getRoot().listMaterials())m.setBaseColorTexture(null);
 await d.transform(prune({keepAttributes:true}),weld());let t=0;for(const m of d.getRoot().listMeshes())for(const p of m.listPrimitives())t+=p.getIndices().getCount()/3;
 await d.transform(simplify({simplifier:MeshoptSimplifier,ratio:+n/t,error:.02}),prune({keepAttributes:true}));let u=0;for(const m of d.getRoot().listMeshes())for(const p of m.listPrimitives())u+=p.getIndices().getCount()/3;
 const o='/home/claude/hl_out/'+f.split('/').pop();await io.write(o,d);console.log(f.split('/').pop(),t,'->',u);}
