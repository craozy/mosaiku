float s_H(){return -.17;}
float s_A(){return R.x/R.y;}
float s_sd(){return h1(71.)<.5?-1.:1.;}

vec3 s_haze(){return mix(mix(C[0],C[1],.6),mix(C[1],C[2],.6),M);}


vec3 s_day(vec2 p,vec3 c){
  float u=eo((T-.6)/1.6);
  float ds=length(p-vec2(-s_A()*.30,.33-.22*(1.-u)));
  c=mix(c,C[0],.55*u*exp(-ds*6.));
  c=mix(c,C[0],aa(ds-.046)*u);
  for(int i=0;i<3;i++){
    float fi=float(i);
    float s=.75+.5*h1(fi+610.);
    float cx=(fract((fi+.2+.6*h1(fi+620.))/3.+L*.0025)-.5)*(s_A()+.5);
    vec2 q=(p-vec2(cx,.23+.075*fi+.03*h1(fi+630.)))/s;
    float d=1.;
    for(int k=0;k<4;k++){
      float fk=float(k),mid=1.-abs(fk-1.5)/1.5;
      float r=.026+.022*mid+.014*h1(fi*7.+fk+640.);
      d=min(d,length(q-vec2((fk-1.5)*.046,.014+.012*mid))-r);
    }
    d=max(d,-q.y);
    d=min(d,box(q-vec2(0.,.011),vec2(.118,.011),.011));
    vec3 cc=mix(mix(C[1],C[2],.35),C[0],smoothstep(-.005,.045,q.y-q.x*.12));
    c=mix(c,cc,aa(d*s)*.92*eo((T-1.2-.35*fi)/1.6));
  }
  return c;
}


vec3 s_sky(vec2 p){
  float t=sat((p.y-s_H())/(.5-s_H()));
  vec3 c=mix(s_haze(),mix(mix(C[1],C[2],.8),mix(C[0],C[1],.45),M),smoothstep(0.,.55,t));
  c=mix(c,mix(mix(C[2],C[3],.38),C[0],M),smoothstep(.45,1.1,t)*.8);
  
  vec2 g=p*24.,id=floor(g),f=fract(g)-.5;
  float h=h2(id+7.),k=h2(id+31.);
  vec2 o=(vec2(h2(id+3.),h2(id+13.))-.5)*.6;
  float r=mix(.0009,.0024,k*k);
  float st=aa(length(f-o)/24.-r)*step(.45,h)*smoothstep(.12,.5,t);
  st*=(.72+.28*sin(L*.6+k*40.))*eo((T-.5-k*1.4)/.9);
  c=mix(c,sol(),st*.85*M);
  
  for(int i=0;i<3;i++){
    float fi=float(i);
    float u=eo((T-1.6-.35*fi)/1.8);
    float ph=h1(fi+40.)*6.283;
    float x=p.x+.04*sin(p.y*5.+ph+L*.09);
    float b=.07+.105*fi+.06*sin(x*(2.5-fi*.35)+ph+L*.06)+.022*sin(x*6.7+ph*2.-L*.08);
    float v=p.y-b;
    float ray=.55*n1(x*15.+fi*31.+L*.13)+.45*n1(x*47.+fi*57.-L*.19);
    ray=mix(n2(vec2(x*3.+fi*31.+L*.03,p.y*16.+x*2.)),ray,M);
    float hg=(.10+.13*n1(x*4.+fi*19.+L*.07))*mix(.2,1.,u);
    float e=smoothstep(mix(-.06,-.014,M),mix(.05,.022,M),v)*exp(-max(v,0.)/hg);
    float env=.3+.7*smoothstep(.2,.7,n1(x*1.7+fi*9.+L*.04));
    float rv=smoothstep(0.,1.,sat((u*1.3-(p.x/s_A()+.5))/.3));
    float a=e*env*rv*(.4+.75*ray)*(1.-.2*fi);
    vec3 ac=mix(C[3],C[4],smoothstep(.03,.26,v+.04*fi));
    ac=mix(ac,sol(),.4*exp(-abs(v-.014)*55.)*ray);
    ac=mix(mix(C[0],C[1],.15),ac,M);
    c=mix(c,ac,sat(a*.95)*mix(.38,1.,M));
    c=mix(c,mix(C[0],C[3],M),.10*env*rv*exp(-abs(v)*7.));
  }
  if(M<1.)c=mix(s_day(p,c),c,M);
  return c;
}


