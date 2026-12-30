import {MeshoptSimplifier as S} from 'meshoptimizer';import fs from 'fs';await S.ready;
const [,,b,n]=process.argv;const p=new Float32Array(fs.readFileSync(b+'.p').buffer.slice(0));const i=new Uint32Array(new Uint8Array(fs.readFileSync(b+'.i')).buffer);
const [o,e]=S.simplify(i,p,3,(+n)*3,.05,[]);fs.writeFileSync(b+'.o',Buffer.from(o.buffer,o.byteOffset,o.byteLength));console.log(b,i.length/3,'->',o.length/3,e.toFixed(4));
