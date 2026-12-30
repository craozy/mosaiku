#version 440
// los fondos que hace Mosaiku para el material «brutal»: colores planos y contorno de tinta, como made.frag. C[5] es la tinta. Se compila con:
// /usr/lib/qt6/bin/qsb --qt6 -o ink.frag.qsb ink.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uT;
    float uL;
    float uS;       // de aquí sale todo el azar
    float uZ;       // tamaño del dibujo, de 0 a 1
    int uK;         // 0 azulejos, 1 rayos, 2 ondas
    vec2 uR;        // en píxeles
    vec4 c0; vec4 c1; vec4 c2; vec4 c3; vec4 c4; vec4 c5;       // fondo, hondo, medio, principal, acento y luz
};
#define PI 3.14159265
#define T uT
#define L uL
#define S uS
#define Z uZ
#define K uK
#define R uR
vec3 C[6];
float h1(float n){return fract(sin(n*127.1+S*3.17)*43758.5453);}
float h2(vec2 p){p=fract(p*vec2(.1031,.1130)+S*.0173);p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x*7.31+p.y);}
float n1(float x){float i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(h1(i),h1(i+1.),f);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+1.),f.x),f.y);}
float sat(float x){return clamp(x,0.,1.);}
float eo(float x){x=1.-sat(x);return 1.-x*x*x*x;}
float back(float x){x=sat(x)-1.;return 1.+2.4*x*x*x+1.4*x*x;}
float io(float x){x=sat(x);return x*x*x*(x*(x*6.-15.)+10.);}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
float px; float aa(float d){return sat(.5-d/px);}
float box(vec2 p,vec2 b,float r){vec2 q=abs(p)-b+r;return length(max(q,0.))+min(max(q.x,q.y),0.)-r;}

#define TINTA C[5]
vec3 tinta(vec3 c,float d,float w){return mix(c,TINTA,aa(abs(d)-w));}
vec3 color(float r){return r<.2?C[0]:r<.4?C[1]:r<.6?C[2]:r<.8?C[3]:C[4];}
float estrella(vec2 p,float r){p=abs(p);return (sqrt(p.x+1e-5)+sqrt(p.y+1e-5)-sqrt(r))*sqrt(r)*.62;}
vec3 brillo(vec3 c,vec2 p,float r,vec3 k,float w){float d=estrella(p,r);c=mix(c,k,aa(d));return tinta(c,d,w);}
vec3 trama(vec3 c,vec2 p,vec3 k,float s){vec2 f=rot(.785)*p/s;return mix(c,k,aa((length(fract(f)-.5)-.20)*s));}
// ---- azulejos: cada pieza, una figura girada; se dan la vuelta al montarse
vec3 azulejos(vec2 p){float s=1./floor(mix(11.,4.,Z));vec2 id=floor(p/s),q=(id+.5)*s,f=(p-q)/s;float r=h2(id+3.),r2=h2(id+41.),r3=h2(id+77.),r4=h2(id+12.),w=.027;
 float a=back((T-.1-length(q)*1.05-r*.5)/.7),mv=sat(L)*io(fract(L*.045+r3)*5.-4.)*1.5708;f=rot(floor(r4*4.)*1.5708+mv)*f;if(a<.999)f/=max(a,.02);
 vec3 c1=color(r2),c2=color(fract(r2+.2+floor(r*4.)*.2)),c=c1;float d=9.;
 if(r<.17){d=length(f+.5)-1.;}else if(r<.34)d=length(f)-.32;else if(r<.48)d=(f.x+f.y)*.7071;else if(r<.62)d=max(length(f)-.40,-f.y);else if(r<.78)d=min(length(f+vec2(.5,-.5)),length(f-vec2(.5,-.5)))-.5;else if(r<.90)d=estrella(f,.40);
 else{vec2 e=f/vec2(.30,.37);d=(length(e)-1.)*.32;c=mix(c,vec3(1),aa(d*s));vec2 o=f-.07*vec2(sin(L*.4+r3*9.),cos(L*.3+r2*9.));o=rot(-floor(r4*4.)*1.5708)*o;c=mix(c,TINTA,aa((length(o/vec2(.13,.18))-1.)*.14*s));c=mix(c,vec3(1),aa((length(o-vec2(.05,.06))-.045)*s));c2=c;}
 if(r<.90)c=mix(c,c2,aa(d*s));c=mix(c,TINTA,aa((abs(d)-w)*s));vec2 b=abs((p-q)/s);float lim=max(b.x,b.y)-.5*sat(a);c=mix(TINTA,c,aa((lim+w)*s));return c;}
