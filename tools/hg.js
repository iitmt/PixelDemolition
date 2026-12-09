const fs=require('fs');
const b=fs.readFileSync('C:/Users/tamim/Desktop/PixelRp/dev/PixelBridgeBreak-build/dam/hgrid2.bin');
const NX=b.readInt32LE(0),NY=b.readInt32LE(4),X0=b.readFloatLE(8),Y0=b.readFloatLE(12),CS=b.readFloatLE(16);
const top=new Float32Array(NX*NY),low=new Float32Array(NX*NY);
for(let i=0;i<NX*NY;i++){top[i]=b.readFloatLE(20+i*4);low[i]=b.readFloatLE(20+(NX*NY+i)*4);}
module.exports={NX,NY,X0,Y0,CS,top,low};
if(require.main===module){
const W=NX,H=NY,row=Math.ceil(W*3/4)*4,bm=Buffer.alloc(54+row*H);bm.write('BM');bm.writeUInt32LE(bm.length,2);bm.writeUInt32LE(54,10);bm.writeUInt32LE(40,14);bm.writeInt32LE(W,18);bm.writeInt32LE(H,22);bm.writeUInt16LE(1,26);bm.writeUInt16LE(24,28);
for(let y=0;y<H;y++)for(let x=0;x<W;x++){const i=y*NX+x;let h=low[i]<1e8?low[i]:top[i];let r=255,g=0,bb=255;if(h>-1e8){const t=Math.max(0,Math.min(1,(h-10)/170));r=40+200*t;g=90+120*(1-Math.abs(t-0.5)*2);bb=200*(1-t);if(Math.round(h)%5===0){r*=0.7;g*=0.7;bb*=0.7;}}const o=54+y*row+x*3;bm[o]=bb;bm[o+1]=g;bm[o+2]=r;}
const mark=(wx,wy,c)=>{const gx=Math.floor((wx-X0)/CS),gy=Math.floor((wy-Y0)/CS);for(let dx=-3;dx<=3;dx++)for(let dy=-3;dy<=3;dy++){const X=gx+dx,Y=gy+dy;if(X<0||Y<0||X>=W||Y>=H)continue;const o=54+Y*row+X*3;bm[o]=c[2];bm[o+1]=c[1];bm[o+2]=c[0];}};
mark(1660,-15,[255,0,0]);mark(587.9,-816.7,[255,255,0]);mark(592.7,-1029.4,[0,255,255]);
fs.writeFileSync(process.argv[2],bm);console.log(NX,NY,X0,Y0,CS);}
