#version 440
// los fondos que hace Mosaiku: se montan solos (T, en segundos) y acaban quietos; con L > 0 siguen moviéndose despacio. Se compila con:
// /usr/lib/qt6/bin/qsb --qt6 -o made.frag.qsb made.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uT;
    float uL;
    float uS;       // de aquí sale todo el azar
    float uZ;       // tamaño del dibujo, de 0 a 1
    int uK;         // 0 teselas, 1 dunas, 2 cintas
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
vec3 sol(){return dot(C[5],vec3(1))>dot(C[0],vec3(1))?C[5]:mix(C[3],vec3(1),.12);}
// ---- teselas: un paisaje de mosaico
vec3 land(vec2 q){float hz=-.06+.10*(h1(1.)-.5);vec2 sun=vec2((h1(2.)-.5)*1.0,hz+.10+.20*h1(3.));float d=length(q-sun);
 vec3 c=mix(C[3],C[2],smoothstep(hz,hz+.22,q.y));c=mix(c,C[1],smoothstep(hz+.16,.52,q.y));c=mix(c,C[4],.75*exp(-pow((q.y-hz-.03)*7.,2.)));
 c=mix(c,C[4],.65*smoothstep(.42,.10,d));c=mix(c,C[2],.45*smoothstep(.45,.75,n2(q*vec2(1.6,6.)+vec2(L*.05,4.)))*smoothstep(hz,hz+.2,q.y));
 if(d<.105+.03*h1(4.))c=sol();
 for(int i=0;i<4;i++){float f=float(i),y=hz-.02-.115*f+(.24-.03*f)*(n1(q.x*(1.7+f*.5)+f*17.+20.)-.42)+.05*(n1(q.x*7.+f*9.)-.5);if(q.y<y)c=mix(mix(C[3],C[2],.55),C[0],.18+f*.25)+.05*C[4]*smoothstep(.07,0.,y-q.y);}
 return c;}
vec3 teselas(vec2 p){float s=1./floor(mix(58.,18.,Z));vec2 id=floor(p/s),q=(id+.5)*s,f=p-q;float r=h2(id+7.),r2=h2(id+31.);
 float d=length(q-vec2((h1(2.)-.5),.1))*1.15+r*.45,a=(T-.15-d)/.75,k=back(a);vec3 c=land(q)*(.90+.2*r2);
 float tw=.5+.5*sin(L*.9*(0.5+r)+r2*40.);c+=.07*C[4]*smoothstep(.75,1.,tw)*sat(L*.2);
 c=mix(C[5],c,smoothstep(.15,.95,a));float w=s*.45*max(k,0.),rd=r<.28?w:w*.32;return mix(C[0]*.55,c,aa(box(f,vec2(w),rd))*step(0.,a));}
// ---- dunas: capas que suben, con el sol detrás
vec3 dunas(vec2 p){float hz=.02+.12*h1(1.);vec3 c=mix(C[4],C[3],smoothstep(-.1,.18,p.y-hz+.1));c=mix(c,C[2],smoothstep(.05,.48,p.y));c=mix(c,C[1],.6*smoothstep(.25,.6,p.y));c=mix(C[0],c,eo(T/1.2));
 vec2 sun=vec2((h1(2.)-.5)*1.0,hz+.20-(1.-eo((T-.3)/1.9))*.55);float d=length(p-sun),r=.13+.05*h1(5.);vec3 so=dot(C[5],vec3(1))>dot(C[0],vec3(1))?C[5]:mix(C[0],vec3(1),.6);c=mix(c,so,.20*aa(d-r*1.75));c=mix(c,so,.28*aa(d-r*1.36));c=mix(c,so,aa(d-r));
 float n=floor(mix(9.,4.,Z));for(float i=0.;i<n;i++){float z=i/(n-1.),a=eo((T-.25-i*.13)/1.5);float fr=mix(1.1,.75,z)*mix(1.5,.8,Z),x=p.x*fr+i*5.3+S+L*.018*(1.+z*2.)+(1.-a)*.5;
  float y=mix(hz-.02,-.43,pow(z,.9))+mix(.09,.17,z)*(sin(x*2.3+h1(i)*6.)*.6+sin(x*4.1+h1(i+9.)*6.)*.28)-(1.-a)*.9;float e=p.y-y;
  vec3 b=z<.34?mix(C[4],C[3],z/.34):z<.7?mix(C[3],C[2],(z-.34)/.36):mix(C[2],C[1],(z-.7)/.3);b=mix(b*1.0,b*.70,sat(-e*3.2));b=mix(b,C[5],.28*sat(1.+e/.012)*step(e,0.));c=mix(c,b,aa(e*.85));}
 return c;}
// ---- cintas: franjas que recorren la pantalla
float cur(float x,float m){return (h1(m+1.)-.5)*.5+(.17+.14*h1(m+2.))*sin(x*(1.5+1.3*h1(m+3.))+h1(m+4.)*6.28+L*.10)+.07*sin(x*3.4+h1(m+5.)*6.28-L*.07);}
vec3 cintas(vec2 p){float A=R.x/R.y;vec3 c=mix(C[0],C[1],.35);for(float m=0.;m<3.;m++){float M=m*13.;vec2 q=rot((h1(M+9.)-.5)*1.3)*p;if(h1(M+8.)>.5)q.x=-q.x;float e=.002,y=cur(q.x,M),dy=(cur(q.x+e,M)-y)/e,d=(q.y-y)/sqrt(1.+dy*dy);
  float w=mix(.026,.075,Z)*(1.-.12*m),n=5.;float i=floor(d/w+n*.5);if(i<0.||i>=n){if(abs(d)-n*.5*w>px)continue;i=clamp(i,0.,n-1.);}
  float head=-A*.5-.6+io((T-.1-m*.38-i*.07)/2.3)*(A+1.3);float off=(i+.5-n*.5)*w;vec2 u=vec2((q.x-head)*sqrt(1.+dy*dy),d-off);float s=u.x<0.?abs(u.y)-w*.5:length(u)-w*.5;
  vec3 k=i<1.?C[2]:i<2.?C[3]:i<3.?C[4]:i<4.?C[5]:mix(C[3],C[2],.5);if(h1(M+6.)>.5)k=i<1.?C[5]:i<2.?C[4]:i<3.?C[3]:i<4.?C[2]:mix(C[2],C[1],.6);
  c=mix(c,k,aa(s-px*.35));}
 return c;}
void main() {
    C[0] = c0.rgb; C[1] = c1.rgb; C[2] = c2.rgb; C[3] = c3.rgb; C[4] = c4.rgb; C[5] = c5.rgb;
    vec2 g = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y) * R, p = (g - 0.5 * R) / R.y;
    px = 1.2 / R.y;
    vec3 c = K == 0 ? teselas(p) : K == 1 ? dunas(p) : 0.25 * (cintas(p + vec2(0.25, 0.12) / R.y) + cintas(p + vec2(-0.12, 0.25) / R.y) + cintas(p + vec2(-0.25, -0.12) / R.y) + cintas(p + vec2(0.12, -0.25) / R.y));
    c += (fract(52.98 * fract(dot(g, vec2(0.0671, 0.00584)))) - 0.5) / 255.0;       // sin escalones en los degradados
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
