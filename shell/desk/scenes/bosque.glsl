float s_fx(){return (h1(3.)-.5)*.36*R.x/R.y;}

vec3 s_layer(float k){
  vec3 d=mix(mix(C[2],C[3],.14),C[0],k);
  vec3 l=mix(mix(C[1],C[3],.28),mix(mix(C[3],C[4],.45),C[5],.55),k);
  return mix(l,d,M);
}

float s_gnd(float x,float base,float id){
  return base+.09*(n1(x*2.3+id*17.)-.5)+.10*smoothstep(.1,.9,abs(x-s_fx()));
}


float s_pine(vec2 q,float h,float n){
  float w=h*.23;
  float ax=abs(q.x);
  float t=(q.y+ax*.22)/h*n;
  float i=floor(t),f=t-i;
  float hw=w*mix(1.-i/n,(1.-(i+1.)/n)*.45,f);
  if(i<0.) hw=h*.022;
  if(i>=n) hw=-(t-n)*h/n;
  float d=(ax-hw)*.85;
  if(i>=-1.&&i<n-1.) d=min(d,max(ax-w*(1.-(i+1.)/n),(1.-f)*h/n));
  return d;
}


vec2 s_pines(vec2 p,float cw,float hh,float base,float n,float id,float t0,float cl){
  float fx=s_fx();
  float drop=(1.-eo((T-t0)/.9))*.65;
  float m=0.,lit=0.;
  float c=floor(p.x/cw);
  for(int j=0;j<3;j++){
    float k=c+float(j)-1.;
    float r=h1(k+id*31.),r2=h1(k*1.7+id*53.+9.);
    float cx=(k+.5+(r-.5)*.6)*cw;
    float g=back((T-t0-.15-.5*r2)/.9);
    float h=hh*(.6+.55*r2)*mix(cl,1.,smoothstep(.04,.5,abs(cx-fx)))*mix(.88,1.18,Z)*g;
    if(h>.004){
      vec2 q=p-vec2(cx,s_gnd(cx,base,id)-drop-.01);
      float v=sat(q.y/h);
      q.x-=sin(L*.45+r*6.28+cx*2.)*v*v*h*.012;
      float a=aa(s_pine(q,h,n));
      float sd=fx>cx?1.:-1.;
      lit=mix(lit,aa(-q.x*sd)*smoothstep(0.,.5,v),a);
      m=max(m,a);
    }
  }
  float gm=aa((p.y-s_gnd(p.x,base,id)+drop)*.95);
  return vec2(max(m,gm),lit*(1.-gm));
}

float s_fog(vec2 p,float y0,float w,float id){
  float u=(p.y-y0)/w;
  float a=n2(vec2(p.x*1.7-L*.035+id*9.,p.y*7.+id*5.));
  float b=n2(vec2(p.x*3.9+L*.05+id*3.,p.y*13.-id));
  return exp(-u*u)*smoothstep(.15,.85,a*.65+b*.35);
}

float s_grass(vec2 p,float base,float id,float hh,float t0){
  float cw=.013,m=0.;
  float c=floor(p.x/cw);
  float e=eo((T-t0)/1.1);
  float drop=(1.-e)*.3;
  for(int j=0;j<3;j++){
    float k=c+float(j)-1.;
    float r=h1(k+id*77.),r2=h1(k*2.3+id*19.);
    float cx=(k+.5+(r-.5)*.6)*cw;
    float h=hh*(.35+.65*r2)*(.55+.9*n1(cx*7.+id*5.))*(.3+.7*e);
    float y=p.y-s_gnd(cx,base,id)+drop;
    float v=sat(y/h);
    float lean=(r2-.5)*.014+sin(L*.8+cx*7.+r)*.003;
    float d=max(abs(p.x-cx-lean*v*v)-.0036*(1.-v),y-h);
    m=max(m,aa(d*.95));
  }
  return max(m,aa(p.y-s_gnd(p.x,base,id)+drop));
}