// ---- rayos: un sol que gira, lomas planas y brillos
vec3 rayos(vec2 p){vec2 o=vec2((h1(2.)-.5)*.9,.02+.12*h1(3.));vec2 q=p-o;float an=atan(q.y,q.x),l=length(q),n=2.*floor(mix(13.,6.,Z)),gi=L*.02;
 float ray=sin((an+gi)*n*.5);vec3 bg=C[0],b2=mix(C[0],vec3(1),.30);vec3 c=mix(bg,b2,aa(-ray*l*2./n))*1.;c=mix(C[0],c,step(l,io(T/1.4)*2.));
 float k=back((T-.7)/.9);if(k>0.){float pts=12.,aa2=an-gi*3.,sec=6.28318/pts,m=mod(aa2+sec*.5,sec)-sec*.5,rr=(.19+.05*h1(5.))*k;vec2 u=l*vec2(cos(m),sin(m));float tri=max(abs(u.y)*.92+(u.x-rr*1.62)*.42,-(u.x-rr*.8));
  vec3 kt=mod(floor((aa2+sec*.5)/sec),2.)<1.?C[2]:C[4];vec2 sh=q-vec2(.016,-.018);c=mix(c,TINTA,aa(length(sh)-rr*1.12));c=mix(c,kt,aa(tri));c=tinta(c,tri,.0052);float d=l-rr;c=mix(c,C[1],aa(d));c=tinta(c,d,.0062);
  // la cara
  vec2 e=vec2(abs(q.x)-rr*.34,q.y-rr*.18)/rr;float bl=1.-.92*smoothstep(.97,.99,cos(L*.55+S))*sat(L);e.y/=max(bl,.08);float ed=(length(e/vec2(.17,.25))-1.)*.17*rr;c=mix(c,vec3(1),aa(ed));c=tinta(c,ed,.0042);c=mix(c,TINTA,aa((length((e-vec2(.03*sign(q.x),-.05))/vec2(.09,.14))-1.)*.09*rr));
  vec2 g=q/rr-vec2(0,-.16);float bo=max(length(g/vec2(.42,.46))-1.,g.y-.02+.10*(1.-g.x*g.x*5.6)*0.)*.42*rr;c=mix(c,TINTA,aa(bo));c=mix(c,C[4],aa((length((g+vec2(0,.36))/vec2(.24,.16))-1.)*.16*rr)*aa(bo+.006));}
 for(float i=0.;i<3.;i++){float a=eo((T-.5-i*.3)/1.3),x=p.x*(1.5-.25*i)+i*3.7+S+L*.012*(i+1.);float y=mix(-.13,-.37,i*.5)+.075*sin(x*1.9+h1(i)*6.)+.03*sin(x*4.1+h1(i+5.)*6.)-(1.-a)*.8,d=(p.y-y)*.88;vec3 kk=i<1.?C[3]:i<2.?C[2]:C[1];if(i==1.)kk=trama(kk,p,kk*.86,.035);c=mix(c,kk,aa(d));c=tinta(c,d,.0062);}
 for(float i=0.;i<7.;i++){vec2 u=vec2((h1(i+30.)-.5)*1.7,.02+.42*h1(i+50.));if(length(u-o)<.40)continue;float g=back((T-1.8-i*.15)/.6)*(1.+.18*sin(L*1.1+i*2.)*sat(L));if(g>0.)c=brillo(c,p-u,(.035+.035*h1(i+70.))*g,vec3(1),.0036);}
 return c;}