void s_peak(inout vec3 c,vec2 p,vec2 top,float k,float id,float sl,vec3 lit,vec3 sh,vec3 rock){
  float x=p.x-top.x,y=top.y-p.y;
  float jag=((n1(x*38.+id*17.)-.5)*.026+(n1(x*105.+id*5.)-.5)*.008)*smoothstep(0.,.05,abs(x));
  float d=(abs(x)*k-y-jag)/sqrt(1.+k*k);
  float m=aa(d);
  if(m<=0.)return;
  float yy=max(y,0.);
  float r=x-(n1(yy*24.+id*7.)-.42)*yy*.6;
  float side=aa(r*.8);
  float dir=x<0.?1.:-1.;
  float rib=smoothstep(.52,.58,n2(vec2(x*24.+dir*yy*13.+id*11.,yy*8.+id)));
  vec3 snow=mix(sh,lit,side);
  snow=mix(snow,mix(sh,lit,.5),rib*.55*smoothstep(.02,.08,yy));
  float zig=n1(x*30.+id*3.)*.085+n1(x*78.+id*9.)*.035;
  float sn=aa((y-sl-zig+.05)*.3);
  vec3 rk=mix(rock,mix(rock,lit,.22),side);
  float vein=smoothstep(.60,.66,n2(vec2(x*46.+dir*yy*30.+id*5.,yy*11.)));
  rk=mix(rk,snow,vein*.6);
  c=mix(c,mix(rk,snow,sn),m);
}

void s_range(inout vec3 c,vec2 p,float w,float lo,float hi,float k,float id,float drop,vec3 lit,vec3 sh,vec3 rock){
  float n=floor(p.x/w);
  for(int i=-2;i<=2;i++){
    float j=n+float(i);
    float h=mix(lo,hi,h1(j+id*23.));
    float cx=(j+.5+(h1(j+id*41.)-.5)*.5)*w;
    s_peak(c,p,vec2(cx,s_H()+h-drop),k*(.9+.25*h1(j+id*59.)),j+id*13.,h*.42,lit,sh,rock);
  }
}


float s_pine(vec2 p,float h){
  h=max(h,.001);
  float t=p.y/h;
  float w=h*.2*(1.-t)*(1.15-.55*fract(t*6.));
  return max((abs(p.x)-w)*.9,-p.y);
}


vec3 s_world(vec2 p){
  float H=s_H(),sd=s_sd(),zz=mix(.88,1.14,Z);
  vec3 hz=s_haze(),c=s_sky(p);
  vec3 lit=mix(C[0],mix(mix(C[2],C[3],.35),sol(),.68),M);
  vec3 sh=mix(mix(mix(C[2],C[3],.32),C[5],.10),mix(C[1],C[2],.75),M);
  vec3 rock=mix(mix(mix(C[3],C[4],.5),C[5],.42),mix(C[0],C[1],.75),M);
  s_range(c,p,.21*zz,.13*zz,.27*zz,.85,1.,.4*(1.-eo((T-.4)/1.4)),mix(hz,lit,.36),mix(hz,sh,.5),mix(hz,rock,.38));
  c=mix(c,hz,.45*exp(-(p.y-H)*9.));
  float up=.55*(1.-eo((T-.8)/1.6));
  float mx=sd*s_A()*.13;
  s_peak(c,p,vec2(mx-sd*.19*zz,H+.27*zz-up),1.05,5.,.13,mix(hz,lit,.75),mix(hz,sh,.85),mix(hz,rock,.75));
  s_peak(c,p,vec2(mx,H+.41*zz-up),1.12,3.,.2,lit,sh,rock);
  c=mix(c,hz,.5*exp(-(p.y-H)*11.));
  vec3 sh2=mix(mix(sh,C[3],.22),mix(sh,C[1],.45),M);
  vec3 rock2=mix(mix(mix(C[3],C[4],.6),C[5],.35),mix(C[0],C[1],.5),M);
  s_range(c,p,.17*zz,.05,.145*zz,.72,2.,.3*(1.-eo((T-1.2)/1.4)),mix(lit,C[2],mix(.2,.35,M)),sh2,rock2);
  float mist=exp(-(p.y-H)*20.)*(.45+.4*n2(vec2(p.x*3.+L*.04,p.y*9.)));
  c=mix(c,mix(mix(C[0],C[1],.35),mix(hz,C[3],.18),M),sat(mist)*eo((T-1.6)/1.5));
  
  float w=.019*zz,n=floor(p.x/w),gr=back((T-1.7)/1.2);
  float hill=.012*n1(p.x*5.+3.);
  float d=p.y-H-hill*sat(gr);
  for(int i=-1;i<=1;i++){
    float j=n+float(i),cx=(j+.5+(h1(j+300.)-.5)*.5)*w;
    float h=(.018+.034*h1(j+350.))*(.45+.75*n1(cx*4.+60.))*zz*gr;
    d=min(d,s_pine(vec2(p.x-cx,p.y-H-.005),h));
  }
  c=mix(c,mix(mix(mix(C[3],C[4],.6),C[5],.48),mix(C[0],C[1],.38),M),aa(d)*sat(gr*4.));
  
  float cb=back((T-2.4)/.9);
  if(cb>.01){
    vec2 q=(p-vec2(-sd*s_A()*.17,H))/(cb*zz);
    float on=eo((T-3.3)/.9);
    c=mix(c,C[4],.5*M*on*exp(-length(q-vec2(0.,.012))*42.));
    c=mix(c,mix(mix(C[4],C[5],.8),mix(C[0],C[1],.12),M),aa(box(q-vec2(0.,.010),vec2(.021,.011),.0)));
    float rf=max(abs(q.x)*.62+q.y-.037,.019-q.y)*.85;
    c=mix(c,mix(sh,lit,q.x<0.?.85:.3),aa(rf));
    vec2 v=vec2(abs(q.x)-.009,q.y-.011);
    c=mix(c,mix(mix(C[0],C[1],.5),mix(C[4],sol(),.55),M),aa(box(v,vec2(.0038,.0042),.0005))*on);
  }
  return c;
}