vec2 s_flies(vec2 p,float c,float id,float rad){
  vec2 res=vec2(0.);
  vec2 g=floor(p/c);
  for(int j=0;j<3;j++) for(int i=0;i<3;i++){
    vec2 k=g+vec2(float(i),float(j))-1.;
    float r=h2(k+id*13.7+40.),r2=h2(k*1.3+id*7.1+91.),r3=h2(k+id*3.3+17.5);
    vec2 o=(vec2(r2,r3)-.5)*.36;
    o+=.15*vec2(sin(L*(.22+.2*r2)+r3*6.28),sin(L*(.28+.2*r3)+r2*6.28));
    vec2 q=(k+.5+o)*c;
    float on=step(r,mix(.42,.68,Z));
    on*=smoothstep(-.5,-.36,q.y)*(1.-smoothstep(.0,.24,q.y));
    on*=eo((T-2.9-.9*r2)/.55);
    on*=.62+.38*sin(L*(.45+.5*r3)+r2*6.28);
    float d=length(p-q);
    float a=sat(1.-d/(c*.8));
    float b=sat(1.-d/(rad*6.));
    res.x+=on*(a*a*a*.22+b*b*.6);
    res.y=max(res.y,on*aa(d-rad*(.7+.5*r3)));
  }
  return res;
}

vec3 s_addFlies(vec3 col,vec2 f){
  vec3 halo=mix(mix(C[3],C[0],.25),mix(C[4],C[5],.25),M);
  vec3 core=mix(C[0],mix(C[5],C[4],.12),M);
  col=mix(col,halo,sat(f.x)*.85);
  return mix(col,core,sat(f.y*1.3));
}

vec3 s_paint(vec3 col,vec2 m,float k,float base,vec3 fogc){
  vec3 c=s_layer(k);
  c=mix(c,mix(mix(C[3],C[0],.35),mix(C[2],C[3],.5),M),m.y*.24);
  return mix(col,c,m.x);
}