// ---- ondas: franjas onduladas de colores con contorno y trama
vec3 ondas(vec2 p){float n=floor(mix(12.,5.,Z)),tl=(h1(1.)-.5)*.9;vec2 q=rot(tl)*p;float wv=.055*sin(q.x*(3.5+3.*h1(2.))+h1(3.)*6.+L*.25)+.03*sin(q.x*8.*(.7+.5*h1(4.))+L*.17);float y=(q.y+wv)*n*.75+20.,i=floor(y),f=fract(y),r=h1(i+4.);
 float a=eo((T-.1-h1(i+60.)*.9)/1.5);vec3 k=color(fract(i*.2+.05+floor(h1(9.)*5.)*.2));if(r>.62)k=trama(k,q,mix(k,TINTA,.22),.034);
 float sl=1./(n*.75),e=min(f,1.-f)*sl*.86,dir=mod(i,2.)<1.?1.:-1.;vec3 c=k;c=mix(TINTA,c,1.-aa(e-.0060));float edge=(q.x*dir+1.25)-a*2.6;c=mix(c,C[0],1.-aa(edge));c=mix(c,TINTA,aa(abs(edge)-.006)*step(.001,1.-a));
 for(float j=0.;j<5.;j++){vec2 u=vec2((h1(j+30.)-.5)*1.5,(h1(j+50.)-.5)*.8);float g=back((T-1.6-j*.2)/.7),ro=(.06+.05*h1(j+70.))*max(g,0.);if(g<=0.)continue;vec2 v=rot(L*.12*(h1(j)-.5)*4.+h1(j+3.)*6.)*(p-u),vs=rot(L*.12*(h1(j)-.5)*4.+h1(j+3.)*6.)*(p-u-vec2(.013,-.015));
  float t=h1(j+90.),an=atan(v.y,v.x),as=atan(vs.y,vs.x);float d=t<.35?length(v)-ro:t<.7?length(v)-ro*(1.+.13*cos(an*8.)):box(v,vec2(ro*.86),ro*.3),ds=t<.35?length(vs)-ro:t<.7?length(vs)-ro*(1.+.13*cos(as*8.)):box(vs,vec2(ro*.86),ro*.3);
  c=mix(c,TINTA,aa(ds-.005));c=mix(c,j<2.?vec3(1):color(h1(j+44.)),aa(d*.9));c=tinta(c,d*.9,.0056);if(j<2.){vec2 z=p-u;vec2 e2=(vec2(abs(z.x)-ro*.32,z.y-ro*.12))/ro;c=mix(c,TINTA,aa((length(e2/vec2(.12,.2))-1.)*.12*ro));float bo=max(length((z/ro-vec2(0,-.22))/vec2(.36,.32))-1.,(z.y/ro+.22))*.32*ro;c=mix(c,TINTA,aa(bo));}}
 return c;}
void main() {
    C[0] = c0.rgb; C[1] = c1.rgb; C[2] = c2.rgb; C[3] = c3.rgb; C[4] = c4.rgb; C[5] = c5.rgb;
    vec2 g = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y) * R, p = (g - 0.5 * R) / R.y;
    px = 1.2 / R.y;
    vec3 c = 0.25 * ((K == 0 ? azulejos(p + vec2(.25, .12) / R.y) : K == 1 ? rayos(p + vec2(.25, .12) / R.y) : ondas(p + vec2(.25, .12) / R.y)) + (K == 0 ? azulejos(p + vec2(-.12, .25) / R.y) : K == 1 ? rayos(p + vec2(-.12, .25) / R.y) : ondas(p + vec2(-.12, .25) / R.y)) + (K == 0 ? azulejos(p + vec2(-.25, -.12) / R.y) : K == 1 ? rayos(p + vec2(-.25, -.12) / R.y) : ondas(p + vec2(-.25, -.12) / R.y)) + (K == 0 ? azulejos(p + vec2(.12, -.25) / R.y) : K == 1 ? rayos(p + vec2(.12, -.25) / R.y) : ondas(p + vec2(.12, -.25) / R.y)));
    c += (fract(52.98 * fract(dot(g, vec2(0.0671, 0.00584)))) - 0.5) / 255.0;       // sin escalones en los degradados
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
