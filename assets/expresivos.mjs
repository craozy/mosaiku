// los seis fondos de Material 3 Expressive, de día y de noche: node assets/expresivos.mjs los vuelve a crear (rsvg-convert y magick)
import {execFileSync} from 'node:child_process';
import {mkdtempSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const W=1600,H=900;
// las figuras de Material: un radio que late alrededor del círculo
const path=(f,n=900)=>{let d='';for(let i=0;i<n;i++){const a=i/n*2*Math.PI,r=f(a);d+=(i?'L':'M')+(r*Math.sin(a)).toFixed(5)+' '+(-r*Math.cos(a)).toFixed(5)}return d+'Z'};
const lobes=(n,k)=>path(a=>1-k+k*Math.cos(n*a)),squircle=p=>path(a=>1/Math.pow(Math.abs(Math.sin(a))**p+Math.abs(Math.cos(a))**p,1/p));
const F={c4:lobes(4,.12),c6:lobes(6,.07),c7:lobes(7,.075),c9:lobes(9,.06),c12:lobes(12,.05),clover:lobes(4,.22),flor:lobes(8,.17),sol:lobes(16,.07),redondo:squircle(4.5),circulo:lobes(1,0)};
let ids=0,defs='';
// cada masa lleva un degradado corto, de su color a uno vecino: da volumen sin dejar de ser plana
const tono=(a,b,ang=60)=>{const id='g'+ids++;defs+=`<linearGradient id="${id}" gradientTransform="rotate(${ang} .5 .5)"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;return`url(#${id})`};
const fig=(n,x,y,r,f,rot=0,o='')=>`<path d="${F[n]}" transform="translate(${x} ${y}) rotate(${rot}) scale(${r})" fill="${f}" ${o}/>`;
const pil=(x,y,w,h,f,rot=0)=>`<rect x="${-w/2}" y="${-h/2}" width="${w}" height="${h}" rx="${Math.min(w,h)/2}" transform="translate(${x} ${y}) rotate(${rot})" fill="${f}"/>`;
const ola=(y,amp,largo,fase,f)=>{let d=`M-20 ${H+20}L-20 `;for(let x=-20;x<=W+20;x+=8)d+=`${x===-20?'':'L'+x+' '}${(y+amp*Math.sin(x/largo+fase)+amp*.35*Math.sin(x/largo*2.1+fase*1.7)).toFixed(1)}`;return`<path d="${d}L${W+20} ${H+20}Z" fill="${f}"/>`};
const T={
 // figuras grandes que se asoman por los bordes
 figuras:n=>{const c=n?['#17131f','#2b2440','#4b3f78','#8f7ff0','#ff9d76','#e9ddff','#3a2f5e']:['#f3edff','#e2d6ff','#c3b0ff','#7a63e8','#ff8f66','#4a35a8','#d3c4ff'];
  return[c[0],fig('c9',300,760,430,tono(c[1],c[6]),12)+fig('clover',1330,190,420,tono(c[2],c[3],30),20)+fig('c12',1150,760,250,tono(c[4],n?'#ff7a8a':'#ffb18a'),8)+fig('redondo',640,170,150,tono(c[3],c[2]),18)+fig('sol',800,520,120,c[5],0)+pil(420,430,300,92,c[2],-28)+fig('circulo',1500,640,70,c[5])]},
 // una flor de capas giradas
 petalos:n=>{const c=n?['#1f1016','#3d1a26','#6b2b3f','#a8475c','#f0788a','#ffc2b8','#fff0ea']:['#fff0ee','#ffdcd8','#ffb9b6','#fb8a92','#e4576c','#a82c48','#fff7f2'];
  let h='';[760,620,490,370,260,160].forEach((r,i)=>h+=fig('flor',1040,470,r,tono(c[Math.min(5,i+1)],c[Math.min(5,i+(i<4?2:1))],40+i*20),i*13));
  return[c[0],h+fig('c9',1040,470,74,c[6],0)+fig('flor',150,120,190,tono(c[1],c[2]),15)+fig('circulo',330,300,34,c[3])]},
 olas:n=>{const c=n?['#0b1420','#12283f','#17456b','#1f6d9c','#46a6d6','#a9e0ff','#ffd48a']:['#e6f5ff','#c8eaff','#9ad6fb','#5bb4ea','#2a86c8','#155a94','#ffcf70'];
  return[c[0],fig('c12',1160,300,190,tono(c[6],n?'#ffb36b':'#ffb14d'),0)+ola(430,60,230,.4,tono(c[1],c[2]))+ola(540,70,260,2.2,tono(c[2],c[3]))+ola(650,64,210,4.1,tono(c[3],c[4]))+ola(770,56,250,1.1,tono(c[4],c[5]))+pil(330,210,260,70,c[1],0)+pil(470,280,170,50,c[2],0)]},
 // píldoras en diagonal, como un teclado enorme
 pildoras:n=>{const c=n?['#101a12','#1d3322','#2c5637','#4c8f57','#8fd694','#d9f7c9','#ffd36b']:['#effae8','#d3f0c8','#a6dd9d','#63b86c','#2f8a4a','#17572f','#ffc94a'];
  // filas de largos distintos, sin huecos; de vez en cuando, una figura
  let h='',k=0;const cols=[c[1],c[2],c[3],c[4],c[2],c[1],c[3]],largo=[300,170,420,230,140,350,200];
  for(let y=0;y<11;y++){let x=-160-(y*173)%260,i=y*3;while(x<1980){const w=largo[i%7],j=i*5+y*2,f=j%11===4?c[6]:cols[j%7];
   if(w===140){h+=fig(['c9','sol','clover','c6'][k++%4],x+70,y*142,70,f,k*11);x+=140}else{h+=pil(x+w/2,y*142,w,120,f===c[6]?f:tono(f,cols[(cols.indexOf(f)+1)%4],15));x+=w}
   x+=22;i++}}
  return[c[0],`<g transform="rotate(-24 800 450) translate(-90 -270)">${h}</g>`]},
 // un sol de figuras sobre el horizonte
 alba:n=>{const c=n?['#1c1210','#3f2418','#7a4020','#c96a2c','#ffab5c','#ffe0b0','#52305e']:['#fff3e2','#ffe2bd','#ffc98a','#ffa454','#ee7a2e','#b04a16','#f6c6dd'];
  return[c[0],fig('sol',860,520,560,tono(c[1],c[1]),4)+fig('c12',860,520,420,tono(c[2],c[1]),10)+fig('c9',860,520,290,tono(c[4],c[3]),0)+fig('circulo',860,520,170,n?tono(c[5],c[4]):tono('#fff0b8','#ffd27a'))+ola(640,34,300,.8,tono(c[6],c[2],10))+ola(740,40,240,2.6,tono(c[3],c[4],10))+ola(840,30,280,4.4,tono(c[4],c[5],10))+pil(300,180,240,66,c[2],0)+pil(1370,250,190,54,c[2],0)]},
 // anillos festoneados con sus lunas
 orbitas:n=>{const c=n?['#0d1a1b','#143032','#1c5052','#2f8688','#6cd0c8','#d2fff4','#ff9f8a']:['#e6faf6','#c4f0ea','#8fdcd4','#45b3ac','#168882','#0c5552','#ff8b75'];
  let h='';[[700,'c12',1],[560,'c9',2],[430,'c12',1],[310,'c7',3],[190,'c9',4]].forEach(([r,f,k],i)=>h+=fig(f,560,520,r,tono(c[k],c[Math.min(5,k+1)],30+i*25),i*9));
  return[c[0],h+fig('circulo',560,520,86,c[5])+fig('c6',1210,250,120,tono(c[6],n?'#ff7f9a':'#ffb48a'),12)+fig('circulo',1330,640,52,c[4])+fig('clover',1480,430,60,c[3],20)+fig('circulo',1010,820,30,c[6])]},
};
const TO=join(import.meta.dirname,'wallpapers'),tmp=mkdtempSync(join(tmpdir(),'expresivos-')),only=process.argv[2];
for(const k in T)for(const n of[0,1]){
 defs='';ids=0;const[bg,h]=T[k](n),f=join(tmp,'a.svg'),p=join(tmp,'a.png');
 writeFileSync(f,`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}"><defs>${defs}</defs><rect width="${W}" height="${H}" fill="${bg}"/>${h}</svg>`);
 execFileSync('rsvg-convert',['-w',only||'3840',f,'-o',p]);
 execFileSync('magick',[p,'-define','webp:method=5','-quality','93',only?join(only==='800'?process.argv[3]:TO,`${k}${n?'-noche':''}.png`):join(TO,`expresivo-${k}${n?'-noche':''}.webp`)]);
}