vec3 scene(vec2 p){
  float H=s_H(),A=s_A();
  vec3 c;
  if(p.y>=H){
    c=s_world(p);
  }else{
    float dep=H-p.y,w=1./(dep+.06);
    float r1=n2(vec2(p.x*7.,w*4.+L*.22))-.5;
    float r2=n2(vec2(p.x*19.+9.,w*9.-L*.3))-.5;
    vec2 q=vec2(p.x+(r1*.05+r2*.02)*sat(dep*5.),H+dep*1.5+(r1*.05+r2*.02)*sat(dep*4.));
    q.y=max(q.y,H);
    c=s_world(q);
    c=mix(c,mix(mix(C[2],C[3],.45),mix(C[0],C[1],.4),M),.22+.9*dep);
    float gl=smoothstep(.70,.82,n2(vec2(p.x*5.+L*.03,w*7.+L*.16)));
    c=mix(c,mix(C[0],mix(C[3],sol(),.3),M),gl*mix(.34,.16,M)*smoothstep(0.,.06,dep));
    c=mix(c,mix(C[0],mix(C[2],sol(),.45),M),.5*aa(abs(dep-.0012)-.0009));
    c=mix(C[0],c,eo((T-1.)/1.5));
  }
  
  float rise=.3*(1.-eo((T-1.8)/1.4));
  float ax=abs(p.x)/A;
  float bank=-.475+.10*smoothstep(.16,.5,ax)+.022*n1(p.x*5.+80.)-rise;
  float zz=mix(.85,1.15,Z),cw=.078*zz,n=floor(p.x/cw);
  for(int i=-2;i<=2;i++){
    float j=n+float(i),k=h1(j+500.);
    float cx=(j+.5+(h1(j+540.)-.5)*.6)*cw;
    float e=smoothstep(.24,.47,abs(cx)/A);
    float h=(.09+.29*e)*(.6+.5*k)*zz*back((T-2.3-k*.7)/1.2);
    if(e<.02||h<.004)continue;
    float by=-.49+.10*smoothstep(.16,.5,abs(cx)/A)-rise;
    float t=sat((p.y-by)/h);
    vec2 q=p-vec2(cx+.006*t*t*sin(L*.5+k*6.283)-.006*t*t*sin(k*6.283),by);
    float d=s_pine(q,h);
    float tk=h1(j+580.);
    vec3 tc=mix(mix(mix(C[3],C[4],.5),C[5],.62+.2*tk),mix(C[0],C[1],.10+.16*tk),M);
    float sn=aa(q.x+h*.035*(1.-t))*smoothstep(.45,.75,1.-fract(t*6.));
    tc=mix(tc,mix(mix(C[0],C[1],.4),mix(C[1],C[2],.7),M),sn*.6);
    c=mix(c,tc,aa(d));
  }
  float bd=(p.y-bank)*.95;
  vec3 b1=mix(mix(C[0],C[1],.3),mix(C[1],C[2],.5),M);
  vec3 b2=mix(mix(C[1],C[2],.75),mix(C[0],C[1],.45),M);
  vec3 bc=mix(b1,b2,smoothstep(0.,.07,-bd));
  bc=mix(bc,mix(C[0],mix(C[3],sol(),.55),M),.5*smoothstep(.007,0.,-bd));
  c=mix(c,bc,aa(bd));
  
  c=mix(c,mix(mix(C[2],C[3],.35),C[0],M),mix(.16,.35,M)*smoothstep(.35,.75,length(vec2(p.x/A,p.y*.8))));
  return mix(C[0],c,io(T/1.3));
}
