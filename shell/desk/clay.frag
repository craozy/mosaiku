#version 440
// los fondos que hace Mosaiku para el material «relieve»: piezas de arcilla con canto y sombra, como made.frag. Se compila con:
// /usr/lib/qt6/bin/qsb --qt6 -o clay.frag.qsb clay.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uT;
    float uL;
    float uS;       // de aquí sale todo el azar
    float uZ;       // tamaño del dibujo, de 0 a 1
    int uK;         // 0 losas, 1 lomas, 2 rieles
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

// cada pieza: su distancia, lo que sobresale y su color. La luz viene de arriba a la izquierda: canto abajo, filo arriba y sombra larga
vec3 borde(vec3 k){return k*.70;}
vec3 filo(vec3 k){return mix(k,vec3(1),.42);}
vec3 sombra(vec3 c,float d,float h){return c*mix(vec3(1),vec3(.60,.55,.52),(1.-smoothstep(-h*.4,h*2.2,d))*.62);}
float dl(float d,float up){return smoothstep(.004,0.,abs(d+.003))*up;}
// ---- losas: un mosaico de teclas; algunas se hunden y otras asoman más
float pieza(vec2 f,float s,float r){float w=s*.42;return r<.62?box(f,vec2(w),w*.34):r<.80?length(f)-w:r<.92?max(length(f+w)-2.*w,box(f,vec2(w),w*.12)):abs(length(f)-w*.68)-w*.32;}
vec3 losas(vec2 p){float s=1./floor(mix(13.,5.,Z));vec3 c=mix(C[0],C[1],.55)*.93;float h=s*.13;
 for(int k=0;k<2;k++)for(int y=1;y>=-1;y--)for(int x=-1;x<=1;x++){vec2 id=floor(p/s)+vec2(float(x),float(y)),q=(id+.5)*s,f=p-q;float r=h2(id+3.),r2=h2(id+41.),r3=h2(id+77.);
  float a=back((T-.15-length(q)*.9-r*.7)/.8);if(a<=0.01)continue;float up=h*(.55+.9*r2)*(1.+.25*sin(L*.7+r3*40.)*sat(L));float tn=floor(h2(id+9.)*4.)*1.5708;mat2 m=rot(tn);
  vec3 col=r3<.60?mix(C[0],C[1],r2):r3<.74?C[2]:r3<.90?C[3]:r3<.96?C[4]:C[5];
  if(k==0){float d=pieza(m*(f-vec2(.35,-1.)*up*1.5)/max(a,.01),s,r)*a;c=sombra(c,d,up);continue;}
  float dn=pieza(m*(f-vec2(0.,-up*.75))/max(a,.01),s,r)*a,d=pieza(m*f/max(a,.01),s,r)*a,du=pieza(m*(f-vec2(0.,-s*.014))/max(a,.01),s,r)*a;
  c=mix(c,borde(col),aa(dn));c=mix(c,filo(col),aa(d));c=mix(c,col,aa(max(d,du)));}
 return c;}
// ---- lomas: capas gruesas de paisaje con un disco detrás
float loma(float x,float i){return .10*sin(x*2.1+h1(i)*6.28)+.055*sin(x*4.3+h1(i+9.)*6.28);}
vec3 lomas(vec2 p){vec3 c=C[0];float n=floor(mix(6.,3.,Z));
 vec2 sun=vec2((h1(2.)-.5)*1.1,.17+.10*h1(3.)-(1.-eo((T-.2)/1.7))*.7);float R0=.15+.05*h1(5.);
 float an=length(p-sun);c=sombra(c,abs(length(p-sun-vec2(.012,-.03))-R0*1.42)-.018,.03);c=mix(c,borde(C[1]),aa(abs(length(p-sun+vec2(0,.012))-R0*1.42)-.018));c=mix(c,filo(C[1]),aa(abs(an-R0*1.42)-.018));c=mix(c,C[1],aa(max(abs(an-R0*1.42)-.018,abs(length(p-sun+vec2(0,.003))-R0*1.42)-.018)));
 c=sombra(c,length(p-sun-vec2(.02,-.05))-R0,.05);c=mix(c,borde(C[4]),aa(length(p-sun+vec2(0,.018))-R0));c=mix(c,filo(C[4]),aa(an-R0));c=mix(c,C[4],aa(max(an-R0,length(p-sun+vec2(0,.004))-R0)));
 for(float i=0.;i<n;i++){float z=i/(n-1.),a=eo((T-.35-i*.22)/1.5),x=p.x*mix(1.25,.85,z)+i*4.7+L*.012*(1.+z*2.);float y=mix(.02,-.40,z)+loma(x,i)-(1.-a)*.9,d=(p.y-y)*.86;
  vec3 k=i<1.?C[1]:mod(i,3.)<1.?C[2]:mod(i,3.)<2.?mix(C[3],C[2],.35):C[3];if(i>=n-1.)k=mix(C[0],C[1],.2);
  c=sombra(c,d-.012,.05);c=mix(c,filo(k),aa(d));c=mix(c,k,aa(d+.0045));c=mix(c,k*.93,sat((-d-.05)*2.2)*aa(d));}
 return c;}
