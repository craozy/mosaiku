#version 440
// lo que rodea a cada escena de scenes/ y a las que escribe una IA («mosaiku scene»): la escena va donde la marca y define vec3 scene(vec2 p)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uT;
    float uL;
    float uS;
    float uZ;
    int uK;
    vec2 uR;
    vec4 c0; vec4 c1; vec4 c2; vec4 c3; vec4 c4; vec4 c5;
    float uM;
};
#define PI 3.14159265
#define T uT
#define L uL
#define S uS
#define Z uZ
#define R uR
#define M uM
vec3 C[6];
// ---- ayudas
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
vec3 sol(){return dot(C[5],vec3(1))>dot(C[0],vec3(1))?C[5]:mix(C[3],vec3(1),.12);}     // el color del astro
// ---- fin de las ayudas
//ESCENA
void main() {
    C[0] = c0.rgb; C[1] = c1.rgb; C[2] = c2.rgb; C[3] = c3.rgb; C[4] = c4.rgb; C[5] = c5.rgb;
    vec2 g = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y) * R;
    px = 1.2 / R.y;
    vec3 c = clamp(scene((g - 0.5 * R) / R.y), 0.0, 1.0);
    c += (fract(52.98 * fract(dot(g, vec2(0.0671, 0.00584)))) - 0.5) / 255.0;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
