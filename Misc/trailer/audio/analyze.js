const b=require('fs').readFileSync(process.argv[2]);let o=12;while(b.toString('ascii',o,o+4)!=='data'){o+=8+b.readUInt32LE(o+4);}o+=8;
const n=(b.length-o)/4,sr=b.readUInt32LE(24);let pk=0,clip=0,nan=0;const bars=new Array(8).fill(0);
for(let i=0;i<n;i++){for(let c=0;c<2;c++){const v=b.readInt16LE(o+i*4+c*2)/32768;if(isNaN(v))nan++;if(Math.abs(v)>=0.999)clip++;pk=Math.max(pk,Math.abs(v));bars[Math.min(7,Math.floor(i/sr/2.5))]+=v*v;}}
console.log('sr',sr,'ch',b.readUInt16LE(22),'samples',n,'dur',n/sr,'peak dBFS',(20*Math.log10(pk)).toFixed(2),'clip',clip,'nan',nan);
bars.forEach((s,k)=>console.log('bar',k+1,'RMS dBFS',(10*Math.log10(s/(2*sr*2.5))).toFixed(1)));
const t=[];for(const s of [19.0,19.5,19.9,19.99]){let e=0;const i0=Math.floor(s*sr);for(let i=i0;i<Math.min(n,i0+480);i++)e+=(b.readInt16LE(o+i*4)/32768)**2;t.push(s+':'+(10*Math.log10(e/480+1e-20)).toFixed(1));}console.log('tail RMS',t.join(' '));