// ---- rieles: cintas anchas en relieve que se cruzan, con sus topes
float riel(float x,float m){return (h1(m+1.)-.5)*.62+(.13+.12*h1(m+2.))*sin(x*(1.3+1.1*h1(m+3.))+h1(m+4.)*6.28+L*.06);}
vec3 rieles(vec2 p){float A=R.x/R.y;vec3 c=mix(C[0],C[1],.18);
 for(float m=0.;m<5.;m++){float K1=m*11.;vec2 q=rot((h1(K1+9.)-.5)*1.5)*p;if(h1(K1+8.)>.5)q.x=-q.x;float e=.002,y=riel(q.x,K1),dy=(riel(q.x+e,K1)-y)/e,g=sqrt(1.+dy*dy),w=mix(.028,.075,Z)*(.8+.7*h1(K1+7.));
  float head=-A*.5-.7+io((T-.1-m*.42)/2.2)*(A+1.6);vec3 k=m<1.?C[1]:m<2.?C[2]:m<3.?C[3]:m<4.?C[4]:C[2];
  float d=max(abs(q.y-y)/g-w,q.x-head),ds=max(abs(p.y*0.+q.y+.03-y)/g-w,q.x-head-.012),dn=max(abs((rot((h1(K1+9.)-.5)*1.5)*(p+vec2(0.,.016))).y-y)/g-w,q.x-head);
  c=sombra(c,ds,.045);c=mix(c,borde(k),aa(dn));c=mix(c,filo(k),aa(d));c=mix(c,k,aa(d+.004));c=mix(c,k*.90,aa(abs(q.y-y)/g-w*.16)*step(q.x,head-.05));
  for(int j=0;j<2;j++){float bx=(float(j)-.5)*A*.55+(h1(K1+20.+float(j))-.5)*.4,by=riel(bx,K1);float b=back((T-1.6-m*.35-float(j)*.2)/.7);if(b<=0.)continue;vec2 o=q-vec2(bx,by);float r=w*1.55*b;vec3 kb=j==0?C[5]:mix(C[0],vec3(1),.2);
   c=sombra(c,length(o-vec2(.01,-.025))-r,.03);c=mix(c,borde(kb),aa(length(o+vec2(0,.011))-r));c=mix(c,filo(kb),aa(length(o)-r));c=mix(c,kb,aa(length(o+vec2(0,.003))-r+.001));c=mix(c,k,aa(length(o)-r*.45));}}
 return c;}
void main() {
    C[0] = c0.rgb; C[1] = c1.rgb; C[2] = c2.rgb; C[3] = c3.rgb; C[4] = c4.rgb; C[5] = c5.rgb;
    vec2 g = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y) * R, p = (g - 0.5 * R) / R.y;
    px = 1.2 / R.y;
    vec3 c = K == 0 ? losas(p) : K == 1 ? lomas(p) : rieles(p);
    c += (fract(52.98 * fract(dot(g, vec2(0.0671, 0.00584)))) - 0.5) / 255.0;       // sin escalones en los degradados
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
