import fs from 'fs';import {MeshoptDecoder} from 'meshoptimizer';await MeshoptDecoder.ready;
const [,,f,o]=process.argv;const b=fs.readFileSync(f);const n=b.readUInt32LE(0);const h=JSON.parse(b.subarray(4,4+n));let p=4+n;
const ve=new Uint8Array(b.subarray(p,p+=h.ve)),ie=new Uint8Array(b.subarray(p,p+=h.ie)),im=b.subarray(p,p+=h.im);
const v=new Uint8Array(h.n*12),i=new Uint8Array(h.ni*4);MeshoptDecoder.decodeVertexBuffer(v,h.n,12,ve);MeshoptDecoder.decodeIndexBuffer(i,h.ni,4,ie);
fs.writeFileSync(o+'.v',v);fs.writeFileSync(o+'.i',i);fs.writeFileSync(o+'.webp',im);fs.writeFileSync(o+'.json',JSON.stringify(h));console.log(h)