vec3 scene(vec2 p){
  float A=R.x/R.y;
  float fx=s_fx();
  float inS=eo(T/1.4);
  vec3 fogc=mix(mix(C[0],C[1],.25),mix(C[2],C[3],.38),M);
  vec3 lum=mix(C[0],sol(),M);

  
  vec3 top=mix(mix(C[2],C[3],.30),mix(C[0],C[1],.65),M);
  vec3 hor=mix(mix(C[1],C[0],.35),mix(C[2],C[3],.25),M);
  vec3 col=mix(hor,top,smoothstep(-.12,.5,p.y));

  
  vec2 sg=p/.055,si=floor(sg);
  float sr=h2(si+5.);
  vec2 so=(sg-si-.5-(vec2(h2(si+21.),h2(si+63.))-.5)*.7)*.055;
  float st=aa(length(so)-.0009-.0012*sr)*step(.66,sr)*smoothstep(.05,.35,p.y);
  col=mix(col,C[5],st*M*(.45+.2*sin(L*.5+sr*50.)));

  
  float mr=mix(.072,.108,Z);
  float me=eo((T-.3)/1.6);
  vec2 mc=vec2(fx,mix(-.25,mix(.17,.24,h1(8.)),me));
  vec2 mq=p-mc;
  float md=length(mq);
  float gl=exp(-max(md-mr,0.)*5.5);
  col=mix(col,mix(mix(C[0],C[1],.3),mix(C[3],lum,.25),M),gl*.5*me);
  col=mix(col,lum,aa(md-mr*1.45)*.09*me);
  float cr=max(aa(length(mq-mr*vec2(-.32,.25))-mr*.24),aa(length(mq-mr*vec2(.30,-.22))-mr*.33));
  cr=max(cr,aa(length(mq-mr*vec2(.25,.48))-mr*.13));
  vec3 mcol=mix(lum,mix(C[1],C[3],M),cr*mix(.4,.16,M));
  col=mix(col,mcol,aa(md-mr)*sat(me*1.5));
  col=mix(C[0],col,inS);

  
  float fi=eo((T-1.2)/2.2);
  vec2 m=s_pines(p,.07,.21,-.03,6.,1.,.5,.6);
  col=s_paint(col,m,.14,-.03,fogc);
  col=mix(col,fogc,s_fog(p,-.05,.09,1.)*.75*fi);

  m=s_pines(p,.11,.31,-.13,7.,2.,.9,.5);
  col=s_paint(col,m,.40,-.13,fogc);
  col=mix(col,fogc,s_fog(p,-.15,.10,2.)*.72*fi);

  
  float rx=mq.x/max(.15-mq.y,.05);
  float ray=smoothstep(.45,.85,n1(rx*5.+L*.04+30.))*(1.-smoothstep(-.25,-.03,mq.y));
  ray*=exp(-rx*rx*1.1)*smoothstep(-.5,-.15,p.y);
  col=mix(col,mix(C[0],mix(C[3],lum,.4),M),ray*.2*eo((T-2.)/1.8));

  col=s_addFlies(col,s_flies(p,.12,1.,.0022)*.8);

  m=s_pines(p,.17,.43,-.25,8.,3.,1.3,.38);
  col=s_paint(col,m,.68,-.25,fogc);
  col=mix(col,fogc,s_fog(p,-.27,.10,3.)*.62*fi);

  m=s_pines(p,.27,.62,-.35,9.,4.,1.7,.25);
  col=s_paint(col,m,.88,-.35,fogc);
  col=mix(col,fogc,s_fog(p,-.37,.075,4.)*.45*fi);

  col=s_addFlies(col,s_flies(p,.19,2.,.0033));

  
  vec3 g1=mix(s_layer(.9),fogc,.10);
  col=mix(col,g1,s_grass(p,-.41,5.,.055,2.2));

  
  float mx=(fx>0.?-1.:1.)*A*.2;
  vec3 cap=mix(mix(C[3],C[0],.35),mix(C[4],C[5],.2),M);
  for(int i=0;i<3;i++){
    float f=float(i);
    float r=h1(f+61.);
    float x=mx+(f-1.)*.042+(r-.5)*.012;
    float s=back((T-2.9-.2*f)/.8)*(.014+.011*r);
    if(s>.001){
      vec2 q=p-vec2(x,s_gnd(x,-.41,5.)+s*2.6);
      col=mix(col,cap,exp(-length(q)*32.)*.42*sat(s*60.)*(.85+.15*sin(L*.6+f*2.)));
      float stem=box(q+vec2(0.,s*1.5),vec2(s*.2,s*1.6),s*.1);
      col=mix(col,mix(cap,g1,.35),aa(stem));
      float dc=max(length(q*vec2(1.,1.25))-s,-q.y-s*.12);
      col=mix(col,cap,aa(dc));
      col=mix(col,mix(C[0],C[5],M),aa(length(q-s*vec2(-.3,.38))-s*.15)*.75);
    }
  }

  
  float sc=min(1.,A*.7);
  float te=eo((T-2.1)/1.3);
  float sd=p.x<0.?-1.:1.;
  float X=A*.5-.04*sc+(1.-te)*.55;
  float lx=p.x*sd-X;
  float w=(.040+.024*exp(-(p.y+.46)*9.))*sc+.008*(n1(p.y*5.+sd*9.+20.)-.5);
  float tr=aa((abs(lx)-w)*.95);
  float bg=0.;
  for(int i=0;i<3;i++){
    float f=float(i);
    float r=h1(f*3.+sd*11.+80.),r2=h1(f*5.+sd*7.+120.);
    float len=(.20+.15*r)*sc;
    float u=-lx;
    float v=p.y-(.07+f*.165+.06*r2)-u*(.12+.25*r2)+u*u*1.3;
    v+=sin(L*.5+f*1.9+sd)*u*.025;
    float tri=abs(fract(u*32.+r)-.5)*2.;
    float dp=.006+.048*sat(1.-u/len)*(.45+.55*tri);
    float d=max(max(v-.004*sat(1.2-u/len),-v-dp),max(-u,u-len));
    bg=max(bg,aa(d*.6));
  }
  vec3 near=mix(mix(C[4],C[5],.62),C[0],M);
  col=mix(col,near,bg);
  float rim=1.-smoothstep(0.,.022*sc,lx+w);
  col=mix(col,mix(near,mix(C[3],C[2],.35*M),rim*.42),tr);

  
  col=mix(col,near,s_grass(p,-.475,6.,.085,2.5));
  col=mix(col,fogc,s_fog(p,-.46,.07,6.)*.16*fi);
  col=s_addFlies(col,s_flies(p,.31,3.,.0048));

  
  float vg=dot(p/vec2(A,1.),p/vec2(A,1.));
  col=mix(col,mix(C[2],C[0],M),smoothstep(.18,.55,vg)*.3*inS);
  col+=(h2(p*R.y+7.)-.5)/255.*inS;
  return clamp(col,0.,1.);
}
